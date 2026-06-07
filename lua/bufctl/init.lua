-- BufCtl エントリポイント
-- 公開 API (setup / open) と :BufCtl コマンド / <leader>b を提供する

local Picker = require('bufctl.picker')
local config = require('bufctl.config')

local M = {}

-- ユーザー設定をマージ。キーマップ・アイコン・ウィンドウ設定を上書き可能
function M.setup(opts)
    config.setup(opts)
    vim.api.nvim_set_keymap("n", config.get().keymaps.open, '', {
        noremap = true,
        callback = M.open,
        desc = 'BufCtl: open buffer picker',
    })
end

-- 新しいピッカーインスタンスを作成して開く
function M.open()
    local picker = Picker.new()
    picker:open()
end

vim.api.nvim_create_user_command("BufCtl", M.open, { desc = "Open BufCtl buffer picker" })

return M
