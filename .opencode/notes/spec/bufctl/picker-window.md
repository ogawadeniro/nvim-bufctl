---
topic: picker-window
kind: spec
updated: 2026-12-25
commit: 76d4db8
---

# picker-window

## 現在の仕様

### モジュール定数・名前空間

- `ICON_NS = nvim_create_namespace("bufctl_icons")` — ピッカーの行装飾（devicon・名前）用 extmark。
- `HELP_NS = nvim_create_namespace("bufctl_help")` — ヘルプウィンドウの装飾用 extmark。
- augroup `'bufctl'` — ピッカーの `WinClosed` と、ピッカーバッファの `CursorMoved` autocmd に使う。
- `ELLIPSIS = "…"`。表示幅は `display_width()`（`vim.fn.strdisplaywidth`）で都度計測する。
- タイトルは `" BufCtl "`（ピッカー）/ `" BufCtl Help "` / `" BufCtl Preview "`。両端にスペースを含み、`title_pos = 'left'` で表示する。
- `HELP_INDENT = '  '`（半角スペース2つ）。

### 状態とグローバル変数

- `Picker.new()` は `setmetatable({}, Picker)` で新しいインスタンスを作り、以下のグローバルから状態を引き継ぐ。
  - ピッカー: `vim.g.bufctl_bufnr` / `vim.g.bufctl_winid`（ウィンドウ作成時に保存。再表示時に再利用）。
  - ヘルプ: `vim.g.bufctl_help_winid` / `vim.g.bufctl_help_bufnr`。無効な winid の場合は両方 `nil` にしてグローバルも更新。
  - プレビュー: `vim.g.bufctl_preview_winid` / `vim.g.bufctl_preview_bufnr` / `vim.g.bufctl_preview_target_bufnr` / `vim.g.bufctl_preview_target_tick`。詳細は `spec/bufctl/preview.md`。
  - 戻り先: `vim.g.bufctl_pre_winid`（ピッカーを開く直前の通常ウィンドウ。Enter 等で戻る先）。無効またはピッカーが無効ならクリア。
  - `vim.g.bufctl_orig_guicursor`（ピッカー表示前の `guicursor`。保存・復元は `spec/bufctl/picker-window.md` 内「カーソル・guicursor」）。
- インスタンスフィールド: `bufnr`, `winid`, `items`, `longest`, `help_winid`, `help_bufnr`, `preview_winid`, `preview_bufnr`, `preview_target_bufnr`, `preview_target_tick`, `pre_winid`（戻り先ウィンドウID）、`orig_winhighlight`（保存のみ）。
- `_store_help_state()` / `_store_preview_state()` はインスタンスの値を対応するグローバルへ保存する（`nil` はクリア）。
- `Picker.new()` の掃除・引き継ぎ:
  - 現在のウィンドウが有効なプレビューウィンドウのときは `from_preview = true` と判定する（掃除より前に判定）。
  - ピッカー・プレビューウィンドウ・プレビューバッファの3つが全て有効な場合のみプレビュー状態をグローバルへ保存し、そうでなければ `_close_preview()` で孤立プレビュー等を破棄する。
  - ヘルプにフォーカスがある状態で新しい Picker が作られたら `_close_help(true)` でヘルプを閉じ、フォーカスをピッカーへ戻す（`pre_winid` にヘルプを採用しない）。
  - `from_preview` のときは保存済みの元の通常ウィンドウ（`vim.g.bufctl_pre_winid`）または `fallback_pre_winid()` を戻り先に確保してから `_close_preview()` を呼び、`self.pre_winid = preview_pre_winid or fallback_pre_winid() or vim.fn.win_getid()`、`self._from_preview_focus = true` にする。
  - それ以外では `self.pre_winid = vim.fn.win_getid()`。
- `fallback_pre_winid()` は直前のウィンドウ（`winnr('#')`）が通常ウィンドウ（`relative == ''` の有効ウィンドウ）ならそれを返し、なければ有効な通常ウィンドウを `nvim_list_wins()` から探して返す。無ければ `nil`。

### レイアウト補助関数

