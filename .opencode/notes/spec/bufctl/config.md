---
topic: config
kind: spec
updated: 2026-12-25
commit: f258507
---

# config

## 現在の仕様

### モジュール（`lua/bufctl/config.lua`）

- `M.get()` は現在の設定テーブル (`state`) を返す。`picker.lua` / `bufinfo.lua` は設定を毎回 `config.get()` で参照するため、`setup()` の変更が即時反映される。
- モジュールロード時は `local state = vim.deepcopy(defaults)`（全デフォルト）。
- `M.setup(opts)`:
  - `opts` がテーブルでない場合はデフォルトの deepcopy を `state` に設定して終了する。
  - テーブルの場合は毎回 `defaults` の deepcopy から始めて `opts` を `vim.tbl_deep_extend('force', merged, rest)` でマージする（前回の呼び出しの上書きは引き継がない）。
  - `highlights` の各グループに `link` が指定されている場合のみ、そのグループをマージ対象から取り出しておき、深いマージ後にそのグループを指定どおり（`link` を含むテーブルそのまま）に置き換える。デフォルトの色属性と `link` が混ざって `link` が無視されるのを防ぐため。
  - `config.setup({})` で全項目デフォルトに戻る。

### デフォルト値

- `notifications = true`
  - `false` のとき、WARN 未満（TRACE/DEBUG/INFO）の `vim.notify` を抑止する。WARN/ERROR は常に通知する。実際の抑止判定は `Picker:_notify()`（`spec/bufctl/picker-window.md`）。
- `icons`（前後スペースを含めない。余白は表示行の構築側で付与する）
  - `no_name = "󱪟"` — 無名バッファ (`No Name`) 用（表示幅1セル）
  - `term = ""` — 端末バッファ用
  - `file = ""` — devicons が使えない／該当アイコンが無いファイル用フォールバック
- `window`（`nvim_open_win` に渡す設定＋配置指定）
  - `border = 'rounded'`
  - `style = 'minimal'`
  - `relative = 'editor'`
  - `position = 'bottom-left'` — `'top-left'` / `'top-right'` / `'bottom-left'` / `'bottom-right'`。それ以外は `'bottom-left'` として扱う（`picker.lua` の `window_placement()`）。
  - `anchor = false` — `'NW'` / `'NE'` / `'SW'` / `'SE'` の文字列のときだけ上書きに使う。それ以外は `position` から自動決定。
  - `max_width = 80` — 表示セル数。超える行は末尾を `'…'` で省略。
  - `row = false` — 数値のときだけ行を上書き。それ以外は `position` の自動配置。
  - `col = false` — 数値のときだけ列を上書き。それ以外は `position` の自動配置。
- `keymaps`
  - `open = '<leader>b'`
  - `select = '<Enter>'`
  - `split = 's'`
  - `vsplit = 'v'`
  - `tab = 't'`
  - `delete = 'D'`
  - `preview = 'p'`
  - `preview_focus = 'P'`
  - `help = 'g?'`
  - `close = { 'q', '<Esc>' }`（テーブル。複数キー）
- `highlights`（バッファ名の状態表示用。組み合わせ可能）
  - `current = { underline = true }`
  - `modified = { fg = '#f9e2af' }`
  - `term = { fg = '#a6e3a1' }`
  - `nofile = { fg = '#6c7086' }`
  - 各グループは `link` 指定も可能（例: `nofile = { link = 'Comment' }`）。`link` 指定時はデフォルト属性と混ぜずにその指定だけで置換され、描画時に `picker.lua` 側でリンク先の属性を解決・マージする（`spec/bufctl/picker-window.md`）。

## 注釈（現在の仕様ではない情報）

なし
