---
topic: overview
kind: spec
updated: 2026-12-25
commit: 186b7c7
---

# overview

## 現在の仕様

### ファイル構成と役割

- `plugin/bufctl.lua` — `require('bufctl')` のみ。プラグインロード時に `lua/bufctl/init.lua` を読み込ませる。
- `lua/bufctl/init.lua` — 公開 API (`M.setup(opts)` / `M.open()`)、`:BufCtl` コマンド登録、`<leader>b` グローバルキーマップ登録。
- `lua/bufctl/config.lua` — デフォルト設定と `setup()` によるマージ、`get()`。詳細は `spec/bufctl/config.md`。
- `lua/bufctl/bufinfo.lua` — `buflisted` バッファの収集と表示行・アイコン・位置情報の生成（純粋データ、UIなし）。詳細は `spec/bufctl/bufinfo.md`。
- `lua/bufctl/picker.lua` — フロートウィンドウのピッカー本体（状態・ウィンドウ・描画・キーマップ・アクション・プレビュー・キーマップヘルプ）。詳細は `spec/bufctl/picker-window.md` / `spec/bufctl/picker-actions.md` / `spec/bufctl/preview.md` / `spec/bufctl/help.md`。
- `lua/bufctl/health.lua` — `:checkhealth bufctl` のチェック。詳細は `spec/bufctl/health.md`。
- `doc/bufctl.txt` / `README.md` — 英語のユーザー向けドキュメント。詳細は `spec/bufctl/docs.md`。
- `tests/run.lua` / `Makefile` / `.github/workflows/test.yml` — テストと CI。詳細は `spec/bufctl/tests-ci.md`（バージョン互換の詳細は `spec/neovim-compat/picker-and-tests.md`）。
- `AGENTS.md` — 開発の規約と `.opencode/notes/INDEX.md` 以下のコンテキストノートへの参照入口。

### 公開 API（`lua/bufctl/init.lua`）

- `M.setup(opts)`
  - 先に `config.setup(opts)` を呼び、その後 `config.get().keymaps.open` を取得する。
  - その lhs を `vim.keymap.set('n', lhs, M.open, { desc = 'BufCtl: open buffer picker' })` でグローバル登録する。
  - モジュールローカル変数 `open_lhs` に前回 `setup()` で登録した lhs を保持し、lhs が変わった場合だけ `pcall(vim.keymap.del, 'n', open_lhs)` で旧マップを削除する。
  - ユーザーが明示的に `setup()` を呼ぶ必要がある（`require('bufctl')` だけではキーマップは登録されないが、`:BufCtl` コマンドはモジュールロード時に登録される）。
- `M.open()`
  - `Picker.new()` で新しい Picker インスタンスを作り、`picker:open()` を呼ぶ。
- `:BufCtl` ユーザーコマンド
  - `lua/bufctl/init.lua` のモジュールロード時に `vim.api.nvim_create_user_command('BufCtl', M.open, { desc = 'Open BufCtl buffer picker' })` で作成される。`plugin/bufctl.lua` の `require('bufctl')` によりプラグインロード時に登録される。
  - 引数なし。`:BufCtl` 実行は `M.open()` と等価。

### 要件・依存

- 最低 Neovim バージョンは 0.9.5。`lua/bufctl/health.lua` の `MIN_VERSION = { 0, 9, 5 }`、`README.md`、`doc/bufctl.txt` が 0.9.5+ を記載している。
- 必須外部依存なし。
- 任意依存 `nvim-web-devicons` は `pcall(require, ...)` で読み込み、無くても動作する（アイコンのフォールバックは `spec/bufctl/bufinfo.md`）。
- 確認 UI には `vim.fn.input` を使う（`D` キーで変更ありバッファを削除するとき）。

### 既定キーマップ（全体像）

- `<leader>b`（`keymaps.open`）— ピッカーを開く（グローバルマップ、`setup()` で登録）。
- ピッカー内: `<Enter>` 選択へ移動、`s` 水平分割、`v` 垂直分割、`t` 新規タブ、`D` 削除、`p` プレビュー、`P` ピッカー/プレビュー間フォーカス、`g?` キーマップヘルプ、`q` / `<Esc>` 閉じる（いずれも `config.keymaps` で変更可能）。
- 各キーの実装は `spec/bufctl/picker-actions.md` を参照。

## 注釈（現在の仕様ではない情報）

> [!NOTE] 経緯: `setup()` は再呼び出しのたびに `open_lhs` と比較して旧マップを削除するため、`keymaps.open` を変更した再 `setup()` でも古いキーが残らない。
