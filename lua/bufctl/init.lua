-- BufCtl エントリポイント
-- 公開 API (setup / open) と :BufCtl コマンド / <leader>b を提供する

local Picker = require('bufctl.picker')
local config = require('bufctl.config')

local M = {}

-- 前回 setup() で登録したグローバルキーマップの lhs (再設定時の削除用)
local open_lhs = nil

-- ユーザー設定をマージ。キーマップ・アイコン・ウィンドウ設定を上書き可能
function M.setup(opts)
    config.setup(opts)
    local lhs = config.get().keymaps.open
    -- lhs が変わった場合は前回のマップを削除して古いキーが残らないようにする
    if open_lhs and open_lhs ~= lhs then
        pcall(vim.keymap.del, 'n', open_lhs)
    end
    vim.keymap.set("n", lhs, M.open, {
        desc = 'BufCtl: open buffer picker',
    })
    open_lhs = lhs
end

-- 新しいピッカーインスタンスを作成して開く
function M.open()
    local picker = Picker.new()
    picker:open()
end

vim.api.nvim_create_user_command("BufCtl", M.open, { desc = "Open BufCtl buffer picker" })

return M
