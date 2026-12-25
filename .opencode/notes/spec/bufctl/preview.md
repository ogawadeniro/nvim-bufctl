---
topic: preview
kind: spec
updated: 2026-12-25
commit: f258507
---

# preview

## 現在の仕様

### 概要

- ピッカーで選択中のバッファの内容を、ピッカーに隣接するフォーカス可能なフロートウィンドウに表示する。
- 対象バッファの全行を読み込み、プレビューにフォーカスがあるときは通常のカーソル移動でスクロールできる。
- ピッカーと一緒に閉じる。プレビューだけを閉じてピッカーを開いたままにできる。
- 状態は `vim.g.bufctl_preview_winid` / `vim.g.bufctl_preview_bufnr` / `vim.g.bufctl_preview_target_bufnr` / `vim.g.bufctl_preview_target_tick` に保存し、再表示時に引き継ぐ（詳細は `spec/bufctl/picker-window.md`）。

### キー操作

- ピッカー内（`_setup_keymaps`）およびプレビュー内（`_setup_preview_keymaps`）で:
  - `keymaps.preview`（既定 `p`）→ `_on_preview()`: プレビューのトグル。開いていれば `_close_preview()` で閉じる（選択行は参照しない）。閉じていれば選択行のバッファで開く。
  - `keymaps.preview_focus`（既定 `P`）→ `_on_preview_focus()`: ピッカーとプレビューの間でフォーカスを切り替える。プレビューが無効なら何もしない。現在がプレビューならピッカーへ、現在がピッカーならプレビューへ `win_gotoid`。
  - `keymaps.close`（既定 `q` / `<Esc>`）→ プレビュー内では `_close_preview()` を呼び、プレビューだけを閉じてピッカーへフォーカスを戻す。
- `_setup_preview_keymaps(force)`:
  - 対象は `self.preview_bufnr` が有効なときのみ。登録順は `[preview, preview_focus, ...close]`。
  - 前回登録した lhs をバッファ変数 `b:bufctl_preview_keymaps` に保存しており、同じリストで `force` が偽なら削除・再登録をスキップする。
  - 再登録時は保存済みの旧 lhs だけを `pcall(nvim_buf_del_keymap)` で削除し、ftplugin など他人のバッファローカルマップは残す。
  - 登録後に新しい lhs リストを `bufctl_preview_keymaps` へ保存する。

### 配置計算（`preview_geometry(picker_winid)`）

- テスト用に `Picker._preview_geometry` として公開している。
- 縦は `top = tabline_height()` 〜 `bottom = vim.o.lines - vim.o.cmdheight - statusline_height()` の利用可能領域いっぱい（`outer_height = bottom - top`）。
- 横は `picker_outer_frame()` の `left_outer` / `right_outer` のうち広い側（同数なら右）。右なら `outer_left = picker_right`、左なら `outer_left = 0`。
- ボーダーは設定の `config.get().window.border` を `border_thickness` で計算する。外枠が `top+bottom+1` セル未満の高さ、または `left+right+1` セル未満の幅なら `nil`（表示不可）を返す。
- 返り値 `{ row = top, col = outer_left, width = outer_width - left - right, height = outer_height - top - bottom }`（`width`/`height` はボーダーを除く内寸）。

### 開閉と描画

- `_on_preview()`:
  - `_cleanup_invalid_preview()` 後に `self.preview_winid` があれば `_close_preview()`（トグル）。
  - `_selected_item()` が無ければ終了。`preview_geometry(self.winid)` が `nil` なら開かない。
  - スクラッチバッファ `nvim_create_buf(false, true)` を作り、`bufhidden = 'wipe'` を設定する。
  - `nvim_open_win(bufnr, false, { width, height, row, col, focusable = true, border = cfg.window.border, style = cfg.window.style, relative = 'editor', anchor = 'NW', title = " BufCtl Preview ", title_pos = 'left' })` で開く（`enter = false` なので開いた直後はピッカーのまま）。
  - `self.preview_winid` / `self.preview_bufnr` を設定し、対象状態（`preview_target_bufnr` / `preview_target_tick`）を `nil` にしてグローバルへ保存する。
  - 最後に `_render_preview(item)`。