- `display_width(text)`: `vim.fn.strdisplaywidth(text)`（タブ・全角・ambiwidth を考慮）。
- `truncate_to_width(text, max_width)`: `max_width <= display_width(ELLIPSIS)` なら `"", true`。`display_width(text) <= max_width` ならそのまま `text, false`。それ以外は `max_width - display_width(ELLIPSIS)` に収まるまで `strcharpart` で1文字ずつ連結し、末尾に `…` を付けて `true` を返す。
- `tabline_height()`: `showtabline == 2` なら 1、`showtabline == 1` かつ `tabpagenr('$') > 1` なら 1、それ以外 0。
- `statusline_height()`: `laststatus == 0` なら 0、`laststatus == 1` なら現在のタブページ内の非フロートウィンドウ（`nvim_win_get_config(winid).relative == ''`）が2つ以上あるときのみ 1、`laststatus` が 2/3 なら 1。
- `border_side_visible(side)`: `side` がテーブルなら `side[1]` を見て、文字列かつ空でなければ true。
- `border_thickness(border)`: `nil` / `false` / `""` / `'none'` は上下左右 0。文字列 `'shadow'` は `{ top=0, right=1, bottom=1, left=0 }`。その他の文字列は全辺 1。テーブルは 8/4/2/1 要素を `((index-1) % #border) + 1` で繰り返し参照し、上=2番目・右=4番目・下=6番目・左=8番目の要素が可視なら 1、見えなければ 0。空テーブル等は 0。
- `config_number(value)`: `nvim_win_get_config()` の座標値がテーブル（Neovim 0.9 系は `{ [false] = 数値, [true] = 数値 }`）なら `value[false]` を取り出し、数値でなければ 0 を返す。詳細は `spec/neovim-compat/picker-and-tests.md`。
- `window_placement(cfg)`:
  - 上マージン `tabline_height()`、下マージン `statusline_height()`。
  - `position = 'top-left'`: anchor `NW`, row `top_margin`, col `0`。
  - `'top-right'`: anchor `NE`, row `top_margin`, col `vim.o.columns`。
  - `'bottom-right'`: anchor `SE`, row `vim.o.lines - vim.o.cmdheight - bottom_margin`, col `vim.o.columns`。
  - それ以外（`'bottom-left'` と不正値）: anchor `SW`, row `vim.o.lines - vim.o.cmdheight - bottom_margin`, col `0`。
  - `cfg.window.anchor` が `'NW'`/`'NE'`/`'SW'`/`'SE'` のときだけ `anchor` を上書き（それ以外は position 由来のまま）。
  - `cfg.window.row` / `cfg.window.col` が数値のときだけそれぞれ `row` / `col` を上書き。
- `picker_outer_frame(picker_winid)`:
  - `columns = vim.o.columns`、`pcfg = nvim_win_get_config(picker_winid)`、`anchor = pcfg.anchor or 'NW'`。
  - ボーダー込みの外枠サイズ: 幅 `pcfg.width + left + right`、高さ `pcfg.height + top + bottom`。
  - `pcfg.relative == 'editor'` のときは `config_number(pcfg.col)` を左端、`config_number(pcfg.row)` を上端の基準にして、`NE`/`SE` は幅を引く、`SW`/`SE` は高さを引く。さらに上端を `avail_top = tabline_height()` 〜 `avail_bottom = vim.o.lines - vim.o.cmdheight - statusline_height()` の利用可能領域へクランプする（`max_top = max(avail_top, avail_bottom - picker_height)`）。
  - それ以外の `relative` では `nvim_win_get_position()` の絶対座標（`ppos[2]` が左端、`ppos[1]` が上端）を使う。
  - 左端は `0` 〜 `columns - picker_width` へクランプする。
  - 返り値: `{ columns, picker_left, picker_right, left_outer, right_outer, picker_top, picker_bottom, anchor }`。`left_outer = max(0, picker_left)`、`right_outer = max(0, columns - picker_right)`。
