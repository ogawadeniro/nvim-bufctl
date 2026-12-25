---
topic: tests-ci
kind: spec
updated: 2026-12-25
commit: f258507
---

# tests-ci

## 現在の仕様

### テストランナー（`tests/run.lua`）

- 依存なしの自作 Lua テストランナー。Neovim の `-l` で実行する。
- 起動時に `debug.getinfo(1, "S").source` からスクリプトのパスを取り、`repo_root = fnamemodify(script_path, ":p:h:h")` を求めて `vim.opt.runtimepath:prepend(repo_root)` する（`--clean` でもリポジトリを読み込めるようにするため。どのディレクトリから実行しても動く）。
- 自リポジトリの `plugin/bufctl.lua` だけを `pcall(dofile, repo_root .. "/plugin/bufctl.lua")` で読み込み、結果を `plugin_ok` / `plugin_err` に保持する（他プラグインには影響させない）。
- アサーション:
  - `assert_eq(got, expected, msg)` — 不一致で失敗カウント
  - `assert_true(got, msg)` — falsy で失敗カウント
  - `assert_table_contains(t, key, msg)` — `t[key] == nil` で失敗カウント
  - 成功は `passed`、失敗は `failed` を加算し、`✓` / `✗` を出力する。
  - `suite(name, fn)` は見出し `--- <name> ---` を出力し、`pcall(fn)` でスイート全体のエラーを `SUITE ERROR` として失敗カウントする。
- 最後に `=== <passed> passed, <failed> failed ===` を出力し、失敗があれば `os.exit(1)`、無ければ `os.exit(0)`。`qa!` を先に実行すると終了コードが 0 になるため `os.exit` のみで終了する。
- テストはモジュールを直接 `require` し、`vim.g.bufctl_*` の退避・初期化・復元、ウィンドウ/バッファの作成と後始末、`vim.notify` / `vim.health` / `vim.version` / `package.loaded["bufctl.config"]` のモックを各スイート内で行う。
- バージョン差を吸収するトップレベルヘルパー: `config_number(value)` と `win_config(winid)`（`nvim_win_get_config()` の `row` / `col` を数値化する）。テスト内のウィンドウ設定取得は `win_config()` に統一する。詳細は `spec/neovim-compat/picker-and-tests.md`。

### テストスイート構成（全39スイート）

- ローダ・公開 API・設定:
  - `plugin/bufctl.lua` / `require('bufctl')` / `config.lua` / `通知設定` / `コマンド・キーマップ`
- バッファ情報と表示行:
  - `bufinfo.lua` / `同名バッファのディレクトリ表示` / `devicons と位置情報` / `行レイアウトとカスタムアイコン`
- ハイライト:
  - `名前ハイライトグループの定義` / `バッファ名のハイライト`
- ピッカー本体:
  - `picker.lua (new)` / `(開閉)` / `(最大幅と省略表示)` / `(表示幅計測)` / `(ウィンドウ位置設定)` / `(削除後の幅再計算)` / `(削除後処理)` / `(分割・タブで開く)` / `(キーマップ再設定)` / `(ウィンドウタイトル)`
- キーマップヘルプ:
  - `picker.lua (キーマップヘルプ)` / `(ヘルプ配置計算)` / `(ヘルプの隣接配置)`
- プレビュー:
  - `picker.lua (バッファプレビュー)` / `(プレビューのスクロール)` / `(プレビューを閉じるキー)` / `(プレビューの再描画と ftplugin)` / `(プレビューの再表示)` / `(プレビューの削除後追従)` / `(プレビュー配置計算)` / `(プレビューの余白追従)` / `(狭い画面でのプレビュー)` / `(右隅配置のプレビュー)` / `(relative=win のプレビュー)` / `(プレビュー外部クローズ)` / `(プレビューフォーカス)`
- ヘルスチェック:
  - `health.lua`
- ドキュメント:
  - `doc/bufctl.txt`

### 実行方法（`Makefile`）

- `make test`: `nvim --headless --clean -l tests/run.lua`。
- `make run`: `nvim --cmd "set rtp^=$(CURDIR)"`（開発用にローカルのコードを runtimepath 先頭へ追加して起動）。
- `.PHONY: run test`。ビルド・フォーマッタ・リンタの設定はない。

### CI（`.github/workflows/test.yml`）

- 名前 `Test`。トリガ: `push` の `branches: [main]` と `pull_request`。
- `permissions: contents: read`。
- ジョブ `test`（`runs-on: ubuntu-latest`）、`fail-fast: false`、マトリクス `nvim`: `v0.9.5` / `v0.10.4` / `v0.11.0` / `stable`。
- ステップ:
  1. `actions/checkout@v4`
  2. `rhysd/action-setup-vim@v1`（`neovim: true`, `version: ${{ matrix.nvim }}`）
  3. `make test`
  4. `nvim --headless --clean -c "helptags doc" -c "q"`（ヘルプタグ生成）
  5. `nvim --headless --clean --cmd "set rtp+=." -c "checkhealth bufctl" -c "qa!"`（ヘルスチェック実行）
- Neovim バージョン差への対応（座標正規化、`none` ボーダーの `nil` 許容、`vim.health` 実 API テストの 0.10 以降限定）は `spec/neovim-compat/picker-and-tests.md` を参照。

## 注釈（現在の仕様ではない情報）

> [!NOTE] 経緯: テスト件数は Neovim 0.9.5 では実 `health.check()` の1件をスキップするため、0.10 以降より1件少なくなる（`spec/neovim-compat/picker-and-tests.md` の記録では 0.9.5 が 1824 passed、0.10.4・0.11.0・stable が 1825 passed）。
