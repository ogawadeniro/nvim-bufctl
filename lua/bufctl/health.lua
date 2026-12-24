-- :checkhealth bufctl 用のヘルスチェック
-- Neovim 0.9.5 以上で動作する vim.health API のみを使う

local M = {}

-- 必須の最低 Neovim バージョン
local MIN_VERSION = { 0, 9, 5 }

-- バージョンの数値テーブルを比較する (a < b なら -1、等しいなら 0、a > b なら 1)
local function compare_versions(a, b)
    for i = 1, 3 do
        local x = a[i] or 0
        local y = b[i] or 0
        if x < y then
            return -1
        elseif x > y then
            return 1
        end
    end
    return 0
end

-- ヘルスチェック本体 (:checkhealth bufctl から呼ばれる)
function M.check()
    -- vim.health が無い環境や API が欠けている環境でもエラーで落ちないようにする
    local h = vim.health
    if type(h) ~= "table"
        or type(h.start) ~= "function"
        or type(h.ok) ~= "function"
        or type(h.info) ~= "function"
        or type(h.error) ~= "function" then
        return
    end
    h.start("bufctl")

    -- Neovim バージョンが最低要件を満たすか確認する
    local version = vim.version()
    local current = { version.major or 0, version.minor or 0, version.patch or 0 }
    local version_str = string.format("%d.%d.%d", current[1], current[2], current[3])
    if compare_versions(current, MIN_VERSION) >= 0 then
        h.ok("Neovim " .. version_str .. " (requires >= 0.9.5)")
    else
        h.error("Neovim " .. version_str .. " is too old (requires >= 0.9.5)")
    end

    -- 任意依存 nvim-web-devicons の有無を報告する (無くても正常)
    local has_devicons = pcall(require, "nvim-web-devicons")
    if has_devicons then
        h.ok("nvim-web-devicons is available (optional)")
    else
        h.info("nvim-web-devicons is not installed (optional; falls back to plain icons)")
    end

    -- プラグイン本体がロード可能か確認する
    local ok, bufctl = pcall(require, "bufctl")
    if ok and type(bufctl) == "table" then
        h.ok("require('bufctl') loaded")
    else
        h.error("require('bufctl') failed: " .. tostring(bufctl))
    end

    -- 設定が取得でき、主要テーブルが存在するか確認する
    local cfg_ok, config = pcall(require, "bufctl.config")
    if cfg_ok and type(config) == "table" then
        local get_ok, cfg = pcall(config.get)
        if get_ok and type(cfg) == "table" then
            if type(cfg.icons) == "table" and type(cfg.keymaps) == "table" and type(cfg.window) == "table" then
                h.ok("configuration is available (icons / keymaps / window)")
            else
                h.error("configuration is incomplete (icons / keymaps / window must be tables)")
            end
        else
            h.error("config.get() failed: " .. tostring(cfg))
        end
    else
        h.error("require('bufctl.config') failed: " .. tostring(config))
    end
end

return M