- `preview_geometry(picker_winid)` / `help_geometry(picker_winid, width, height)` は `spec/bufctl/preview.md` / `spec/bufctl/help.md` を参照。
- テスト用に `Picker._config_number` / `Picker._preview_geometry` / `Picker._help_geometry` として上記関数を公開している。

### 開閉とウィンドウ生成・再利用（`Picker:open()` / `close()` / `_ensure_window()`）

- `Picker:open()`:
  - `self._from_preview_focus` を読み取ってクリアする。
  - プレビュー由来でなく、かつ `_is_active()`（ピッカーウィンドウが有効で現在のウィンドウ）なら `self:close()` して終了する（トグル）。一覧収集より先に行う。
  - `self.items, self.longest = bufinfo.collect(self.pre_winid)` で一覧を再収集する。
  - `#self.items < 1` なら WARN 通知 `"No buffers to show"` を出して終了する。
  - `rows = self:_layout()` を求め、`_ensure_window(rows, from_preview)` が false なら終了。
  - `_render(rows)`、`_apply_highlights()`、`_setup_keymaps()`、`_setup_cursor()`、`_update_preview()` の順に実行する。
- `_is_valid()` は `bufnr` と `winid` が両方有効なとき true。`_is_active()` は `winid` が有効かつ現在のウィンドウのとき true。
- `_ensure_window(rows, skip_toggle)`:
  - `skip_toggle` が偽で `_is_active()` なら `self:close()` して false を返す（`open()` 側のトグル判定と二重の防御）。
  - 表示中（`_is_valid()`）の場合は既存ウィンドウを再利用し、`nvim_win_set_config` で `relative` / `anchor` / `row` / `col` / `title = " BufCtl "` / `title_pos = 'left'` を最新設定に更新し、`_refresh_help()` でヘルプも追従させ、`vim.fn.win_gotoid(self.winid)` でフォーカスし、`vim.g.bufctl_pre_winid = self.pre_winid` を保存して true を返す。幅・高さは変更しない。
  - 未表示の場合は新規作成:
    - 幅 `self:_window_width(rows)`、高さ `#self.items`。
    - バッファは `self.bufnr` が有効なら再利用し、無効なら `nvim_create_buf(false, true)`（scratch）で作成。
    - `window_placement(cfg)` の `anchor`/`row`/`col` を使い、`nvim_open_win(bufnr, true, { width, height, col, row, focusable = true, border = cfg.window.border, style = cfg.window.style, relative = cfg.window.relative, anchor, title = " BufCtl ", title_pos = 'left' })` で開く（`enter = true`）。
    - `self.bufnr`/`self.winid` を保持し、`vim.g.bufctl_bufnr` / `vim.g.bufctl_winid` / `vim.g.bufctl_pre_winid` を保存する。
    - augroup `bufctl` で同一 winid の既存 `WinClosed` autocmd を消してから、`once = true` の `WinClosed` autocmd を登録する。コールバックは `self:_on_picker_win_closed(winid)`。
- `Picker:close()`:
  - `vim.g.bufctl_orig_guicursor ~= nil` なら `vim.opt.guicursor = vim.g.bufctl_orig_guicursor` で復元し、グローバルを `nil` にクリアする。
  - `_close_help(false)` → `_close_preview()` の順に閉じる。
  - ピッカーウィンドウが有効なら `nvim_win_close(self.winid, true)`。
  - `self.bufnr = nil`、`self.winid = nil`、`vim.g.bufctl_pre_winid = nil`。
- `_on_picker_win_closed(closed_winid)`（外部クローズ時）:
  - `self.winid ~= closed_winid` なら何もしない。
  - `_close_preview()` と `_close_help(false)` を呼び、`self.bufnr = nil`、`self.winid = nil`、`vim.g.bufctl_pre_winid = nil` にする。
  - この経路では `guicursor` の復元は行わない（復元は `close()` 経由のみ）。また `vim.g.bufctl_bufnr` / `vim.g.bufctl_winid` は残るが、次回の `Picker.new()` で有効性を判定して再利用または破棄する。

### 行レイアウト・描画・ハイライト

