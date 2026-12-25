---
topic: help
kind: spec
updated: 2026-12-25
commit: f258507
---

# help

## 現在の仕様

### 表示内容（`Picker:_help_lines()`）

- `config.get().keymaps` を参照して英語で生成する。
- `close` がテーブルなら `table.concat(keymaps.close, ' / ')`、それ以外は `tostring` で1行にまとめる。
- 内容は以下の順:
  - `'Key maps:'`
  - `HELP_INDENT`（半角スペース2つ）付きで `<key> <desc>` を1行ずつ:
    - `select` — `Switch to selected buffer`
    - `split` — `Open in horizontal split`
    - `vsplit` — `Open in vertical split`
    - `tab` — `Open in new tab`
    - `delete` — `Delete buffer`
    - `preview` — `Preview selected buffer`
    - `preview_focus` — `Toggle picker/preview focus`
    - `help` — `Show keymap help`
    - `close`（連結文字列） — `Close picker`
  - 空行
  - `'Buffer styles:'`
  - `HELP_INDENT` 付きで `HELP_BUFFER_STYLES` のラベルを1行ずつ:
    - `Current buffer` → `BufCtlNameNormalCurrent`
    - `Modified buffer` → `BufCtlNameNormalModified`
    - `Terminal buffer` → `BufCtlNameTerm`
    - `No name buffer` → `BufCtlNameNoFile`

### 開閉（`Picker:_on_help()`）

- `self.help_winid` が無効なら `help_winid` / `help_bufnr` を `nil` にしてグローバル保存（掃除）。
- `self.help_winid` が有効なら `_close_help(true)` を呼んで閉じる（トグル）。
- 閉じているときは:
  - 表示行を生成し、最大 `display_width(line)` から幅 `max(1, max_width)`、高さ `#lines` を求める。
  - スクラッチバッファ `nvim_create_buf(false, true)` を作り、行を書き込む。
  - 先に `_apply_highlights()` を呼んでハイライトグループを定義してから extmark を設定する:
    - `'Key maps:'` / `'Buffer styles:'` の行全体に `BufCtlHelpHeader`。
    - 各スタイルラベルの行の `#HELP_INDENT` からラベル長ぶんだけ（インデント2スペースは含めない）に `style.hl`（`BufCtlName*`）。
    - 名前空間は `HELP_NS`。
  - `modifiable = false`、`readonly = true`、`bufhidden = 'wipe'` を設定する。
  - `help_geometry(self.winid, width, height)` の `row` / `col` を使い、`nvim_open_win(bufnr, true, { width, height, col, row, focusable = true, border = cfg.window.border, style = cfg.window.style, relative = 'editor', anchor = 'NW', title = " BufCtl Help ", title_pos = 'left' })` で開く（`enter = true` なのでヘルプへフォーカスが移る）。
  - `self.help_winid` / `self.help_bufnr` を設定し、グローバルへ保存する。
  - ヘルプバッファのノーマルモードキーマップとして、`q`・`<Esc>`（固定）に加えて `cfg.keymaps.close` の各キー、さらに `cfg.keymaps.help` を登録し、いずれも `_close_help(true)` を呼ぶ。

### 配置計算（`help_geometry(picker_winid, width, height)`）

- テスト用に `Picker._help_geometry` として公開している。
- `width` / `height` はヘルプの内容サイズ（ボーダー除く）。`config.get().window.border` の厚みを足して外枠の `outer_width` / `outer_height` を求める。
- 横方向:
  - `fits_right = frame.right_outer >= outer_width`、`fits_left = frame.left_outer >= outer_width`。
  - 基本は残り幅が広い側（同数なら右）。選んだ側に収まらず、逆側に収まる場合は逆側へ切り替える。
  - `outer_left` は右なら `frame.picker_right`、左なら `frame.picker_left - outer_width`。
  - `outer_left = max(0, min(frame.columns - outer_width, outer_left))` で画面内へクランプする（ヘルプ幅が画面幅を超えると左端0で右側がはみ出し得る）。
- 縦方向:
  - 利用可能領域は `avail_top = tabline_height()` 〜 `avail_bottom = vim.o.lines - vim.o.cmdheight - statusline_height()`。
  - ピッカーの anchor が `SW` / `SE` なら `outer_top = frame.picker_bottom - outer_height`、それ以外は `frame.picker_top`。
  - `max_top = avail_bottom - outer_height` とし、`max_top < avail_top` なら `max_top = avail_top`。`outer_top = max(avail_top, min(max_top, outer_top))` でクランプする（ヘルプ高さが利用可能領域を超えると上端が `avail_top` で下側がはみ出し得る）。
- 返り値 `{ row = outer_top, col = outer_left, width = width, height = height }`。

### 閉じる・追従・後始末

- `_close_help(restore_focus)`:
  - 有効なヘルプウィンドウを `nvim_win_close(win, true)` で閉じ（`closed = true`）、有効なヘルプバッファを `nvim_buf_delete(buf, { force = true })` で破棄する。
  - `help_winid` / `help_bufnr` を `nil` にしてグローバルへ保存する。
  - `restore_focus` が真かつ実際に閉じたかつピッカーウィンドウが有効なら `win_gotoid(self.winid)` でピッカーへフォーカスを戻す。
- `_refresh_help()`:
  - `help_winid` / `help_bufnr` がどちらも無ければ何もしない。
  - どちらかが無効、またはピッカーウィンドウが無効なら `_close_help(false)` で掃除する。
  - ヘルプウィンドウの現在の `width` / `height` が数値でなければ何もしない。
  - `help_geometry(self.winid, width, height)` を計算し、内容サイズはそのままで `pcall(nvim_win_set_config, ...)` により `{ relative = 'editor', anchor = 'NW', row = geo.row, col = geo.col, width = geo.width, height = geo.height, border = cfg.window.border, title = " BufCtl Help ", title_pos = 'left' }` で再配置する。
  - 呼び出し箇所: ピッカー再利用時の `_ensure_window()`、削除後の `_refresh_after_delete()`。
- `Picker:close()` とピッカー外部クローズ（`_on_picker_win_closed()`）は `_close_help(false)` を呼んでヘルプを破棄する（`spec/bufctl/picker-window.md`）。
- ヘルプにフォーカスがある状態で新しい Picker が作られた場合、`Picker.new()` が `_close_help(true)` を呼んでヘルプを閉じ、ピッカーへフォーカスを戻す。
- ヘルプウィンドウが外部操作で閉じられた場合は `bufhidden=wipe` でバッファも破棄される。専用 autocmd はなく、次回 `_on_help()` / `_refresh_help()` で無効状態が掃除され、再度 `g?` で開き直せる。

## 注釈（現在の仕様ではない情報）

なし
