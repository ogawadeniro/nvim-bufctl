-- バッファ情報収集モジュール
-- 純粋なデータ収集のみ。UI・ウィンドウ操作は行わない

local config = require('bufctl.config')

-- nvim-web-devicons は任意依存かつ遅延ロードされうるため、
-- 未取得の間は collect ごとに読み込みを再試行し、取得後はキャッシュを再利用する
local devicons = nil

local function get_devicons()
    if not devicons then
        local ok, mod = pcall(require, "nvim-web-devicons")
        if ok then
            devicons = mod
        end
    end
    return devicons
end

local M = {}

-- パスの祖先ディレクトリ名を近い順に列挙する
-- "." やルートに達したら終了する (相対名で "親/" にならないようにする)
local function ancestor_names(path)
    local names = {}
    local dir = vim.fs.dirname(path)
    while dir ~= "" and dir ~= "." and dir ~= "/" do
        local base = vim.fs.basename(dir)
        if base == "" or base == "." or base == ".." then
            break
        end
        table.insert(names, base)
        local parent = vim.fs.dirname(dir)
        if parent == dir then
            break
        end
        dir = parent
    end
    return names
end

-- リスト対象の全バッファを取得し、表示用データに整形する
-- @param pre_winid number: ピッカーを開く直前のウィンドウID (カレント判定に使う)
-- @return items table[], longest number: 表示アイテム一覧と最長行幅
function M.collect(pre_winid)
    local buf_infos = vim.fn.getbufinfo({ buflisted = 1 })
    local items = {}
    local longest = 0
    local ico = config.get().icons
    -- devicons は collect ごとに1回だけ取得を試みる (未ロードなら再試行される)
    local dev = get_devicons()

    -- 同名 basename の有無を判定するため、先に basename の出現回数を数える
    local name_counts = {}
    for _, info in ipairs(buf_infos) do
        if info.name ~= "" then
            local base = vim.fs.basename(info.name)
            if base ~= "" and base ~= "No Name" then
                name_counts[base] = (name_counts[base] or 0) + 1
            end
        end
    end

    -- 同名バッファは、衝突しなくなる最小の祖先ディレクトリ深さで区別する
    local display_names = {}
    local groups = {}
    for _, info in ipairs(buf_infos) do
        if info.name ~= "" then
            local base = vim.fs.basename(info.name)
            if base ~= "" and base ~= "No Name" and (name_counts[base] or 0) > 1 then
                groups[base] = groups[base] or {}
                table.insert(groups[base], info)
            end
        end
    end
    for base, group in pairs(groups) do
        local segments = {}
        local max_depth = 0
        for i, info in ipairs(group) do
            segments[i] = ancestor_names(info.name)
            max_depth = math.max(max_depth, #segments[i])
        end
        local function candidate(i, depth)
            local segs = segments[i]
            local parts = {}
            for j = math.min(depth, #segs), 1, -1 do
                table.insert(parts, segs[j])
            end
            if #parts == 0 then
                return base
            end
            return table.concat(parts, "/") .. "/" .. base
        end
        -- 全員が一意になる最初の深さを選び、最後まで一意にならなければ最大深さを使う
        local chosen_depth = max_depth
        for depth = 1, max_depth do
            local seen = {}
            local unique = true
            for i = 1, #group do
                local cand = candidate(i, depth)
                if seen[cand] then
                    unique = false
                    break
                end
                seen[cand] = true
            end
            if unique then
                chosen_depth = depth
                break
            end
        end
        for i, info in ipairs(group) do
            display_names[info.bufnr] = candidate(i, chosen_depth)
        end
    end

    for _, info in ipairs(buf_infos) do
        local raw_name = vim.fs.basename(info.name)
        if raw_name == "" then
            raw_name = "No Name"
        end

        -- 同名ファイルが複数ある場合のみ、祖先ディレクトリを添えて区別する
        local display_name = display_names[info.bufnr] or raw_name

        local is_term = info.name:match('^term://') ~= nil
        local is_modified = info.changed == 1
        -- 同じバッファが複数ウィンドウに表示されていても判定できるよう、ID の含有でチェックする
        local is_current = info.windows ~= nil and vim.tbl_contains(info.windows, pre_winid)

        -- アイコン決定: 端末 > 無名 > devicons > フォールバック
        -- 無名バッファ (No Name) は no_name アイコン (デフォルト 󱪟) を使う
        local icon, icon_hl
        if is_term then
            icon = ico.term
        elseif raw_name == "No Name" then
            icon = ico.no_name
        else
            if dev then
                local ext = vim.fn.fnamemodify(raw_name, ":e")
                icon, icon_hl = dev.get_icon(raw_name, ext)
            end
            icon = icon or ico.file
        end

        -- 状態 (カレント・変更あり) はアイコンや先頭スペースではなく、
        -- picker 側で名前の文字スタイル・色として示す
        local is_nofile = raw_name == "No Name"

        -- 表示行を構築: 左右に半角スペース1つのパディングを付け、
        -- 左パディングの直後にファイルタイプアイコン、区切りスペース、名前を続ける
        -- (extmark 計算のためバイト単位で揃える必要あり)
        local text = " " .. icon .. " " .. display_name .. " "
        longest = math.max(longest, #text)

        -- 表示行内のバイト位置 (0始まり。picker の extmark でそのまま使う)
        -- 先頭パディングの1バイトの後からアイコンが始まり全行で揃う
        -- 末尾パディングのスペースはアイコン・名前のどの範囲にも含めない
        local icon_start = 1
        local icon_end = icon_start + #icon
        local name_start = icon_end + 1
        local name_end = name_start + #display_name

        table.insert(items, {
            bufnr = info.bufnr,
            name = display_name,
            text = text,
            is_current = is_current,
            is_modified = is_modified,
            is_term = is_term,
            -- 無名バッファ判定 (picker のスタイル選択で使う)
            is_nofile = is_nofile,
            icon = icon,
            icon_hl = icon_hl,
            icon_start = icon_start,
            icon_end = icon_end,
            name_start = name_start,
            name_end = name_end,
        })
    end

    return items, longest
end

return M
