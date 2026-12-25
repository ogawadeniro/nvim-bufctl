---
topic: bufinfo
kind: spec
updated: 2026-12-25
commit: f258507
---

# bufinfo

## 現在の仕様

### 収集対象（`lua/bufctl/bufinfo.lua` の `M.collect(pre_winid)`）

- `vim.fn.getbufinfo({ buflisted = 1 })` で `buflisted` なバッファだけを取得する。エントリの並びは `getbufinfo` の返却順で、独自ソートはしない。
- 通常バッファ・代替バッファ・変更ありバッファ・端末バッファ（名前が `^term://`）・未ロードバッファ・空バッファ・無名バッファ（`name == ""`）を、`buflisted` であれば種類を問わず収集する。
- 取得結果は `items`（配列）と `longest`（`#text` の最大値、バイト長）を返す。`longest` はピッカー側では幅計算に使われていない（`picker.lua` は `display_width` で測り直す）。

### 表示名の決定

- 既定の表示名は `vim.fs.basename(info.name)`。空文字なら `"No Name"`。
- 同名 basename が複数ある場合（`name_counts[base] > 1`、`base` が空でも `"No Name"` でもないもの）のみ、祖先ディレクトリ名を添えて区別する。
  - 同じ basename のグループ内で、祖先ディレクトリ名を近い順に `ancestor_names()` で列挙する（`vim.fs.dirname` をたどり、`""` / `"."` / `"/"` に達したら終了。`".."` などは手前で打ち切る）。
  - 深さ 1 から順に「全員が一意になる最小の深さ」を探し、最後まで一意にならなければ最大深さを使う。
  - 表示名は選んだ深さまでの祖先セグメントを上位から `"/"` で連結し、`"/" .. base` を付けたもの（例: `a/init.lua`）。深さ 0 なら basename のみ。
  - 一意な basename のバッファは basename のまま。

### 状態判定

- `is_term`: `info.name` が `^term://` にマッチするか。
- `is_modified`: `info.changed == 1`。
- `is_current`: `info.windows ~= nil and vim.tbl_contains(info.windows, pre_winid)`。同じバッファが複数ウィンドウに表示されていても判定できるよう、`pre_winid`（ピッカーを開く直前のウィンドウID）が含まれるかで判定する。
- `is_nofile`: 表示名の元の basename が `"No Name"`（`raw_name == "No Name"`）。
- 状態はアイコンや先頭スロットでは表さず、ピッカー側で名前のスタイル（ハイライト）として表す。

### アイコン決定

- 優先順位は「端末 > 無名 > devicons > フォールバック」。
  1. `is_term` なら `config.get().icons.term`
  2. `raw_name == "No Name"` なら `icons.no_name`
  3. それ以外は `nvim-web-devicons` が利用できれば `dev.get_icon(raw_name, vim.fn.fnamemodify(raw_name, ':e'))` を呼び、返ったアイコン・ハイライトを使用。アイコンが返らなければ `icons.file`
- `nvim-web-devicons` はモジュールローカルの `devicons` にキャッシュする。未取得の間は `collect()` ごとに `pcall(require, 'nvim-web-devicons')` を再試行し、取得後はそのモジュールを再利用する。無くてもエラーにしない。
- `icon_hl` は devicons が返したときのみ設定される（端末・無名バッファでは `nil`）。

### 表示行とバイト位置

- `text = " " .. icon .. " " .. display_name .. " "`（左右に半角スペース1つのパディング、左パディング直後にアイコン、区切りスペース、名前）。
- バイト位置（0始まり、ピッカーの extmark でそのまま使う）:
  - `icon_start = 1`
  - `icon_end = icon_start + #icon`
  - `name_start = icon_end + 1`
  - `name_end = name_start + #display_name`
  - 末尾パディングのスペースはどの範囲にも含めない。
- `M.collect` が返す各 item のフィールド: `bufnr`, `name`, `text`, `is_current`, `is_modified`, `is_term`, `is_nofile`, `icon`, `icon_hl`, `icon_start`, `icon_end`, `name_start`, `name_end`。

## 注釈（現在の仕様ではない情報）

なし
