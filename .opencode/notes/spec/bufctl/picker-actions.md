---
topic: picker-actions
kind: spec
updated: 2026-12-25
commit: f258507
---

# picker-actions

## 現在の仕様

### 通知ヘルパー

- `Picker:_notify(msg, level)`: `level` 省略時は `vim.log.levels.INFO`。`config.get().notifications` が偽で `level < vim.log.levels.WARN` の場合は何もしない（WARN/ERROR は常に通知）。`vim.notify(msg, lvl, { title = "BufCtl" })` で通知する。
- `Picker:_selected_item()`: `self.items[vim.fn.line(".")]` を返す。見つからなければ WARN `"Buffer info not found"` を通知して `nil` を返す。

### キーマップ登録（`Picker:_setup_keymaps()`）

- ピッカーバッファのノーマルモードマップ（`nvim_buf_get_keymap(buf, 'n')`）をすべて削除してから登録し直す（前回の設定が残らないようにする）。
- `config.get().keymaps` の各キーをバッファローカル（ノーマルモード、コールバック）で登録する:
  - `select` → `self:_on_enter()`
  - `split` → `self:_on_split()`
  - `vsplit` → `self:_on_vsplit()`
  - `tab` → `self:_on_tab()`
  - `delete` → `self:_on_delete()`
  - `preview` → `self:_on_preview()`
  - `preview_focus` → `self:_on_preview_focus()`
  - `help` → `self:_on_help()`
  - `close`（テーブル）の各 lhs → `self:close()`
- 最後に `self:_setup_preview_keymaps()` を呼び、開いているプレビューのキーも最新設定へ追従させる（`spec/bufctl/preview.md`）。

### 選択・移動系アクション

- `_on_enter()`（`<Enter>`）:
  - `_selected_item()` を取得（無ければ終了）。
  - `self:close()` の後、`vim.fn.win_gotoid(self.pre_winid)` で元のウィンドウへ戻り、`vim.cmd("b " .. item.bufnr)` で対象バッファへ切り替える。
  - INFO 通知 `"Switched to " .. item.name`。
- `_open_selected(open_cmd, notify_prefix)`（分割・タブの共通処理）:
  - `_selected_item()` を取得（無ければ終了）。
  - `self:close()` → `vim.fn.win_gotoid(self.pre_winid)` → `vim.cmd(open_cmd)` → `vim.api.nvim_win_set_buf(0, item.bufnr)`（ウィンドウを増やしてから対象を割り当てる）。
  - INFO 通知 `notify_prefix .. ": " .. item.name`。
- `_on_split()`: `_open_selected("split", "Opened in split")`。
- `_on_vsplit()`: `_open_selected("vsplit", "Opened in vsplit")`。
- `_on_tab()`: `_open_selected("tab split", "Opened in tab")`。

### 削除（`D`）と削除後処理

- `_on_delete()`:
  - `_selected_item()` を取得（無ければ終了）。
  - `item.is_current` なら ERROR `"Cannot delete the current buffer"` を通知して終了。
  - `item.is_term` なら ERROR `"Cannot delete a terminal buffer"` を通知して終了。
  - `item.is_modified` なら `vim.fn.input("[BufCtl] " .. item.name .. " has unsaved changes. Press y to delete > ")` の結果が `'y'` のときだけ続行し、それ以外は INFO `"Deletion cancelled"` を通知して終了。
  - `vim.cmd("bd! " .. item.bufnr)` で強制削除する。
  - `self.items, self.longest = bufinfo.collect(self.pre_winid)` で再収集する。
  - 残りが0件なら `self:close()` して終了。それ以外は `self:_refresh_after_delete()`。
- `_refresh_after_delete()`:
  - `rows = self:_layout()` → `_render(rows)`。
  - `nvim_win_set_config(self.winid, { height = #self.items, width = self:_window_width(rows), title = " BufCtl ", title_pos = 'left' })` でサイズとタイトルを更新する（位置は変更しない）。
  - カーソル行を `math.min(現在行, #self.items)` にクランプして列0へ設定する。
  - `_refresh_help()` でヘルプを新しいピッカー位置・サイズへ追従させる。
  - `_update_preview()` でプレビューを削除後の選択行へ追従させる。

### プレビュー・フォーカス・ヘルプのキー

- `preview` は `_on_preview()`、`preview_focus` は `_on_preview_focus()`、`help` は `_on_help()` にそれぞれ委譲する。実装の詳細は `spec/bufctl/preview.md` / `spec/bufctl/help.md` を参照。
- `close` の各キーは `self:close()` を呼ぶ（ピッカー・ヘルプ・プレビューを閉じ、`guicursor` を復元する。`spec/bufctl/picker-window.md`）。

### 通知メッセージ一覧

| レベル | メッセージ |
|---|---|
| WARN | `Buffer info not found` |
| WARN | `No buffers to show` |
| ERROR | `Cannot delete the current buffer` |
| ERROR | `Cannot delete a terminal buffer` |
| INFO | `Switched to <name>` |
| INFO | `Opened in split: <name>` |
| INFO | `Opened in vsplit: <name>` |
| INFO | `Opened in tab: <name>` |
| INFO | `Deletion cancelled` |

（削除確認の入力プロンプトは `[BufCtl] <name> has unsaved changes. Press y to delete > `。）

## 注釈（現在の仕様ではない情報）

なし
