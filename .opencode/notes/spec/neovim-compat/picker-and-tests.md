---
topic: picker-and-tests
kind: spec
updated: 2026-12-25
commit: 76d4db8
---

# picker-and-tests

## 現在の仕様

- プラグイン全体の仕様は `spec/bufctl/` 配下の各ノートを参照。このノートは Neovim バージョン互換に関する差分・制約を扱う。

### 対応バージョンと CI

- 最低要件は Neovim 0.9.5（`lua/bufctl/health.lua` の `MIN_VERSION = { 0, 9, 5 }`、README・`:help bufctl` も 0.9.5+）。
- `.github/workflows/test.yml` のマトリクスは `v0.9.5` / `v0.10.4` / `v0.11.0` / `stable` で、各バージョンで `make test`、`helptags doc`、`:checkhealth bufctl` を実行する。

### `lua/bufctl/picker.lua`

- `config_number(value)` が `nvim_win_get_config()` 由来の座標値を数値に正規化する。値がテーブルのときは `value[false]` を取り出し、数値でなければ `0` を返す（Neovim 0.9 系の `row` / `col` は `{ [false] = 座標, [true] = ... }` のテーブルで返るため）。テスト用に `Picker._config_number` として公開し、数値・テーブル・不正値の正規化を検証している。
- `picker_outer_frame(picker_winid)` の `relative == 'editor'` 経路では `pcfg.col` と `pcfg.row` を `config_number()` 経由で数値化してから anchor 補正・クランプの算術に使う。
- `border_thickness(border)` は `border == nil` でも `{ top = 0, right = 0, bottom = 0, left = 0 }` を返すため、`nvim_win_get_config()` が `border` フィールドを返さない環境でも動作する。

### `tests/run.lua`

- トップレベルに `config_number(value)` と `win_config(winid)` を定義している。`win_config()` は `vim.api.nvim_win_get_config(winid)` の `row` / `col` を `config_number()` で数値化した設定テーブルを返す。
- テスト内のウィンドウ設定取得は `win_config()` に統一しており、生の `vim.api.nvim_win_get_config()` を直接使わない。
- `none` ボーダーの検証では、Neovim 0.9.5 / 0.10.4 / 0.11.0 で `border = 'none'` のウィンドウの `border` が `nil`（省略）になる場合があり、0.13.0 では `"none"` を返すため、`none_cfg.border == nil or none_cfg.border == "none"` を検査する。
- `suite("health.lua")` では実 `vim.health` API を直接使う `pcall(health.check)` を `vim.fn.has("nvim-0.10") == 1` の場合のみ実行する。`vim.health` をモックした検証（正常時・バージョン不足時・依存なし時など）は全バージョンで実行する。

## 注釈（現在の仕様ではない情報）

> [!NOTE] 経緯: CI で v0.9.5 / v0.10.4 / v0.11.0 が落ち stable が成功していた原因への修正（コミット `7197553`）。
> - Neovim 0.9.5 の `nvim_win_get_config()` が `row` / `col` をテーブルで返し、`picker_outer_frame()` の算術でエラーになっていたため、`picker.lua` に `config_number()` を追加した。
> - Neovim 0.9.5 の `vim.health.start()` は `:checkhealth` 実行コンテキスト外では Vimscript の `s:output` 未定義で E121 になるため、実 API を直接呼ぶテストを 0.10 以降に限定した。`:checkhealth bufctl` 自体は 0.9.5 でも正常に動く。
> - Neovim 0.9.5 / 0.10.4 / 0.11.0 の `nvim_win_get_config()` は `border = 'none'` のウィンドウで `border` フィールドを省略して `nil` を返す場合があり、0.13.0 では `"none"` を返すため、none ボーダー検証を `nil` 許容にした。
> - 修正後のテスト結果は v0.9.5 が 1825 passed / 0 failed、v0.10.4・v0.11.0・stable (v0.13.0) が 1826 passed / 0 failed（0.9.5 では実 `health.check()` の1件をスキップするため件数差がある）。
