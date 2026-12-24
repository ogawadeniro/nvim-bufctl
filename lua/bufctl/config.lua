-- 設定モジュール
-- デフォルト値を持ち、setup() でユーザー設定をマージする

local M = {}

local defaults = {
    -- 通知を有効にするか（false は WARN 未満の通知（TRACE/DEBUG/INFO）を抑止し、WARN/ERROR 通知は常に表示する）
    notifications = true,
    -- 各バッファ種別に付与するアイコン文字列（前後スペースを含めない。余白は表示行の構築側で付与する）
    icons = {
        dir = "󰉋",
        term = "",
        file = "",
        -- current は互換性のため残しているが表示には使わない
        -- (カレントバッファは名前の下線 highlights.current で示す)
        current = "▶",
        -- modified は互換性のため残しているが表示には使わない
        -- (変更ありバッファは名前の太字 highlights.modified で示す)
        modified = "",
    },
    -- フロートウィンドウの設定 (nvim_open_win に渡す)
    window = {
        border = 'rounded',
        style = 'minimal',
        relative = 'editor',
        -- ウィンドウを表示する隅 (top-left / top-right / bottom-left / bottom-right)
        position = 'bottom-left',
        -- anchor の上書き ('NW'/'NE'/'SW'/'SE' のときのみ有効)。それ以外は position から自動決定する
        anchor = false,
        -- 表示内容の最大幅 (表示セル数)。超える行は末尾を '…' で省略する
        max_width = 80,
        -- ウィンドウ位置の上書き (数値指定時のみ)。false/未指定は position の自動配置を使う
        row = false,
        col = false,
    },
    -- ピッカー内で使うキーマップ
    keymaps = {
        open = '<leader>b',
        select = '<Enter>',
        split = 's',
        vsplit = 'v',
        tab = 't',
        delete = 'D',
        -- 選択バッファのプレビュー表示を切り替えるキー
        preview = 'p',
        -- ピッカーとプレビューの間でフォーカスを切り替えるキー
        preview_focus = 'P',
        help = 'g?',
        close = { 'q', '<Esc>' },
    },
    -- バッファ名の状態表示に使う文字スタイル・色の設定 (組み合わせ可能)
    highlights = {
        -- カレントバッファの名前を下線にする
        current = { underline = true },
        -- 変更ありバッファの名前を太字にする
        modified = { bold = true },
        -- 端末バッファの名前の色
        term = { fg = '#a6e3a1' },
        -- 無名バッファ (No Name) の名前の色
        nofile = { fg = '#6c7086' },
        -- indicator は後方互換のため残しているが表示には使わない
        indicator = { fg = '#89b4fa', bold = true },
    },
}

local state = vim.deepcopy(defaults)

-- 毎回デフォルトの deepcopy からマージする (再呼び出しで前回の指定を引き継がない)
function M.setup(opts)
    state = vim.tbl_deep_extend('force', vim.deepcopy(defaults), opts or {})
end

function M.get()
    return state
end

return M
