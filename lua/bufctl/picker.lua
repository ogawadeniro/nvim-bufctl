-- フロートウィンドウピッカー
-- バッファ一覧を表示し、選択・削除・終了の操作を受け付ける

local config = require('bufctl.config')
local bufinfo = require('bufctl.bufinfo')

local Picker = {}
Picker.__index = Picker

-- extmark 用の名前空間 (devicon の色付けに使う)
local ICON_NS = vim.api.nvim_create_namespace("bufctl_icons")
-- ヘルプウィンドウ内のバッファスタイル表示に使う名前空間
local HELP_NS = vim.api.nvim_create_namespace("bufctl_help")
local augroup = vim.api.nvim_create_augroup('bufctl', {})

-- 省略記号 (U+2026)。表示幅は ambiwidth 設定に依存するため都度計測する
local ELLIPSIS = "…"

-- 各フロートウィンドウに表示するタイトル (両端にスペースを入れてボーダーと離す)
local PICKER_TITLE = " BufCtl "
local HELP_TITLE = " BufCtl Help "
local PREVIEW_TITLE = " BufCtl Preview "

-- キーマップヘルプのセクション配下の行に付けるインデント (半角スペース2つ)
local HELP_INDENT = '  '

-- キーマップヘルプに並べるバッファ状態ラベルと対応ハイライトグループ
local HELP_BUFFER_STYLES = {
    { label = 'Current buffer', hl = 'BufCtlNameNormalCurrent' },
    { label = 'Modified buffer', hl = 'BufCtlNameNormalModified' },
    { label = 'Terminal buffer', hl = 'BufCtlNameTerm' },
    { label = 'No name buffer', hl = 'BufCtlNameNoFile' },
}

-- 描画幅 (セル数) を統一して計測する
-- タブ・全角文字・ambiwidth を考慮して strdisplaywidth で統一計測する
local function display_width(text)
    return vim.fn.strdisplaywidth(text)
end

-- 表示幅 (セル数) を超える行を '…' で末尾省略する
-- @return string, boolean: 省略後の文字列と省略したかどうか
local function truncate_to_width(text, max_width)
    local ellipsis_width = display_width(ELLIPSIS)
    -- 省略記号すら入らない幅では空文字にする
    if max_width <= ellipsis_width then
        return "", true
    end
    if display_width(text) <= max_width then
        return text, false
    end
    -- 省略記号の表示幅を確保した上で文字単位で切り詰める
    local limit = max_width - ellipsis_width
    local result = ""
    local width = 0
    local count = vim.fn.strchars(text)
    for i = 0, count - 1 do
        local ch = vim.fn.strcharpart(text, i, 1)
        local w = display_width(ch)
        if width + w > limit then
            break
        end
        result = result .. ch
        width = width + w
    end
    return result .. ELLIPSIS, true
end

-- プレビューに表示する行を取得する
-- スクロール可能にするため対象バッファの全行を読み込む
-- 対象バッファが空・未ロード・読み込み不可でもプレースホルダを返して落ちないようにする
-- @param bufnr number: 対象バッファ
-- @return string[]: プレビュー表示行
local function preview_lines(bufnr)
    if not (bufnr and vim.api.nvim_buf_is_valid(bufnr)) then
        return { "(buffer not loaded)" }
    end
    if not vim.api.nvim_buf_is_loaded(bufnr) then
        return { "(buffer not loaded)" }
    end
    -- 端末バッファなど特殊なバッファでもエラーにならないよう protected call で読む
    local ok, lines = pcall(vim.api.nvim_buf_get_lines, bufnr, 0, -1, false)
    if not ok or type(lines) ~= 'table' then
        return { "(buffer not loaded)" }
    end
    if #lines == 0 or (#lines == 1 and lines[1] == "") then
        return { "(empty buffer)" }
    end
    return lines
end

-- タブラインの表示高さ (行) を返す。非表示なら 0
local function tabline_height()
    if vim.o.showtabline == 2 then
        return 1
    elseif vim.o.showtabline == 1 and vim.fn.tabpagenr('$') > 1 then
        return 1
    end
    return 0
end

-- ステータスラインの表示高さ (行) を返す。非表示なら 0
-- フロートウィンドウ (ピッカーなど) は表示数に数えない
local function statusline_height()
    local laststatus = vim.o.laststatus
    if laststatus == 0 then
        return 0
    elseif laststatus == 1 then
        -- 現在のタブページ内の非フロートウィンドウが2つ以上あるときだけ表示される
        local count = 0
        for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            if vim.api.nvim_win_get_config(winid).relative == '' then
                count = count + 1
            end
        end
        return count >= 2 and 1 or 0
    end
    -- laststatus が 2 または 3 のときは常に表示される
    return 1
end

-- ボーダー辺の要素が描画されるか (空文字・空の [char, hl] は描画なし)
local function border_side_visible(side)
    if type(side) == 'table' then
        side = side[1]
    end
    return type(side) == 'string' and side ~= ''
end

