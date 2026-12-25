---
topic: health
kind: spec
updated: 2026-12-25
commit: f258507
---

# health

## 現在の仕様

### モジュール（`lua/bufctl/health.lua`）

- `:checkhealth bufctl` から `M.check()` が呼ばれる（Neovim は `lua/<name>/health.lua` を探索する）。
- `MIN_VERSION = { 0, 9, 5 }` が必須の最低 Neovim バージョン。
- `compare_versions(a, b)` は1〜3番目（欠落は0）を比較し、`a < b` なら -1、等しいなら 0、`a > b` なら 1 を返す。
- `M.check()` は最初に `vim.health` がテーブルで `start` / `ok` / `info` / `error` が全て関数であることを確認し、満たなければ何もせず return する（API 欠損環境で落ちない）。
- `vim.health.start("bufctl")` を呼んだ後、以下を順に検証する:

1. Neovim バージョン
   - `vim.version()` の `major` / `minor` / `patch`（欠落は0）を `compare_versions` で `MIN_VERSION` と比較する。
   - 要件を満たす: `ok("Neovim <major>.<minor>.<patch> (requires >= 0.9.5)")`
   - 満たさない: `error("Neovim <major>.<minor>.<patch> is too old (requires >= 0.9.5)")`
2. 任意依存 `nvim-web-devicons`
   - `pcall(require, "nvim-web-devicons")` が成功: `ok("nvim-web-devicons is available (optional)")`
   - 失敗: `info("nvim-web-devicons is not installed (optional; falls back to plain icons)")`
3. プラグイン本体のロード
   - `pcall(require, "bufctl")` が成功しテーブルなら `ok("require('bufctl') loaded")`
   - それ以外は `error("require('bufctl') failed: " .. tostring(bufctl))`
4. 設定の確認
   - `pcall(require, "bufctl.config")` がテーブルでなければ `error("require('bufctl.config') failed: " .. tostring(config))`
   - `pcall(config.get)` がテーブルを返さなければ `error("config.get() failed: " .. tostring(cfg))`
   - `cfg.icons` / `cfg.keymaps` / `cfg.window` が全てテーブルなら `ok("configuration is available (icons / keymaps / window)")`
   - いずれかがテーブルでなければ `error("configuration is incomplete (icons / keymaps / window must be tables)")`

### テストとの関係

- `tests/run.lua` の `suite("health.lua")` は、`vim.health` をモックした検証（正常時・バージョン不足時・設定欠損時・部分モック時の安全な return）を全バージョンで実行する。
- 実 `vim.health` API を直接呼ぶ `pcall(health.check)` の検証は `vim.fn.has("nvim-0.10") == 1` のときのみ実行する（Neovim 0.9.5 の `vim.health.start()` が `:checkhealth` 実行コンテキスト外で失敗するため）。経緯は `spec/neovim-compat/picker-and-tests.md` を参照。

## 注釈（現在の仕様ではない情報）

なし