- `_render_preview(item)`:
  - `_cleanup_invalid_preview()` を呼び、プレビューのウィンドウかバッファが無ければ終了。
  - `preview_geometry(self.winid)` が `nil` なら `_close_preview()` して終了。
  - `same_target = self.preview_target_bufnr == item.bufnr`。`nvim_buf_get_changedtick(item.bufnr)` を `pcall` で取得し、`content_changed = not same_target or tick == nil or self.preview_target_tick ~= tick`。
  - 内容が変わったときだけ:
    - `same_target` かつプレビューウィンドウが有効なら `nvim_win_call(self.preview_winid, vim.fn.winsaveview)` で現在のビューを保存する。
    - `preview_lines(item.bufnr)` で行を取得し、プレビューバッファを `modifiable=true/readonly=false` → `nvim_buf_set_lines` → `modifiable=false/readonly=true` で更新する。
    - 保存ビューがあれば `lnum` / `topline` を新しい行数にクランプして `winrestview`。対象が変わった場合は `{ lnum = 1, col = 0, topline = 1, topfill = 0, leftcol = 0, skipcol = 0 }` にリセットする。
    - `preview_target_bufnr` / `preview_target_tick` を更新し、グローバルへ保存する。
  - 内容が同じでも毎回、対象バッファの `filetype` を `nvim_get_option_value` で取得してプレビューバッファへ設定する（`pcall`、失敗しても続行）。
  - 毎回 `nvim_win_set_config(self.preview_winid, { relative = 'editor', anchor = 'NW', row, col, width, height, border = config.get().window.border, title = " BufCtl Preview ", title_pos = 'left' })` で位置・サイズ・ボーダーを最新化する（内容が少なくても領域いっぱいの高さを維持）。
  - 最後に `_setup_preview_keymaps(true)` を呼ぶ（filetype 設定で ftplugin が同じキーを上書きするため強制再適用）。
- `preview_lines(bufnr)`:
  - バッファが無効または未ロードなら `{ "(buffer not loaded)" }`。
  - `pcall(nvim_buf_get_lines, bufnr, 0, -1, false)` が失敗／テーブルでない場合も `{ "(buffer not loaded)" }`。
  - 行が0件または `{ "" }` の1行だけなら `{ "(empty buffer)" }`。
  - それ以外は全行を返す。
- `_update_preview()`:
  - `preview_winid` も `preview_bufnr` も無ければ何もしない（プレビュー非表示）。
  - ウィンドウかバッファが無効なら `_cleanup_invalid_preview()` して終了。
  - 選択行（`vim.fn.line('.')`）の item が無い、または対象バッファが無効なら `_close_preview()`。それ以外は `_render_preview(item)`。
- `_cleanup_invalid_preview()`: `preview_winid` / `preview_bufnr` のどちらかが残っていて、ウィンドウとバッファが両方有効でなければ `_close_preview()` で掃除する。
- `_close_preview()`:
  - 閉じる前に現在のウィンドウがプレビューウィンドウかどうか（`was_current`）を記録する。
  - 有効なプレビューウィンドウを `nvim_win_close(win, true)`、有効なプレビューバッファを `nvim_buf_delete(buf, { force = true })` で破棄する。
  - `preview_winid` / `preview_bufnr` / `preview_target_bufnr` / `preview_target_tick` を `nil` にしてグローバルへ保存する。
  - 実際に閉じて `was_current` が真でピッカーが有効なら `win_gotoid(self.winid)` でピッカーへフォーカスを戻す。

### 再表示・外部クローズ・削除後

- ピッカーの再オープン時（`Picker:open()` 末尾）にも `_update_preview()` が呼ばれ、プレビュー表示中の内容・位置が最新化される。対象バッファと `changedtick` が同じ場合は行の再読み込み・ビューリセットを省く。
- プレビューウィンドウが外部操作で閉じられた場合は、`bufhidden=wipe` によりバッファも破棄される。次の `_on_preview` / `_on_preview_focus` / `_update_preview` / `_render_preview` 等で `_cleanup_invalid_preview()` が呼ばれ、状態が掃除される（専用の autocmd はない）。
- ピッカーが外部から閉じられた場合（`WinClosed`）は `_on_picker_win_closed()` が `_close_preview()` を呼び、プレビューとバッファを破棄して状態をクリアする。
- 削除後（`_refresh_after_delete()`）は `_update_preview()` が呼ばれ、削除後の選択行に合わせて更新または対象なしで閉じる。
- プレビューにフォーカスがある状態で `M.open()` が呼ばれた場合（`Picker.new()` 経由）は、保存済みの戻り先または `fallback_pre_winid()` を採用してプレビューを閉じ、ピッカーにフォーカスを当て直す（`spec/bufctl/picker-window.md`）。

## 注釈（現在の仕様ではない情報）

なし
