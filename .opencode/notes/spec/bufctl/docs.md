---
topic: docs
kind: spec
updated: 2026-12-25
commit: f258507
---

# docs

## 現在の仕様

### ユーザー向けドキュメント

- ユーザー向け文言（`:help bufctl`、`g?` のヘルプウィンドウ、通知メッセージ、`README.md`）は英語で書く。コードコメントは日本語（`AGENTS.md`）。
- `README.md`:
  - 冒頭でピッカーの開き方と主なキー（`<Enter>` / `s` / `v` / `t` / `D` / `p` / `P` / `g?` / `q`・`<Esc>`）、プレビューの挙動、各フロートのタイトル、キーマップヘルプの配置ルールを説明する。
  - Requirements: Neovim 0.9.5+。
  - Installation: lazy.nvim / packer.nvim / vim-plug / `vim.pack.add`（Neovim 0.12+）。
  - Setup: 明示的な `setup()` が必要で、デフォルト設定例（`notifications` / `icons` / `keymaps` / `window` / `highlights`）を記載する。
  - `position` の4値と不正値時の `'bottom-left'` フォールバック、タブライン・ステータスラインのマージン、`anchor` / `row` / `col` の上書き規則、`relative` 変更時の注意を説明する。
  - `setup()` 再呼び出し時はデフォルトからマージし前回の上書きを引き継がないこと、`notifications` の抑止範囲を説明する。
  - 同名バッファの祖先ディレクトリ表示、アイコンの余白ルール（アイコン文字列に前後スペースを入れない）、バッファ状態の色・下線の表、`link` 指定の解決とマージを説明する。
  - `:BufCtl` / `require('bufctl').open()`、任意依存 `nvim-web-devicons`、`checkhealth bufctl` の案内を記載する。
- `doc/bufctl.txt`（Vim ヘルプ、`help bufctl`）:
  - タグ: `*bufctl.txt*`, `*bufctl*`, `*bufctl-contents*`, `*bufctl-introduction*`, `*bufctl-requirements*`, `*bufctl-installation*`, `*bufctl-setup*`, `*bufctl-keymaps*`, `*bufctl-commands*`, `*bufctl-config*`, `*bufctl-health*`。
  - 8セクション構成: 1. INTRODUCTION / 2. REQUIREMENTS / 3. INSTALLATION / 4. SETUP / 5. KEYMAPS / 6. COMMANDS AND API / 7. CONFIGURATION NOTES / 8. HEALTH CHECK。
  - 内容は `README.md` と対応する最小限の利用情報（要件、インストール、セットアップ例、キーマップ、コマンド/API、同名バッファ・アイコン余白・バッファ状態・`link` の注記、`:checkhealth bufctl`）。
  - コードブロックは列0の説明文末に `>lua` または `>vim` を書いて開き、列0の `<` で閉じる（裸の `>` は使わない）。
  - 本文は日本語を含めない（アイコン設定例の行はテストで除外される）。
  - セットアップ例のデフォルト値・注記・見出しは `lua/bufctl/config.lua` とコードの仕様に一致させる。

### ドキュメントのテスト（`tests/run.lua` の `suite("doc/bufctl.txt")`）

- `doc/bufctl.txt` の存在、主要タグ、8つの見出し、`max_width = 80`・`<leader>b`・`preview = 'p'`・`preview_focus = 'P'` などのデフォルト値、`window.anchor` / `row` / `col` の注記文言、プレビュー節の `keymaps.close`・`q` / `<Esc>`・「close only the preview and return focus to the picker」、`checkhealth bufctl` の案内、`vim.pack.add({` と `Neovim 0.12+`、`vim-plug` の `:PlugInstall` と再起動の案内を検証する。
- コードブロックの開閉数一致、`>lua` と `>vim` が両方存在すること、裸の `>` が無いこと、各ブロックが開始行直後にコード本体を持ち行頭 `<` で閉じられていること、本文に日本語（U+3000〜U+9FFF）が残っていないことを検証する。
- 設定やキーの文言を変更した場合は `doc/bufctl.txt` とこのテストの両方を更新する必要がある。

## 注釈（現在の仕様ではない情報）

なし