-- ボーダー指定から上下左右の厚み (0 or 1) を求める
-- 標準ボーダー名の文字列と、8/4/2/1 要素のテーブルに対応する
-- @param border string|table|nil: ボーダー指定
-- @return table: { top, right, bottom, left }
local function border_thickness(border)
    if border == nil or border == false or border == '' or border == 'none' then
        return { top = 0, right = 0, bottom = 0, left = 0 }
    end
    if type(border) == 'string' then
        -- shadow は上と左がなしで、右と下のみ影として描画される
        if border == 'shadow' then
            return { top = 0, right = 1, bottom = 1, left = 0 }
        end
        return { top = 1, right = 1, bottom = 1, left = 1 }
    end
    if type(border) ~= 'table' or #border == 0 then
        return { top = 0, right = 0, bottom = 0, left = 0 }
    end
    -- 8要素配列: [1]左上 [2]上 [3]右上 [4]右 [5]右下 [6]下 [7]左下 [8]左
    -- 4/2/1要素の指定は繰り返しで8要素に展開して扱う
    local function side_at(index)
        return border[((index - 1) % #border) + 1]
    end
    return {
        top = border_side_visible(side_at(2)) and 1 or 0,
        right = border_side_visible(side_at(4)) and 1 or 0,
        bottom = border_side_visible(side_at(6)) and 1 or 0,
        left = border_side_visible(side_at(8)) and 1 or 0,
    }
end

-- nvim_win_get_config が返す座標値を数値へ正規化する
-- Neovim 0.9 系の row/col は { [false] = 数値, [true] = 数値 } のテーブルで返るため
-- @param value any: 座標値 (数値または anchor 別テーブル)
-- @return number: 正規化した座標 (数値でなければ 0)
local function config_number(value)
    if type(value) == 'table' then
        value = value[false]
    end
    if type(value) ~= 'number' then
        return 0
    end
    return value
end

-- テストから座標正規化を検証できるよう内部関数として公開する
Picker._config_number = config_number

-- ピッカーの外枠 (ボーダー含む) の位置と左右の残り幅を求める
-- relative が 'editor' 以外でも絶対座標で計算する
-- @param picker_winid number: ピッカーのウィンドウID
-- @return table: { columns, picker_left, picker_right, left_outer, right_outer, picker_top, picker_bottom, anchor }
local function picker_outer_frame(picker_winid)
    local columns = vim.o.columns
    local pcfg = vim.api.nvim_win_get_config(picker_winid)
    local anchor = pcfg.anchor or 'NW'
    -- ピッカー外枠 (ボーダー含む) の幅・高さを先に求める
    local pborder = border_thickness(pcfg.border)
    local picker_width = (pcfg.width or 0) + pborder.left + pborder.right
    local picker_height = (pcfg.height or 0) + pborder.top + pborder.bottom
    -- ピッカー外枠の左端・上端・下端を求める
    local picker_left, picker_top, picker_bottom
    if pcfg.relative == 'editor' then
        -- nvim_win_get_position は anchor 補正前の古い値を返すことがあるため、
        -- anchor と col / row からピッカー外枠の位置を求める
        picker_left = config_number(pcfg.col)
        if anchor == 'NE' or anchor == 'SE' then
            picker_left = picker_left - picker_width
        end
        local row = config_number(pcfg.row)
        if anchor == 'SW' or anchor == 'SE' then
            picker_top = row - picker_height
        else
            picker_top = row
        end
        -- 縦位置もタブライン・ステータスライン・コマンドラインを除いた
        -- 利用可能領域へクランプする (row 上書きや端末縮小で Neovim が
        -- ピッカーを縦クランプしても実位置とずれないようにする)
        local avail_top = tabline_height()
        local avail_bottom = vim.o.lines - vim.o.cmdheight - statusline_height()
        local max_top = avail_bottom - picker_height
        if max_top < avail_top then
            max_top = avail_top
        end
        picker_top = math.max(avail_top, math.min(max_top, picker_top))
        picker_bottom = picker_top + picker_height
    else
        -- 'editor' 以外では col / row が画面の絶対座標ではないため、
        -- ボーダー外枠基準の絶対座標を返す nvim_win_get_position を使う
        local ppos = vim.api.nvim_win_get_position(picker_winid)
        picker_left = ppos[2]
        picker_top = ppos[1]
        picker_bottom = picker_top + picker_height
    end
    -- ピッカー幅が画面幅を超える場合も含め、Neovim の実際の配置と同じく
    -- 画面内に収まる左端へクランプする (右隅配置で端末を縮小した場合に備える)
    picker_left = math.max(0, math.min(columns - picker_width, picker_left))
    local picker_right = picker_left + picker_width
    -- ピッカーの左右に残っている外枠幅 (はみ出し分は 0 として扱う)
    return {
        columns = columns,
        picker_left = picker_left,
        picker_right = picker_right,
        left_outer = math.max(0, picker_left),
        right_outer = math.max(0, columns - picker_right),
        picker_top = picker_top,
        picker_bottom = picker_bottom,
        anchor = anchor,
    }
end

-- ピッカーに隣接するプレビューウィンドウの配置を計算する
-- 縦はタブライン・ステータスライン分を除いた領域いっぱい、横は残り幅いっぱい
-- ボーダー込みでも入り切らない場合はプレビューを表示できないものとして nil を返す
-- @param picker_winid number: ピッカーのウィンドウID
-- @return table|nil: { row, col, width, height } (width/height はボーダーを除く内寸)。入り切らなければ nil
local function preview_geometry(picker_winid)
    local total_lines = vim.o.lines
    local cfg = config.get()
    local frame = picker_outer_frame(picker_winid)
    -- プレビューのボーダー厚み
    local vborder = border_thickness(cfg.window.border)
    -- 縦方向はタブライン・ステータスライン分を除いた利用可能領域いっぱい
    local top = tabline_height()
    local bottom = total_lines - vim.o.cmdheight - statusline_height()
    local outer_height = bottom - top
    -- 縦がボーダーと最低1セルの内寸に満たなければ表示できない
    if outer_height < vborder.top + vborder.bottom + 1 then
        return nil
    end
    -- 残り幅が広い側に配置する (同数なら右)
    local outer_left, outer_width
    if frame.right_outer >= frame.left_outer then
        outer_left = frame.picker_right
        outer_width = frame.right_outer
    else
        outer_left = 0
        outer_width = frame.left_outer
    end
    -- 横がボーダーと最低1セルの内寸に満たなければ表示できない
    if outer_width < vborder.left + vborder.right + 1 then
        return nil
    end
    -- 外枠からボーダーの厚みを除いた内寸を返す
    return {
        row = top,
        col = outer_left,
        width = outer_width - vborder.left - vborder.right,
        height = outer_height - vborder.top - vborder.bottom,
    }
end

-- テストから配置計算を検証できるよう内部関数として公開する
Picker._preview_geometry = preview_geometry

-- ヘルプウィンドウをピッカーの隣に配置する座標を計算する
-- 横は残り幅が広い側 (同数なら右) に隙間なく隣接させ、収まらなければ逆側が収まる場合のみ
-- 逆側へ切り替え、どちらにも収まらない場合は左端を画面内へクランプする
-- (ヘルプ幅が画面幅を超える場合は左端を 0 にして右側がはみ出し得る)
-- 縦はピッカーの anchor に合わせて上下を揃え、利用可能領域へクランプする
-- (ヘルプ高さが利用可能領域を超える場合は上端を利用可能領域の上端に合わせ、下側がはみ出し得る)
-- @param picker_winid number: ピッカーのウィンドウID
-- @param width number: ヘルプの内容幅 (ボーダー除く)
-- @param height number: ヘルプの内容高さ (ボーダー除く)
-- @return table: { row, col, width, height } (width/height はボーダーを除く内寸)
local function help_geometry(picker_winid, width, height)
    local total_lines = vim.o.lines
    local cfg = config.get()
    local frame = picker_outer_frame(picker_winid)
    -- ヘルプ外枠 (ボーダー含む) のサイズ
    local hborder = border_thickness(cfg.window.border)
    local outer_width = width + hborder.left + hborder.right
    local outer_height = height + hborder.top + hborder.bottom
    -- まず残り幅が広い側を選び、収まらない場合は逆側が収まるならそちらへ切り替える
    local fits_right = frame.right_outer >= outer_width
    local fits_left = frame.left_outer >= outer_width
    local place_right = frame.right_outer >= frame.left_outer
    if place_right then
        if not fits_right and fits_left then
            place_right = false
        end
    elseif not fits_left and fits_right then
        place_right = true
    end
    local outer_left
    if place_right then
        outer_left = frame.picker_right
    else
        outer_left = frame.picker_left - outer_width
    end
    -- 極端に狭い画面でも左端は画面内へクランプする (ピッカーへの隣接を優先)
    -- ヘルプ幅が画面幅を超える場合は左端が 0 になり右側がはみ出し得る
    outer_left = math.max(0, math.min(frame.columns - outer_width, outer_left))
    -- 縦位置はピッカーの基準に合わせる (下寄りなら下端、上寄りなら上端を揃える)
    local avail_top = tabline_height()
    local avail_bottom = total_lines - vim.o.cmdheight - statusline_height()
    local outer_top
    if frame.anchor == 'SW' or frame.anchor == 'SE' then
        outer_top = frame.picker_bottom - outer_height
    else
        outer_top = frame.picker_top
    end
    -- タブライン・ステータスライン・コマンドラインにはみ出さないようクランプする
    -- ヘルプ高さが利用可能領域を超える場合は上端を avail_top に合わせ、下側がはみ出し得る
    local max_top = avail_bottom - outer_height
    if max_top < avail_top then
        max_top = avail_top
    end
    outer_top = math.max(avail_top, math.min(max_top, outer_top))
    return {
        row = outer_top,
        col = outer_left,
        width = width,
        height = height,
    }
end

-- テストから配置計算を検証できるよう内部関数として公開する
Picker._help_geometry = help_geometry

-- フロートではない通常ウィンドウかどうか
local function is_normal_window(winid)
    return type(winid) == 'number' and winid > 0
        and vim.api.nvim_win_is_valid(winid)
        and vim.api.nvim_win_get_config(winid).relative == ''
end

-- プレビューにフォーカスがある状態で開かれたときの戻り先を求める
-- 直前のウィンドウがフロートでなければそれを優先し、フロート以外の通常ウィンドウを探す
local function fallback_pre_winid()
    local alt_winid = vim.fn.win_getid(vim.fn.winnr('#'))
    if is_normal_window(alt_winid) then
        return alt_winid
    end
    for _, winid in ipairs(vim.api.nvim_list_wins()) do
        if is_normal_window(winid) then
            return winid
        end
    end
    return nil
end

function Picker.new()
    local self = setmetatable({}, Picker)
    -- 前回のピッカー情報をグローバルから引き継ぐ (再表示時に再利用)
    self.bufnr = vim.g.bufctl_bufnr
    self.winid = vim.g.bufctl_winid
    self.items = {}
    self.longest = 0
    -- キーマップヘルプの状態もグローバルから引き継ぐ
    self.help_winid = vim.g.bufctl_help_winid
    self.help_bufnr = vim.g.bufctl_help_bufnr
    -- 無効になったヘルプ状態が残っていれば掃除する
    if not (self.help_winid and vim.api.nvim_win_is_valid(self.help_winid)) then
        self.help_winid = nil
        self.help_bufnr = nil
    end
    self:_store_help_state()
    -- プレビュー状態もグローバルから引き継ぎ、無効なら掃除する
    self.preview_winid = vim.g.bufctl_preview_winid
    self.preview_bufnr = vim.g.bufctl_preview_bufnr
    -- プレビューに描画中の対象バッファと changedtick もグローバルから引き継ぐ
    -- (再表示時に同じ対象なら全行再読み込みとビューリセットを防ぐ)
    self.preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
    self.preview_target_tick = vim.g.bufctl_preview_target_tick
    local picker_win_ok = self.winid ~= nil and vim.api.nvim_win_is_valid(self.winid)
    local preview_win_ok = self.preview_winid ~= nil and vim.api.nvim_win_is_valid(self.preview_winid)
    local preview_buf_ok = self.preview_bufnr ~= nil and vim.api.nvim_buf_is_valid(self.preview_bufnr)
    -- プレビューにフォーカスがあるかは掃除より前に判定して保持する
    -- (掃除でピッカーへフォーカスが戻ると判定できなくなるため)
    local current_win = vim.api.nvim_get_current_win()
    local from_preview = preview_win_ok and current_win == self.preview_winid
    -- 保存済みの戻り先が無効ならクリアしておく
    local saved_pre_winid = vim.g.bufctl_pre_winid
    if not is_normal_window(saved_pre_winid) then
        saved_pre_winid = nil
        vim.g.bufctl_pre_winid = nil
    end
    -- ピッカーが無効なら保存していた戻り先も掃除する
    if not picker_win_ok then
        saved_pre_winid = nil
        vim.g.bufctl_pre_winid = nil
    end
    if not (picker_win_ok and preview_win_ok and preview_buf_ok) then
        -- ピッカーが無効なら孤立プレビューとして破棄し、バッファ無効時も作り直せるようにする
        self:_close_preview()
    else
        self:_store_preview_state()
    end
    -- ヘルプにフォーカスがある状態で新しい Picker が作られたら、孤児ヘルプを閉じて
    -- ピッカーへフォーカスを戻す (pre_winid にヘルプウィンドウを採用しない)
    if self.help_winid and vim.api.nvim_get_current_win() == self.help_winid then
        self:_close_help(true)
    end
    -- プレビューにフォーカスがある状態で新しい Picker が作られたら、戻り先を確保してから
    -- プレビューを閉じ、ピッカーへフォーカスを戻す (pre_winid にプレビューを採用しない)
    local preview_pre_winid = nil
    if from_preview then
        -- ピッカー表示中に保持していた元の通常ウィンドウを優先し、無ければフォールバックする
        preview_pre_winid = saved_pre_winid or fallback_pre_winid()
        self:_close_preview()
    end
    -- ピッカーを開く直前のウィンドウ (Enter で戻る先)
    if from_preview then
        self.pre_winid = preview_pre_winid or fallback_pre_winid() or vim.fn.win_getid()
        -- open() でピッカーをトグルで閉じず、フォーカスを当て直すためのフラグ
        self._from_preview_focus = true
    else
        self.pre_winid = vim.fn.win_getid()
    end
    return self
end

-- ヘルプ状態をグローバルへ保存する (nil はクリア)
function Picker:_store_help_state()
    vim.g.bufctl_help_winid = self.help_winid
    vim.g.bufctl_help_bufnr = self.help_bufnr
end

-- プレビュー状態をグローバルへ保存する (nil はクリア)
function Picker:_store_preview_state()
    vim.g.bufctl_preview_winid = self.preview_winid
    vim.g.bufctl_preview_bufnr = self.preview_bufnr
    -- 対象バッファと changedtick も再表示時の再描画省略・ビュー保持判定用に保存する
    vim.g.bufctl_preview_target_bufnr = self.preview_target_bufnr
    vim.g.bufctl_preview_target_tick = self.preview_target_tick
end

-- BufCtl タイトル付きの通知を出す共通ヘルパー
function Picker:_notify(msg, level)
    -- 設定は毎回参照して setup() の変更を即時反映する
    -- notifications=false では WARN 未満（TRACE/DEBUG/INFO）の通知を抑止し、WARN 以上は常に通知する
    local cfg = config.get()
    local lvl = level or vim.log.levels.INFO
    if not cfg.notifications and lvl < vim.log.levels.WARN then
        return
    end
    -- 従来どおりメッセージ・レベル・BufCtl タイトルで通知する
    vim.notify(msg, lvl, { title = "BufCtl" })
end

-- カーソル行に対応する item を返す。見つからなければ警告して nil
function Picker:_selected_item()
    local item = self.items[vim.fn.line(".")]
    if not item then
        self:_notify("Buffer info not found", vim.log.levels.WARN)
    end
    return item
end

-- 省略と extmark 位置調整を適用した描画行一覧を返す
function Picker:_layout()
    local max_width = config.get().window.max_width or 80
    local rows = {}
    for _, item in ipairs(self.items) do
        local line, truncated = truncate_to_width(item.text, max_width)
        -- 省略時は '…' の開始バイトまでにクランプし、省略記号自体をハイライトに含めない
        local limit = #line
        if truncated then
            limit = math.max(0, #line - #ELLIPSIS)
        end
        local icon_start = math.min(item.icon_start, limit)
        local name_start = math.min(item.name_start, limit)
        local name_end = math.min(item.name_end, limit)
        if name_end < name_start then
            name_end = name_start
        end
        -- アイコン末尾は item.icon_end を使い、後続の区切りスペースを含めない
        local icon_end = math.min(item.icon_end or (icon_start + #item.icon), limit)
        if icon_end < icon_start then
            icon_end = icon_start
        end
        table.insert(rows, {
            text = line,
            icon_start = icon_start,
            icon_end = icon_end,
            name_start = name_start,
            name_end = name_end,
        })
    end
    return rows
end

-- 描画後の最大表示幅からウィンドウ幅を求める (余白なし・最低1セル)
-- @param rows table[]?: _layout() の結果。省略時は都度計算する
function Picker:_window_width(rows)
    rows = rows or self:_layout()
    local max_width = config.get().window.max_width or 80
    local max_display = 0
    for _, row in ipairs(rows) do
        -- truncate_to_width と同じくタブや全角文字も含めた描画幅で測る
        max_display = math.max(max_display, display_width(row.text))
    end
    return math.max(1, math.min(max_display, max_width))
end

-- ピッカーを開く。既にアクティブなら閉じて終了する (トグル)
function Picker:open()
    -- プレビューにフォーカスがある状態から開かれた場合 (Picker.new でプレビューを閉じ済み) は
    -- トグルで閉じずにピッカーへフォーカスを当て直す
    local from_preview = self._from_preview_focus
    self._from_preview_focus = nil
    -- アクティブな状態で再度開かれたら、一覧収集より先に閉じて終了する
    if not from_preview and self:_is_active() then
        self:close()
        return
    end

    self.items, self.longest = bufinfo.collect(self.pre_winid)

    if #self.items < 1 then
        self:_notify("No buffers to show", vim.log.levels.WARN)
        return
    end

    -- 描画行はウィンドウ作成と描画で共有する
    local rows = self:_layout()
    -- アクティブな状態で再度開かれた場合は閉じるため、描画処理は続けない
    if not self:_ensure_window(rows, from_preview) then
        return
    end

    self:_render(rows)
    self:_apply_highlights()
    self:_setup_keymaps()
    self:_setup_cursor()
    -- プレビュー表示中の再オープンでも内容と位置を最新化する
    self:_update_preview()
end

-- ピッカーを閉じ、カーソル表示を元に戻す
function Picker:close()
    -- 保存した元の guicursor を復元し、保存値をクリアする
    if vim.g.bufctl_orig_guicursor ~= nil then
        vim.opt.guicursor = vim.g.bufctl_orig_guicursor
        vim.g.bufctl_orig_guicursor = nil
    end
    -- ヘルプも開いていれば閉じてバッファを破棄する
    -- (この後ピッカー自体を閉じるのでフォーカス移動は不要)
    self:_close_help(false)
    -- プレビューも開いていれば閉じてバッファを破棄する
    self:_close_preview()
    if self.winid and vim.api.nvim_win_is_valid(self.winid) then
        vim.api.nvim_win_close(self.winid, true)
    end
    self.bufnr = nil
    self.winid = nil
    -- ピッカーを閉じたら保存した戻り先もクリアする
    vim.g.bufctl_pre_winid = nil
end

-- ヘルプウィンドウを閉じてバッファを破棄する
-- @param restore_focus boolean?: 実際に閉じたときピッカーへフォーカスを戻すか
function Picker:_close_help(restore_focus)
    local closed = false
    if self.help_winid and vim.api.nvim_win_is_valid(self.help_winid) then
        vim.api.nvim_win_close(self.help_winid, true)
        closed = true
    end
    if self.help_bufnr and vim.api.nvim_buf_is_valid(self.help_bufnr) then
        vim.api.nvim_buf_delete(self.help_bufnr, { force = true })
    end
    self.help_winid = nil
    self.help_bufnr = nil
    self:_store_help_state()
    -- 実際に閉じた場合のみピッカーへフォーカスを戻す
    if restore_focus and closed and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        vim.fn.win_gotoid(self.winid)
    end
end

-- ヘルプウィンドウを開いたままピッカーの位置・サイズ変更へ追従させる
function Picker:_refresh_help()
    if not (self.help_winid or self.help_bufnr) then
        return
    end
    local win_ok = self.help_winid ~= nil and vim.api.nvim_win_is_valid(self.help_winid)
    local buf_ok = self.help_bufnr ~= nil and vim.api.nvim_buf_is_valid(self.help_bufnr)
    if not (win_ok and buf_ok) then
        -- 無効になったヘルプは既存の状態管理に合わせて閉じて掃除する
        self:_close_help(false)
        return
    end
    -- ピッカー自体が無効ならヘルプも残さず掃除する
    if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        self:_close_help(false)
        return
    end
    local hcfg = vim.api.nvim_win_get_config(self.help_winid)
    local width = hcfg.width
    local height = hcfg.height
    if type(width) ~= 'number' or type(height) ~= 'number' then
        return
    end
    local geo = help_geometry(self.winid, width, height)
    local cfg = config.get()
    -- 内容サイズは変えず、最新のピッカー位置・ボーダー・タイトルに合わせて再配置する
    pcall(vim.api.nvim_win_set_config, self.help_winid, {
        relative = 'editor',
        anchor = 'NW',
        row = geo.row,
        col = geo.col,
        width = geo.width,
        height = geo.height,
        border = cfg.window.border,
        title = HELP_TITLE,
        title_pos = 'left',
    })
end

-- プレビューウィンドウを閉じてバッファを破棄する
function Picker:_close_preview()
    local closed = false
    -- 念のためフォーカスがプレビュー側にあったかを記録する
    local was_current = self.preview_winid ~= nil
        and vim.api.nvim_win_is_valid(self.preview_winid)
        and vim.api.nvim_get_current_win() == self.preview_winid
    if self.preview_winid and vim.api.nvim_win_is_valid(self.preview_winid) then
        vim.api.nvim_win_close(self.preview_winid, true)
        closed = true
    end
    if self.preview_bufnr and vim.api.nvim_buf_is_valid(self.preview_bufnr) then
        vim.api.nvim_buf_delete(self.preview_bufnr, { force = true })
    end
    self.preview_winid = nil
    self.preview_bufnr = nil
    -- 対象バッファの保持状態もクリアして開き直し時に先頭から表示する
    self.preview_target_bufnr = nil
    self.preview_target_tick = nil
    self:_store_preview_state()
    -- プレビューがカレントだった場合のみピッカーへフォーカスを戻す
    if closed and was_current and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        vim.fn.win_gotoid(self.winid)
    end
end

-- プレビューウィンドウ・バッファのどちらかが無効なら閉じて掃除する
function Picker:_cleanup_invalid_preview()
    if not (self.preview_winid or self.preview_bufnr) then
        return
    end
    local win_ok = self.preview_winid ~= nil and vim.api.nvim_win_is_valid(self.preview_winid)
    local buf_ok = self.preview_bufnr ~= nil and vim.api.nvim_buf_is_valid(self.preview_bufnr)
    if not (win_ok and buf_ok) then
        self:_close_preview()
    end
end

-- ピッカーウィンドウが close() を経由せず閉じられたときの後始末
-- @param closed_winid number: 閉じられたウィンドウID
function Picker:_on_picker_win_closed(closed_winid)
    if self.winid ~= closed_winid then
        return
    end
    -- 孤児になるプレビューとヘルプを閉じて状態をクリアする
    self:_close_preview()
    self:_close_help(false)
    self.bufnr = nil
    self.winid = nil
    -- 外部クローズ時も保存した戻り先をクリアする
    vim.g.bufctl_pre_winid = nil
end

-- バッファとウィンドウが共に有効か
function Picker:_is_valid()
    return self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr)
        and self.winid and vim.api.nvim_win_is_valid(self.winid)
end

-- ピッカーが現在アクティブなウィンドウか
function Picker:_is_active()
    return self.winid ~= nil
        and vim.api.nvim_win_is_valid(self.winid)
        and vim.api.nvim_get_current_win() == self.winid
end

-- nvim_open_win が受け付ける anchor の値
local VALID_ANCHORS = { NW = true, NE = true, SW = true, SE = true }

-- 設定と画面の装飾 (タブライン・ステータスライン) からウィンドウ位置を算出する
-- position 由来の不正値は bottom-left にフォールバックする
-- @param cfg table: config.get() の結果
-- @return table: { anchor, row, col }
local function window_placement(cfg)
    -- タブライン・ステータスライン分のマージン (非表示なら 0 で画面端に密着)
    local top_margin = tabline_height()
    local bottom_margin = statusline_height()
    local position = cfg.window.position
    local anchor, row, col
    if position == 'top-left' then
        anchor, row, col = 'NW', top_margin, 0
    elseif position == 'top-right' then
        anchor, row, col = 'NE', top_margin, vim.o.columns
    elseif position == 'bottom-right' then
        anchor, row, col = 'SE', vim.o.lines - vim.o.cmdheight - bottom_margin, vim.o.columns
    else
        -- 'bottom-left' と不正値は画面左下に配置する
        anchor, row, col = 'SW', vim.o.lines - vim.o.cmdheight - bottom_margin, 0
    end
    -- anchor は有効な4値の文字列のときだけ上書きする (不正値は position 由来に戻す)
    if type(cfg.window.anchor) == 'string' and VALID_ANCHORS[cfg.window.anchor] then
        anchor = cfg.window.anchor
    end
    if type(cfg.window.row) == 'number' then
        row = cfg.window.row
    end
    if type(cfg.window.col) == 'number' then
        col = cfg.window.col
    end
    return { anchor = anchor, row = row, col = col }
end

-- ウィンドウ状態に応じて: アクティブ→閉じる / 表示中→移動 / 未表示→作成
-- 描画を続けるべき場合は true、アクティブ時に閉じた場合は false を返す
-- @param skip_toggle boolean?: true のときアクティブでもトグルで閉じない
function Picker:_ensure_window(rows, skip_toggle)
    local is_shown = self:_is_valid()
    local cfg = config.get()

    if not skip_toggle and self:_is_active() then
        -- 再度 <leader>b されたら閉じる (トグル)
        self:close()
        return false
    end

    if is_shown then
        -- 表示中のウィンドウも最新の画面状態・設定に合わせて位置を更新する
        local placement = window_placement(cfg)
        vim.api.nvim_win_set_config(self.winid, {
            relative = cfg.window.relative,
            anchor = placement.anchor,
            row = placement.row,
            col = placement.col,
            title = PICKER_TITLE,
            title_pos = 'left',
        })
        -- 開いているヘルプも新しいピッカー位置に合わせて再配置する
        self:_refresh_help()
        vim.fn.win_gotoid(self.winid)
        -- Enter の戻り先を新しい Picker インスタンスへ引き継げるよう保存する
        vim.g.bufctl_pre_winid = self.pre_winid
        return true
    end

    local width = self:_window_width(rows)
    local height = #self.items

    local bufnr = self.bufnr
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
        bufnr = vim.api.nvim_create_buf(false, true)
    end

    -- position と画面状態から anchor / row / col を算出する
    local placement = window_placement(cfg)

    local winid = vim.api.nvim_open_win(bufnr, true, {
        width = width,
        height = height,
        col = placement.col,
        row = placement.row,
        focusable = true,
        border = cfg.window.border,
        style = cfg.window.style,
        relative = cfg.window.relative,
        anchor = placement.anchor,
        title = PICKER_TITLE,
        title_pos = 'left',
    })

    self.bufnr = bufnr
    self.winid = winid
    -- グローバルに保存して再表示時に再利用できるようにする
    vim.g.bufctl_bufnr = bufnr
    vim.g.bufctl_winid = winid
    vim.g.bufctl_pre_winid = self.pre_winid
    -- ピッカーが外部から閉じられた場合にプレビューやヘルプを残さないよう監視する
    vim.api.nvim_clear_autocmds({
        group = augroup,
        event = 'WinClosed',
        pattern = tostring(winid),
    })
    vim.api.nvim_create_autocmd('WinClosed', {
        group = augroup,
        pattern = tostring(winid),
        once = true,
        callback = function()
            self:_on_picker_win_closed(winid)
        end,
    })
    return true
end

-- 複数のハイライト定義テーブルを nil / 非テーブルを無視して順に上書きマージする
-- link 指定を含むハイライト設定を、nvim_set_hl に渡せる属性テーブルへ解決する
-- link 先の属性を取得できれば展開し、link 以外の指定で上書きする
-- 解決できない場合は従来どおり link を残す (link のみの指定として扱う)
local function resolve_hl_spec(part)
    if type(part.link) ~= 'string' then
        return part
    end
    local ok, linked = pcall(vim.api.nvim_get_hl, 0, { name = part.link, link = false })
    -- 未定義の link 先では空テーブルが返るため、空なら未解決扱いにして link を残す
    if not ok or type(linked) ~= 'table' or next(linked) == nil then
        return part
    end
    -- link 先の属性をベースにし、nvim_set_hl が受け付けないキーを除く
    local resolved = {}
    for k, v in pairs(linked) do
        if k ~= 'default' and k ~= 'link' then
            resolved[k] = v
        end
    end
    -- 呼び出し側で指定した属性 (link 以外) を上書きする
    for k, v in pairs(part) do
        if k ~= 'link' then
            resolved[k] = v
        end
    end
    return resolved
end

-- 複数のハイライト設定をマージする (nil や非テーブルは無視し false 等でも落ちない)
local function merge_hl_specs(...)
    local spec = {}
    for _, part in ipairs({ ... }) do
        if type(part) == 'table' then
            spec = vim.tbl_extend('force', spec, resolve_hl_spec(part))
        end
    end
    return spec
end

-- item の状態から名前用ハイライトグループ名を決定的に組み立てる
-- ベース (Normal / Term / NoFile) + 属性サフィックス (なし / Current / Modified / CurrentModified)
-- @param item table: bufinfo.collect() の item
-- @return string: ハイライトグループ名
local function name_hl_group(item)
    local base = 'Normal'
    if item.is_term then
        base = 'Term'
    elseif item.is_nofile then
        base = 'NoFile'
    end
    local suffix = ''
    if item.is_current then
        suffix = suffix .. 'Current'
    end
    if item.is_modified then
        suffix = suffix .. 'Modified'
    end
    return 'BufCtlName' .. base .. suffix
end

-- バッファに行を書き込み、devicon の色と名前の状態スタイルを extmark で設定する
-- @param rows table[]?: _layout() の結果。省略時は都度計算する
function Picker:_render(rows)
    rows = rows or self:_layout()
    local lines = {}
    for _, row in ipairs(rows) do
        table.insert(lines, row.text)
    end

    vim.api.nvim_set_option_value('modifiable', true, { buf = self.bufnr })
    vim.api.nvim_set_option_value('readonly', false, { buf = self.bufnr })
    vim.api.nvim_buf_set_lines(self.bufnr, 0, -1, false, lines)
    vim.api.nvim_set_option_value('modifiable', false, { buf = self.bufnr })
    vim.api.nvim_set_option_value('readonly', true, { buf = self.bufnr })

    vim.api.nvim_buf_clear_namespace(self.bufnr, ICON_NS, 0, -1)

    for i, row in ipairs(rows) do
        local item = self.items[i]
        -- 名前のハイライト: ベース色 (通常/端末/無名) と状態スタイル
        -- (カレント=下線/変更あり=黄色) を組み合わせて1つのグループにまとめ extmark で付与する
        local name_hl = name_hl_group(item)
        vim.api.nvim_buf_set_extmark(self.bufnr, ICON_NS, i - 1, row.name_start, {
            end_col = row.name_end,
            hl_group = name_hl,
            priority = 100,
        })
        -- devicon 由来のハイライト (アイコンの色をファイル種別で変える)
        if item.icon_hl then
            vim.api.nvim_buf_set_extmark(self.bufnr, ICON_NS, i - 1, row.icon_start, {
                end_col = row.icon_end,
                hl_group = item.icon_hl,
                priority = 200,
            })
        end
    end
end

-- 名前用ハイライトグループの定義 (設定変更を反映できるよう毎回 default なしで定義する)
function Picker:_apply_highlights()
    -- 古い matchadd が残っていれば掃除する (状態表示は extmark に一本化済み)
    vim.fn.clearmatches(self.winid)

    local hl = config.get().highlights or {}
    -- ベース色と属性の組み合わせごとにグループを定義する
    local bases = {
        { name = 'Normal', spec = {} },
        { name = 'Term', spec = hl.term },
        { name = 'NoFile', spec = hl.nofile },
    }
    local suffixes = {
        { suffix = '', attrs = {} },
        { suffix = 'Current', attrs = hl.current },
        { suffix = 'Modified', attrs = hl.modified },
        { suffix = 'CurrentModified', attrs = merge_hl_specs(hl.current, hl.modified) },
    }
    for _, base in ipairs(bases) do
        for _, attr in ipairs(suffixes) do
            local spec = merge_hl_specs(base.spec, attr.attrs)
            vim.api.nvim_set_hl(0, 'BufCtlName' .. base.name .. attr.suffix, spec)
        end
    end
    -- ヘルプ内のセクションヘッダは標準の見出しグループにリンクする
    vim.api.nvim_set_hl(0, 'BufCtlHelpHeader', { link = 'Title' })
end

-- カーソル非表示 / cursorline / 行頭固定
function Picker:_setup_cursor()
    -- 元の guicursor はグローバルに保存し、トグル時の別インスタンスからも復元できるようにする
    -- (既に保存済みなら上書きしない。開き直し時に現在値を元の値として保存しないため)
    if vim.g.bufctl_orig_guicursor == nil then
        vim.g.bufctl_orig_guicursor = vim.o.guicursor
    end
    self.orig_winhighlight = vim.wo[self.winid].winhighlight

    vim.opt.guicursor = "a:ver1"
    vim.wo[self.winid].winhighlight = "Cursor:NormalFloat"
    vim.wo[self.winid].cursorline = true
    -- 余白列を表示しない (初回オープン時から一貫させる)
    vim.api.nvim_set_option_value('signcolumn', 'no', { win = self.winid })

    -- 再オープン時に重複登録しないよう、既存のバッファローカル autocmd を消してから登録
    vim.api.nvim_clear_autocmds({
        group = augroup,
        buffer = self.bufnr,
        event = 'CursorMoved',
    })
    -- カーソルを行頭に固定 (選択行がわかりやすくなる)
    vim.api.nvim_create_autocmd('CursorMoved', {
        group = augroup,
        callback = function()
            vim.cmd("noautocmd normal! 0")
            -- プレビューが開いていれば選択行のバッファ内容へ追従させる
            self:_update_preview()
        end,
        buffer = self.bufnr,
    })
end

-- ピッカー内のキーマップ設定
function Picker:_setup_keymaps()
    local cfg = config.get()
    local buf = self.bufnr
    -- 前回の設定で登録したキーが残らないよう、ピッカーバッファのノーマルマップを削除してから登録する
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(buf, 'n')) do
        vim.api.nvim_buf_del_keymap(buf, 'n', map.lhs)
    end
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.select, "", {
        noremap = true,
        callback = function() self:_on_enter() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.split, "", {
        noremap = true,
        callback = function() self:_on_split() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.vsplit, "", {
        noremap = true,
        callback = function() self:_on_vsplit() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.tab, "", {
        noremap = true,
        callback = function() self:_on_tab() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.delete, "", {
        noremap = true,
        callback = function() self:_on_delete() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.preview, "", {
        noremap = true,
        callback = function() self:_on_preview() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.preview_focus, "", {
        noremap = true,
        callback = function() self:_on_preview_focus() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.help, "", {
        noremap = true,
        callback = function() self:_on_help() end,
    })
    for _, lhs in ipairs(cfg.keymaps.close) do
        vim.api.nvim_buf_set_keymap(buf, 'n', lhs, '', {
            callback = function() self:close() end,
        })
    end
    -- 再オープン時にもプレビュー側のフォーカスキーを最新設定へ追従させる
    self:_setup_preview_keymaps()
end

-- プレビュー内のキーマップ設定 (表示トグル・フォーカス切り替え・プレビューを閉じる)
-- @param force boolean?: true のとき同一設定でも再適用する (ftplugin による上書き対策)
function Picker:_setup_preview_keymaps(force)
    local buf = self.preview_bufnr
    if not (buf and vim.api.nvim_buf_is_valid(buf)) then
        return
    end
    local cfg = config.get()
    -- 登録するキーを設定順に並べる (close は複数キーなので末尾へ展開する)
    local registered = { cfg.keymaps.preview, cfg.keymaps.preview_focus }
    for _, lhs in ipairs(cfg.keymaps.close) do
        table.insert(registered, lhs)
    end
    -- 前回プラグインが登録したキーだけを削除し、ftplugin などのバッファローカルマップは残す
    local old_ok, old_lhs_list = pcall(vim.api.nvim_buf_get_var, buf, 'bufctl_preview_keymaps')
    -- 保存済み lhs が新設定と同じなら削除・再登録をスキップする (force 指定時は除く)
    if not force and old_ok and type(old_lhs_list) == 'table' and #old_lhs_list == #registered then
        local same = true
        for i, lhs in ipairs(registered) do
            if old_lhs_list[i] ~= lhs then
                same = false
                break
            end
        end
        if same then
            return
        end
    end
    if old_ok and type(old_lhs_list) == 'table' then
        for _, lhs in ipairs(old_lhs_list) do
            pcall(vim.api.nvim_buf_del_keymap, buf, 'n', lhs)
        end
    end
    vim.api.nvim_buf_set_keymap(buf, 'n', cfg.keymaps.preview, '', {
        noremap = true,
        callback = function() self:_on_preview() end,
    })
    vim.api.nvim_buf_set_keymap(buf, 'n', cfg.keymaps.preview_focus, '', {
        noremap = true,
        callback = function() self:_on_preview_focus() end,
    })
    -- 閉じるキーはプレビューだけを閉じてピッカーへフォーカスを戻す
    for _, lhs in ipairs(cfg.keymaps.close) do
        vim.api.nvim_buf_set_keymap(buf, 'n', lhs, '', {
            noremap = true,
            callback = function() self:_close_preview() end,
        })
    end
    -- 次回の再設定で削除できるよう、今回登録した lhs をバッファ側に保存する
    vim.api.nvim_buf_set_var(buf, 'bufctl_preview_keymaps', registered)
end

-- キーマップヘルプの表示行を生成する
function Picker:_help_lines()
    local keymaps = config.get().keymaps
    -- close はテーブルなので 1 行に連結する
    local close_keys = type(keymaps.close) == 'table'
        and table.concat(keymaps.close, ' / ')
        or tostring(keymaps.close)
    local entries = {
        -- ヘルプウィンドウ内の説明は英語で表示する
        { key = keymaps.select, desc = 'Switch to selected buffer' },
        { key = keymaps.split, desc = 'Open in horizontal split' },
        { key = keymaps.vsplit, desc = 'Open in vertical split' },
        { key = keymaps.tab, desc = 'Open in new tab' },
        { key = keymaps.delete, desc = 'Delete buffer' },
        { key = keymaps.preview, desc = 'Preview selected buffer' },
        { key = keymaps.preview_focus, desc = 'Toggle picker/preview focus' },
        { key = keymaps.help, desc = 'Show keymap help' },
        { key = close_keys, desc = 'Close picker' },
    }
    local lines = { 'Key maps:' }
    -- キーと説明は2スペースインデントし、単一スペース区切りで並べる (列パディングは行わない)
    for _, entry in ipairs(entries) do
        table.insert(lines, HELP_INDENT .. entry.key .. ' ' .. entry.desc)
    end
    -- バッファ状態ごとのラベル行もインデントして並べ、文字自体は _on_help で extmark により
    -- 実際のスタイル (下線・色) を適用する (説明単語は書かない)
    table.insert(lines, '')
    table.insert(lines, 'Buffer styles:')
    for _, style in ipairs(HELP_BUFFER_STYLES) do
        table.insert(lines, HELP_INDENT .. style.label)
    end
    return lines
end

-- g?: キーマップヘルプをトグル表示する
function Picker:_on_help()
    -- 外部操作などで無効になったヘルプ状態を掃除する
    if self.help_winid and not vim.api.nvim_win_is_valid(self.help_winid) then
        self.help_winid = nil
        self.help_bufnr = nil
        self:_store_help_state()
    end
    -- 既に開いていれば閉じて終わる (トグル)
    if self.help_winid then
        self:_close_help(true)
        return
    end

    local cfg = config.get()
    local lines = self:_help_lines()
    local max_width = 0
    for _, line in ipairs(lines) do
        -- タブや全角文字も含めた描画幅を display_width で統一して測る
        max_width = math.max(max_width, display_width(line))
    end
    -- 余白なしで最長行と同じ幅にする (最低1セル確保)
    local width = math.max(1, max_width)
    local height = #lines

    local bufnr = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    -- ヘルプ内のセクションヘッダとバッファ状態ラベルにハイライトを付ける
    -- (modifiable=false にする前に extmark を付与し、グループ未定義を避けるため先に定義する)
    self:_apply_highlights()
    for row, line in ipairs(lines) do
        if line == 'Key maps:' or line == 'Buffer styles:' then
            vim.api.nvim_buf_set_extmark(bufnr, HELP_NS, row - 1, 0, {
                end_col = #line,
                hl_group = 'BufCtlHelpHeader',
            })
        end
        for _, style in ipairs(HELP_BUFFER_STYLES) do
            if line == HELP_INDENT .. style.label then
                -- 先頭のインデント2スペースは含めず、ラベル文字列のみを覆う
                vim.api.nvim_buf_set_extmark(bufnr, HELP_NS, row - 1, #HELP_INDENT, {
                    end_col = #HELP_INDENT + #style.label,
                    hl_group = style.hl,
                })
            end
        end
    end
    vim.api.nvim_set_option_value('modifiable', false, { buf = bufnr })
    vim.api.nvim_set_option_value('readonly', true, { buf = bufnr })
    -- 外部操作でヘルプウィンドウが閉じられたらバッファも破棄させる
    vim.api.nvim_set_option_value('bufhidden', 'wipe', { buf = bufnr })

    -- ピッカーの隣 (残り幅が広い側) に隙間なく配置する
    local geo = help_geometry(self.winid, width, height)
    local winid = vim.api.nvim_open_win(bufnr, true, {
        width = width,
        height = height,
        col = geo.col,
        row = geo.row,
        focusable = true,
        border = cfg.window.border,
        style = cfg.window.style,
        relative = 'editor',
        anchor = 'NW',
        title = HELP_TITLE,
        title_pos = 'left',
    })

    self.help_winid = winid
    self.help_bufnr = bufnr
    self:_store_help_state()

    -- q / <Esc> / help キーでヘルプを閉じる
    local close_lhs = { 'q', '<Esc>' }
    for _, lhs in ipairs(cfg.keymaps.close) do
        table.insert(close_lhs, lhs)
    end
    table.insert(close_lhs, cfg.keymaps.help)
    for _, lhs in ipairs(close_lhs) do
        vim.api.nvim_buf_set_keymap(bufnr, 'n', lhs, '', {
            noremap = true,
            callback = function() self:_close_help(true) end,
        })
    end
end

-- プレビューバッファの内容とウィンドウ形状を対象 item に合わせて更新する
-- @param item table: プレビュー対象の item
function Picker:_render_preview(item)
    -- ウィンドウだけでなくバッファの有効性も確認し、無効なら閉じて作り直せるようにする
    self:_cleanup_invalid_preview()
    if not (self.preview_winid and self.preview_bufnr) then
        return
    end
    -- 画面いっぱいの高さを先に求める (内容は画面に収まらなくても全行読み込む)
    local geo = preview_geometry(self.winid)
    if not geo then
        -- 画面が狭く収まらない場合は既存のプレビューを閉じて整合を保つ
        self:_close_preview()
        return
    end
    -- 対象バッファと changedtick を比較し、同じ内容なら行の再読み込み・再書き込みを省く
    local same_target = self.preview_target_bufnr == item.bufnr
    local tick_ok, tick = pcall(vim.api.nvim_buf_get_changedtick, item.bufnr)
    if not tick_ok or type(tick) ~= 'number' then
        tick = nil
    end
    local content_changed = not same_target
        or tick == nil
        or self.preview_target_tick ~= tick

    if content_changed then
        -- 同じ対象バッファの再描画のときだけ現在のビューを控え、対象変更時は先頭へ戻す
        local prev_view = nil
        if same_target and self.preview_winid and vim.api.nvim_win_is_valid(self.preview_winid) then
            local ok_view, view = pcall(vim.api.nvim_win_call, self.preview_winid, vim.fn.winsaveview)
            if ok_view and type(view) == 'table' then
                prev_view = view
            end
        end
        local lines = preview_lines(item.bufnr)

        vim.api.nvim_set_option_value('modifiable', true, { buf = self.preview_bufnr })
        vim.api.nvim_set_option_value('readonly', false, { buf = self.preview_bufnr })
        vim.api.nvim_buf_set_lines(self.preview_bufnr, 0, -1, false, lines)
        vim.api.nvim_set_option_value('modifiable', false, { buf = self.preview_bufnr })
        vim.api.nvim_set_option_value('readonly', true, { buf = self.preview_bufnr })

        -- 新しい行数に収まる範囲で元のカーソル・スクロール位置を復元する
        if prev_view and self.preview_winid and vim.api.nvim_win_is_valid(self.preview_winid) then
            local max_row = math.max(1, #lines)
            prev_view.lnum = math.max(1, math.min(max_row, prev_view.lnum or 1))
            prev_view.topline = math.max(1, math.min(max_row, prev_view.topline or 1))
            pcall(vim.api.nvim_win_call, self.preview_winid, function()
                vim.fn.winrestview(prev_view)
            end)
        elseif self.preview_winid and vim.api.nvim_win_is_valid(self.preview_winid) then
            -- 対象バッファが変わった場合はカーソル・スクロールを先頭へリセットする
            pcall(vim.api.nvim_win_call, self.preview_winid, function()
                vim.fn.winrestview({ lnum = 1, col = 0, topline = 1, topfill = 0, leftcol = 0, skipcol = 0 })
            end)
        end
        -- 次回の再描画判定用に描画した対象バッファと changedtick を保持する
        self.preview_target_bufnr = item.bufnr
        self.preview_target_tick = tick
        -- 別インスタンスで再表示しても再描画を省略できるようグローバルにも保存する
        self:_store_preview_state()
    end

    -- 対象バッファの filetype をプレビューに反映する (任意・失敗しても続行)
    local ft_ok, ft = pcall(vim.api.nvim_get_option_value, 'filetype', { buf = item.bufnr })
    if ft_ok and type(ft) == 'string' then
        pcall(vim.api.nvim_set_option_value, 'filetype', ft, { buf = self.preview_bufnr })
    end

    -- 内容が少なくてもプレビュー領域いっぱいの高さを維持し、位置・サイズ・ボーダーを最新化する
    -- ボーダーも設定に合わせて更新し、geometry の計算と実ウィンドウの厚みを一致させる
    pcall(vim.api.nvim_win_set_config, self.preview_winid, {
        relative = 'editor',
        anchor = 'NW',
        row = geo.row,
        col = geo.col,
        width = geo.width,
        height = geo.height,
        border = config.get().window.border,
        title = PREVIEW_TITLE,
        title_pos = 'left',
    })
    -- filetype 設定で ftplugin が同じキーを上書きすることがあるため、強制的に再適用する
    self:_setup_preview_keymaps(true)
end

-- プレビューが開いていれば選択行のバッファへ追従させ、対象が無ければ閉じる
function Picker:_update_preview()
    if not (self.preview_winid or self.preview_bufnr) then
        return
    end
    local win_ok = self.preview_winid ~= nil and vim.api.nvim_win_is_valid(self.preview_winid)
    local buf_ok = self.preview_bufnr ~= nil and vim.api.nvim_buf_is_valid(self.preview_bufnr)
    -- 外部操作でウィンドウ・バッファが閉じられた場合は無効状態を掃除して終わる
    if not (win_ok and buf_ok) then
        self:_cleanup_invalid_preview()
        return
    end
    local item = self.items[vim.fn.line('.')]
    if not item or not item.bufnr or not vim.api.nvim_buf_is_valid(item.bufnr) then
        self:_close_preview()
        return
    end
    self:_render_preview(item)
end

-- p: 選択中バッファのプレビューをトグル表示する
function Picker:_on_preview()
    -- 外部操作で無効になったプレビュー状態を掃除する
    self:_cleanup_invalid_preview()
    -- 既に開いていれば閉じて終わる (トグル)
    -- プレビュー側から呼ばれた場合も選択行を参照せずに閉じる
    if self.preview_winid then
        self:_close_preview()
        return
    end
    local item = self:_selected_item()
    if not item then
        return
    end

    -- 画面いっぱいの高さを先に求め、収まらなければ開かない
    local geo = preview_geometry(self.winid)
    if not geo then
        return
    end
    -- プレビュー用の空スクラッチバッファを作成する (内容と全行読み込みは _render_preview で行う)
    local bufnr = vim.api.nvim_create_buf(false, true)
    -- 外部操作でウィンドウが閉じられたらバッファも破棄させる
    vim.api.nvim_set_option_value('bufhidden', 'wipe', { buf = bufnr })

    local cfg = config.get()
    -- focusable=true でフォーカス移動を許可する (enter=false なので開いた直後はピッカーのまま)
    local winid = vim.api.nvim_open_win(bufnr, false, {
        width = geo.width,
        height = geo.height,
        row = geo.row,
        col = geo.col,
        focusable = true,
        border = cfg.window.border,
        style = cfg.window.style,
        relative = 'editor',
        anchor = 'NW',
        title = PREVIEW_TITLE,
        title_pos = 'left',
    })
    self.preview_winid = winid
    self.preview_bufnr = bufnr
    -- 新規作成したプレビューは前の対象バッファの状態を引き継がない
    self.preview_target_bufnr = nil
    self.preview_target_tick = nil
    self:_store_preview_state()
    -- filetype の反映とキーマップ設定も含めて描画する
    self:_render_preview(item)
end

-- P: ピッカーとプレビューの間でフォーカスを切り替える
function Picker:_on_preview_focus()
    -- 外部操作で無効になったプレビュー状態を掃除する
    self:_cleanup_invalid_preview()
    -- プレビューが無い・無効なら何もせず現在のフォーカスを維持する
    if not (self.preview_winid and vim.api.nvim_win_is_valid(self.preview_winid)
        and self.preview_bufnr and vim.api.nvim_buf_is_valid(self.preview_bufnr)) then
        return
    end
    local current = vim.api.nvim_get_current_win()
    if current == self.preview_winid then
        -- プレビューにいる場合はピッカーへ戻る
        if self.winid and vim.api.nvim_win_is_valid(self.winid) then
            vim.fn.win_gotoid(self.winid)
        end
    elseif self.winid and vim.api.nvim_win_is_valid(self.winid) and current == self.winid then
        -- ピッカーにいる場合はプレビューへ移動する
        vim.fn.win_gotoid(self.preview_winid)
    end
end

-- Enter: 選択行のバッファに移動
function Picker:_on_enter()
    local item = self:_selected_item()
    if not item then
        return
    end

    self:close()
    vim.fn.win_gotoid(self.pre_winid)
    vim.cmd("b " .. item.bufnr)
    self:_notify("Switched to " .. item.name, vim.log.levels.INFO)
end

-- 選択行のバッファを別の開き方で開く共通処理
-- @param open_cmd string: 分割・タブを増やすコマンド
-- @param notify_prefix string: 開き方に応じた通知の接頭辞
function Picker:_open_selected(open_cmd, notify_prefix)
    local item = self:_selected_item()
    if not item then
        return
    end

    self:close()
    vim.fn.win_gotoid(self.pre_winid)
    -- 変更ありバッファや端末バッファでも安全なよう、ウィンドウを増やしてから対象を割り当てる
    vim.cmd(open_cmd)
    vim.api.nvim_win_set_buf(0, item.bufnr)
    self:_notify(notify_prefix .. ": " .. item.name, vim.log.levels.INFO)
end

-- s: 選択行のバッファを水平分割で開く
function Picker:_on_split()
    self:_open_selected("split", "Opened in split")
end

-- v: 選択行のバッファを垂直分割で開く
function Picker:_on_vsplit()
    self:_open_selected("vsplit", "Opened in vsplit")
end

-- t: 選択行のバッファを新しいタブで開く
function Picker:_on_tab()
    self:_open_selected("tab split", "Opened in tab")
end

-- D: 選択行のバッファを削除 (条件付き)
function Picker:_on_delete()
    local item = self:_selected_item()
    if not item then
        return
    end
    -- カレントバッファと端末バッファは削除不可
    if item.is_current then
        self:_notify("Cannot delete the current buffer", vim.log.levels.ERROR)
        return
    end
    if item.is_term then
        self:_notify("Cannot delete a terminal buffer", vim.log.levels.ERROR)
        return
    end
    -- 変更ありバッファは確認を取る
    if item.is_modified then
        local ok = vim.fn.input("[BufCtl] " .. item.name .. " has unsaved changes. Press y to delete > ") == 'y'
        if not ok then
            self:_notify("Deletion cancelled", vim.log.levels.INFO)
            return
        end
    end

    vim.cmd("bd! " .. item.bufnr)
    self.items, self.longest = bufinfo.collect(self.pre_winid)

    -- 全削除したらピッカーを閉じる
    if #self.items < 1 then
        self:close()
        return
    end

    self:_refresh_after_delete()
end

-- 削除後の再描画とウィンドウサイズ更新
function Picker:_refresh_after_delete()
    local rows = self:_layout()
    self:_render(rows)
    vim.api.nvim_win_set_config(self.winid, {
        height = #self.items,
        width = self:_window_width(rows),
        title = PICKER_TITLE,
        title_pos = 'left',
    })
    -- 行数が減ってカーソルが範囲外にならないよう、有効範囲にクランプして設定する
    local row = math.min(vim.api.nvim_win_get_cursor(self.winid)[1], #self.items)
    vim.api.nvim_win_set_cursor(self.winid, { row, 0 })
    -- ピッカー幅・高さの変化に合わせてヘルプも再配置する
    self:_refresh_help()
    -- プレビューが開いていれば削除後の選択行に合わせて更新する
    self:_update_preview()
end

return Picker