- `Picker:_layout()`:
  - `max_width = config.get().window.max_width or 80` を基準に、各 item の `text` を `truncate_to_width` で省略する。
  - 省略時は `limit = #line - #ELLIPSIS`（0未満は0）とし、`icon_start` / `name_start` / `name_end` / `icon_end` を `limit` 以下にクランプする。`name_end < name_start` なら `name_end = name_start`、`icon_end < icon_start` なら `icon_end = icon_start`。省略記号自体はハイライト範囲に含めない。
  - 各行 `{ text, icon_start, icon_end, name_start, name_end }` の配列を返す。
- `Picker:_window_width(rows)`: `rows` 省略時は `_layout()`。各行の `display_width(row.text)` の最大値を求め、`math.max(1, math.min(max_display, max_width))` を返す（余白なし、最低1セル）。
- `Picker:_render(rows)`:
  - `rows` 省略時は `_layout()`。行テキストを配列にしてピッカーバッファへ書き込む。書き込み前後に `modifiable=true/readonly=false` → 書き込み → `modifiable=false/readonly=true` を設定する。
  - `nvim_buf_clear_namespace(self.bufnr, ICON_NS, 0, -1)` で前回の装飾を消す。
  - 各行に extmark を設定する:
    - 名前: `name_hl_group(item)` のグループを `name_start`〜`name_end` に `priority = 100`。
    - アイコン: `item.icon_hl` があれば `icon_start`〜`icon_end` に `priority = 200`。
- `name_hl_group(item)` はベース（`is_term` → `Term`、`is_nofile` → `NoFile`、それ以外 `Normal`）と、`is_current` なら `Current`、`is_modified` なら `Modified` を連結した `BufCtlName<Base><Suffix>` を返す（両方なら `CurrentModified`）。
- `resolve_hl_spec(part)`: `part.link` が文字列なら `nvim_get_hl(0, { name = link, link = false })` でリンク先の属性を取得し、`default` / `link` を除いた属性に `part` の `link` 以外の指定を上書きして返す。リンク先が取得できない／空なら `part` をそのまま返す（`link` を維持）。
- `merge_hl_specs(...)`: テーブル引数のみを対象に `vim.tbl_extend('force', ...)` で順にマージする（各パーツを `resolve_hl_spec` してから）。
- `Picker:_apply_highlights()`:
  - `vim.fn.clearmatches(self.winid)` で旧来の match を掃除する。
  - ベース `Normal`（空）/ `Term`（`hl.term`）/ `NoFile`（`hl.nofile`）と、サフィックスなし/`Current`（`hl.current`）/`Modified`（`hl.modified`）/`CurrentModified`（`merge_hl_specs(hl.current, hl.modified)`）の組み合わせで、`BufCtlName<Base><Suffix>` の12グループを `nvim_set_hl(0, name, spec)` で毎回定義する（デフォルトフラグなし）。
  - `BufCtlHelpHeader` を `{ link = 'Title' }` で定義する。
- `_setup_cursor()`:
  - `vim.g.bufctl_orig_guicursor == nil` のときだけ現在の `vim.o.guicursor` を保存する（開き直し時に現在値を元の値として上書きしないため）。
  - `self.orig_winhighlight = vim.wo[self.winid].winhighlight`（インスタンスに保持。復元処理はしない）。
  - `vim.opt.guicursor = "a:ver1"`、`vim.wo[self.winid].winhighlight = "Cursor:NormalFloat"`、`vim.wo[self.winid].cursorline = true`、`signcolumn = 'no'`（ウィンドウ単位）を設定する。
  - augroup `bufctl` でピッカーバッファの既存 `CursorMoved` autocmd を消してから登録する。処理は `vim.cmd("noautocmd normal! 0")` でカーソルを行頭に固定し、`self:_update_preview()` を呼んでプレビューを選択行へ追従させる。

## 注釈（現在の仕様ではない情報）

> [!NOTE] 経緯: `config_number()` は Neovim 0.9 系の `nvim_win_get_config()` が `row`/`col` をテーブルで返すことへの互換処理。詳細と経緯は `spec/neovim-compat/picker-and-tests.md`。
