# context-notes INDEX

## 進行中の作業（handoff）

なし

## 仕様（spec）

| 機能 | トピック | パス | 一言 |
|---|---|---|---|
| bufctl | overview | `spec/bufctl/overview.md` | モジュール構成、公開 API（setup/open）、`:BufCtl` コマンド、`<leader>b` 登録、最低 Neovim 0.9.5 と任意依存の全体像 |
| bufctl | config | `spec/bufctl/config.md` | 設定デフォルト値（notifications/icons/window/keymaps/highlights）と `setup()` の毎回デフォルト deepcopy マージ・`link` 置換仕様 |
| bufctl | bufinfo | `spec/bufctl/bufinfo.md` | `buflisted` バッファ収集、同名バッファの祖先ディレクトリ区別、アイコン優先順位、表示行とバイト位置の生成 |
| bufctl | picker-window | `spec/bufctl/picker-window.md` | Picker のグローバル状態、配置・ボーダー・サイズ/省略の計算、ウィンドウ作成/再利用/トグル、描画・ハイライト・カーソル・外部クローズ |
| bufctl | picker-actions | `spec/bufctl/picker-actions.md` | ピッカー内キーマップ登録、通知ヘルパー、選択/分割/タブ/削除アクションと削除後のサイズ・カーソル再処理 |
| bufctl | preview | `spec/bufctl/preview.md` | プレビューの開閉トグル、キーマップ、配置計算、全行読み込みと changedtick による再描画省略・ビュー保持、フォーカス切替、後始末 |
| bufctl | help | `spec/bufctl/help.md` | `g?` キーマップヘルプの内容・ハイライト・閉じるキー、ピッカー隣接配置計算、位置追従と破棄処理 |
| bufctl | health | `spec/bufctl/health.md` | `:checkhealth bufctl` のバージョン・任意依存・モジュールロード・設定の検証とメッセージ |
| bufctl | docs | `spec/bufctl/docs.md` | `doc/bufctl.txt` と `README.md` のユーザー向け仕様、`doc/bufctl.txt` の構造テスト要件 |
| bufctl | tests-ci | `spec/bufctl/tests-ci.md` | テストランナー構成・全39スイート・`Makefile` 実行方法・GitHub Actions のバージョンマトリクスと検証ステップ |
| neovim-compat | picker-and-tests | `spec/neovim-compat/picker-and-tests.md` | Neovim 0.9.5〜stable の互換性のための座標正規化・health テスト制限・none ボーダー許容の仕様 |
