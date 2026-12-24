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
            if base ~= "No Name" then
                name_counts[base] = (name_counts[base] or 0) + 1
            end
        end
    end

    for _, info in ipairs(buf_infos) do
        local raw_name = vim.fs.basename(info.name)
        if raw_name == "" then
            raw_name = "No Name"
        end

        -- 同名ファイルが複数ある場合のみ、親ディレクトリ名を付けて区別する
        local display_name = raw_name
        if raw_name ~= "No Name" and (name_counts[raw_name] or 0) > 1 then
            local parent = vim.fs.basename(vim.fs.dirname(info.name))
            if parent ~= "" then
                display_name = parent .. "/" .. raw_name
            end
        end

        local is_term = info.name:match('^term://') ~= nil
        local is_modified = info.changed == 1
        -- 同じバッファが複数ウィンドウに表示されていても判定できるよう、ID の含有でチェックする
        local is_current = info.windows ~= nil and vim.tbl_contains(info.windows, pre_winid)

        -- アイコン決定: 端末 > 無名 > devicons > フォールバック
        local icon, icon_hl
        if is_term then
            icon = ico.term
        elseif raw_name == "No Name" then
            icon = ico.dir
        else
            if dev then
                local ext = vim.fn.fnamemodify(raw_name, ":e")
                icon, icon_hl = dev.get_icon(raw_name, ext)
            end
            icon = icon or ico.file
        end

        local prefix = is_current and (ico.current .. " ") or "  "
        -- 変更アイコンの前には区切りスペースを付与する
        local suffix = is_modified and (" " .. ico.modified) or ""

        -- 表示行を構築 (extmark 計算のためバイト単位で揃える必要あり)
        local text = prefix .. icon .. " " .. display_name .. suffix
        longest = math.max(longest, #text)

        -- 表示行内のバイト位置 (0始まり。picker の extmark でそのまま使う)
        local icon_start = #prefix
        local name_start = icon_start + #icon + 1
        local name_end = name_start + #display_name

        table.insert(items, {
            bufnr = info.bufnr,
            name = display_name,
            text = text,
            is_current = is_current,
            is_modified = is_modified,
            is_term = is_term,
            icon = icon,
            icon_hl = icon_hl,
            icon_start = icon_start,
            name_start = name_start,
            name_end = name_end,
        })
    end

    return items, longest
end

return M
