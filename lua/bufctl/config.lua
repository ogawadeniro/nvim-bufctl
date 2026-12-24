-- 設定モジュール
-- デフォルト値を持ち、setup() でユーザー設定をマージする

local M = {}

local defaults = {
    -- 各バッファ種別に付与するアイコン文字列
    icons = {
        dir = " 󰉋 ",
        -- 端末アイコンのグリフは右寄りなので、先頭スペースを省き末尾に2つ入れて位置を調整する
        term = "  ",
        file = "  ",
        current = "▶",
        modified = " ",
    },
    -- フロートウィンドウの設定 (nvim_open_win に渡す)
    window = {
        border = 'rounded',
        style = 'minimal',
        relative = 'editor',
        anchor = 'SW',
    },
    -- ピッカー内で使うキーマップ
    keymaps = {
        open = '<leader>b',
        select = '<Enter>',
        delete = 'D',
        close = { 'q', '<Esc>' },
    },
    -- ハイライトグループの色設定
    highlights = {
        indicator = { fg = '#89b4fa', bold = true },
        modified = { fg = '#f9e2af' },
        term = { fg = '#a6e3a1' },
        nofile = { link = 'Statement' },
    },
}

local state = vim.deepcopy(defaults)

function M.setup(opts)
    state = vim.tbl_deep_extend('force', state, opts or {})
end

function M.get()
    return state
end

return M
