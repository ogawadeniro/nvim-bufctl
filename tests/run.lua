-- BufCtl テストランナー
-- 使い方: nvim --headless --clean -l tests/run.lua
-- 終了コード: 0=成功, 1=失敗

-- スクリプトの位置からリポジトリルートを求める（どのディレクトリから実行しても動くように）
local source = debug.getinfo(1, "S").source
-- debug.getinfo の source は "@パス" 形式なので、@ が付いている場合のみ削る
local script_path = source:sub(1, 1) == "@" and source:sub(2) or source
local repo_root = vim.fn.fnamemodify(script_path, ":p:h:h")
-- --clean では runtimepath にリポジトリが入らないため明示的に追加する
vim.opt.runtimepath:prepend(repo_root)
-- 自リポジトリの plugin/bufctl.lua のみをロードする（他プラグインには影響させない）
-- 読み込み失敗をテスト結果として報告するため pcall で捕捉する
local plugin_ok, plugin_err = pcall(dofile, repo_root .. "/plugin/bufctl.lua")

local failed = 0
local passed = 0

local function assert_eq(got, expected, msg)
  if got ~= expected then
    failed = failed + 1
    io.stderr:write(string.format("  ✗ %s\n    expected: %s, got: %s\n", msg, vim.inspect(expected), vim.inspect(got)))
  else
    passed = passed + 1
    io.write(string.format("  ✓ %s\n", msg))
  end
end

local function assert_true(got, msg)
  if not got then
    failed = failed + 1
    io.stderr:write(string.format("  ✗ %s\n    expected truthy, got %s\n", msg, vim.inspect(got)))
  else
    passed = passed + 1
    io.write(string.format("  ✓ %s\n", msg))
  end
end

local function assert_table_contains(t, key, msg)
  if t == nil or t[key] == nil then
    failed = failed + 1
    io.stderr:write(string.format("  ✗ %s\n    key '%s' not found\n", msg, key))
  else
    passed = passed + 1
    io.write(string.format("  ✓ %s\n", msg))
  end
end

local function suite(name, fn)
  io.write(string.format("\n--- %s ---\n", name))
  local ok, err = pcall(fn)
  if not ok then
    failed = failed + 1
    io.stderr:write(string.format("  ✗ SUITE ERROR: %s\n", err))
  end
end

-- nvim_win_get_config が返す座標値を数値へ正規化する
-- Neovim 0.9 系の row/col は { [false] = 数値, [true] = 数値 } のテーブルで返るため
local function config_number(value)
  if type(value) == "table" then
    value = value[false]
  end
  if type(value) ~= "number" then
    return 0
  end
  return value
end

-- nvim_win_get_config を呼び、row/col を数値化した設定を返すヘルパー
local function win_config(winid)
  local cfg = vim.api.nvim_win_get_config(winid)
  -- 座標を数値へ揃えてテスト側でそのまま比較・演算できるようにする
  cfg.row = config_number(cfg.row)
  cfg.col = config_number(cfg.col)
  return cfg
end

----------------------------------------------------------------------
-- プラグインスクリプトのロード
----------------------------------------------------------------------
suite("plugin/bufctl.lua", function()
  assert_true(plugin_ok, "plugin/bufctl.lua をエラーなくロードできる" .. (plugin_ok and "" or (": " .. vim.inspect(plugin_err))))
end)

----------------------------------------------------------------------
-- モジュール読み込み
----------------------------------------------------------------------
suite("require('bufctl')", function()
  local ok, bufctl = pcall(require, "bufctl")
  assert_true(ok, "require がエラーなく完了する")
  assert_eq(type(bufctl.setup), "function", "bufctl.setup が存在する")
  assert_eq(type(bufctl.open), "function", "bufctl.open が存在する")
end)

----------------------------------------------------------------------
-- 設定 (config.lua)
----------------------------------------------------------------------
suite("config.lua", function()
  local config = require("bufctl.config")

  local cfg = config.get()
  assert_eq(cfg.notifications, true, "デフォルト notifications は true")
  assert_eq(type(cfg.icons), "table", "icons テーブルが存在する")
  assert_eq(type(cfg.icons.no_name), "string", "icons.no_name が文字列")
  assert_eq(cfg.icons.no_name, "󱪟", "デフォルト icons.no_name は無名バッファ用アイコン")
  assert_eq(vim.fn.strdisplaywidth(cfg.icons.no_name), 1,
    "デフォルト icons.no_name の表示幅は1セル")
  assert_eq(cfg.icons.dir, nil, "デフォルト設定に旧 icons.dir は含まれない")
  assert_eq(cfg.icons.current, nil, "デフォルト設定に旧 icons.current は含まれない")
  assert_eq(cfg.icons.modified, nil, "デフォルト設定に旧 icons.modified は含まれない")
  assert_eq(cfg.icons.term, "", "デフォルト icons.term は端末アイコン")
  assert_eq(type(cfg.icons.file), "string", "icons.file が文字列")
  assert_eq(type(cfg.highlights), "table", "highlights テーブルが存在する")
  assert_eq(type(cfg.highlights.current), "table", "highlights.current がテーブル")
  assert_eq(type(cfg.highlights.modified), "table", "highlights.modified がテーブル")
  assert_eq(cfg.highlights.modified.fg, "#f9e2af", "デフォルト highlights.modified.fg は黄色")
  assert_eq(cfg.highlights.modified.bold, nil, "デフォルト highlights.modified に bold は含まれない")
  assert_eq(type(cfg.highlights.term), "table", "highlights.term がテーブル")
  assert_eq(type(cfg.highlights.nofile), "table", "highlights.nofile がテーブル")
  assert_eq(cfg.highlights.indicator, nil, "デフォルト設定に旧 highlights.indicator は含まれない")
  assert_eq(type(cfg.window), "table", "window テーブルが存在する")
  assert_eq(cfg.window.border, "rounded", "デフォルト border は rounded")
  assert_eq(cfg.window.max_width, 80, "デフォルト window.max_width は 80")
  assert_eq(cfg.window.position, "bottom-left", "デフォルト window.position は bottom-left")
  assert_eq(cfg.window.anchor, false, "デフォルト window.anchor は false (position から自動決定)")
  assert_eq(cfg.window.row, false, "デフォルト window.row は false (自動配置)")
  assert_eq(cfg.window.col, false, "デフォルト window.col は false (自動配置)")
  assert_eq(type(cfg.keymaps), "table", "keymaps テーブルが存在する")
  assert_eq(cfg.keymaps.open, "<leader>b", "デフォルト keymaps.open は <leader>b")
  assert_eq(cfg.keymaps.split, "s", "デフォルト keymaps.split は s")
  assert_eq(cfg.keymaps.vsplit, "v", "デフォルト keymaps.vsplit は v")
  assert_eq(cfg.keymaps.tab, "t", "デフォルト keymaps.tab は t")
  assert_eq(cfg.keymaps.preview, "p", "デフォルト keymaps.preview は p")
  assert_eq(cfg.keymaps.preview_focus, "P", "デフォルト keymaps.preview_focus は P")
  assert_eq(cfg.keymaps.help, "g?", "デフォルト keymaps.help は g?")

  -- setup() によるマージ (no_name の通常指定)
  config.setup({ icons = { no_name = "N" }, window = { border = "single" } })
  local merged = config.get()
  assert_eq(merged.icons.no_name, "N", "setup() で icons.no_name を上書きできる")
  assert_eq(merged.icons.dir, nil, "no_name 指定時も旧 icons.dir は含まれない")
  assert_eq(merged.icons.file, "", "上書きしていない項目はデフォルトのまま")
  assert_eq(merged.window.border, "single", "setup() で window.border を上書きできる")
  assert_eq(merged.window.anchor, false, "上書きしていない window 項目はデフォルトのまま")

  -- setup() の再呼び出しでは前回の上書きを引き継がない
  config.setup({ window = { anchor = "NW" } })
  local re_setup = config.get()
  assert_eq(re_setup.icons.no_name, "󱪟", "再呼び出しで前回の icons.no_name 上書きが消える")
  assert_eq(re_setup.icons.dir, nil, "再呼び出しでも旧 icons.dir は現れない")
  assert_eq(re_setup.window.border, "rounded", "再呼び出しで前回の window.border 上書きが消える")
  assert_eq(re_setup.window.anchor, "NW", "再呼び出しの今回指定は反映される")

  -- notifications の切り替えとデフォルト復帰
  config.setup({ notifications = false })
  assert_eq(config.get().notifications, false, "setup() で notifications を false にできる")

  -- setup({}) で全デフォルトに戻る
  config.setup({})
  local reset = config.get()
  assert_eq(reset.window.anchor, false, "setup({}) で window.anchor がデフォルトに戻る")
  assert_eq(reset.window.position, "bottom-left", "setup({}) で window.position がデフォルトに戻る")
  assert_eq(reset.icons.no_name, "󱪟", "setup({}) で icons.no_name がデフォルトに戻る")
  assert_eq(reset.icons.dir, nil, "setup({}) でも旧 icons.dir は現れない")
  assert_eq(reset.icons.current, nil, "setup({}) でも旧 icons.current は現れない")
  assert_eq(reset.icons.modified, nil, "setup({}) でも旧 icons.modified は現れない")
  assert_eq(reset.highlights.indicator, nil, "setup({}) でも旧 highlights.indicator は現れない")
  assert_eq(reset.notifications, true, "setup({}) で notifications が true に戻る")
end)

----------------------------------------------------------------------
-- 通知の有効/無効 (picker.lua)
----------------------------------------------------------------------
suite("通知設定", function()
  local config = require("bufctl.config")
  local Picker = require("bufctl.picker")

  local orig_notify = vim.notify
  local calls = {}
  vim.notify = function(msg, level, opts)
    table.insert(calls, { msg = msg, level = level, opts = opts })
  end

  -- モック呼び出しの記録をリセットする
  local function reset_calls()
    calls = {}
  end

  -- 直近の通知が従来どおりのメッセージ・レベル・タイトルか検証する
  local function assert_call(index, msg, level, label)
    if calls[index] then
      assert_eq(calls[index].msg, msg, label .. ": 通知メッセージが従来どおり")
      assert_eq(calls[index].level, level, label .. ": 通知レベルが従来どおり")
      if type(calls[index].opts) == "table" then
        assert_eq(calls[index].opts.title, "BufCtl", label .. ": 通知タイトルが BufCtl")
      else
        assert_true(false, label .. ": 通知オプションがテーブルで渡される")
      end
    else
      assert_true(false, label .. ": vim.notify が呼ばれる")
    end
  end

  local ok, err = pcall(function()
    local picker = setmetatable({}, { __index = Picker })

    -- デフォルト (未指定) でも全レベルの通知が出る
    config.setup({})
    picker:_notify("デフォルト通知", vim.log.levels.INFO)
    assert_eq(#calls, 1, "デフォルトでは vim.notify が呼ばれる")
    assert_call(1, "デフォルト通知", vim.log.levels.INFO, "デフォルト")

    -- notifications=true なら INFO / WARN / ERROR がすべて通知される
    reset_calls()
    config.setup({ notifications = true })
    picker:_notify("INFO 通知", vim.log.levels.INFO)
    picker:_notify("WARN 通知", vim.log.levels.WARN)
    picker:_notify("ERROR 通知", vim.log.levels.ERROR)
    assert_eq(#calls, 3, "notifications=true では INFO/WARN/ERROR が通知される")
    assert_call(1, "INFO 通知", vim.log.levels.INFO, "notifications=true の INFO")
    assert_call(2, "WARN 通知", vim.log.levels.WARN, "notifications=true の WARN")
    assert_call(3, "ERROR 通知", vim.log.levels.ERROR, "notifications=true の ERROR")

    -- notifications=true のとき level が nil でも INFO 扱いで通知される
    reset_calls()
    picker:_notify("レベル省略通知")
    assert_eq(#calls, 1, "notifications=true では level 省略時も通知される")
    assert_call(1, "レベル省略通知", vim.log.levels.INFO, "level 省略時")

    -- notifications=false では INFO 以下のみ抑止される
    reset_calls()
    config.setup({ notifications = false })
    picker:_notify("INFO 抑止", vim.log.levels.INFO)
    picker:_notify("DEBUG 抑止", vim.log.levels.DEBUG)
    picker:_notify("TRACE 抑止", vim.log.levels.TRACE)
    picker:_notify("level 省略抑止")
    assert_eq(#calls, 0, "notifications=false では INFO 以下 (level 省略含む) が通知されない")

    -- notifications=false でも WARN / ERROR は通知される
    picker:_notify("WARN 通知", vim.log.levels.WARN)
    assert_eq(#calls, 1, "notifications=false でも WARN は通知される")
    assert_call(1, "WARN 通知", vim.log.levels.WARN, "notifications=false の WARN")
    reset_calls()
    picker:_notify("ERROR 通知", vim.log.levels.ERROR)
    assert_eq(#calls, 1, "notifications=false でも ERROR は通知される")
    assert_call(1, "ERROR 通知", vim.log.levels.ERROR, "notifications=false の ERROR")

    -- 実処理経由: Buffer info not found (WARN) は notifications=false でも通知される
    reset_calls()
    local empty_picker = setmetatable({ items = {} }, { __index = Picker })
    empty_picker:_selected_item()
    assert_eq(#calls, 1, "notifications=false でも実処理の WARN が通知される")
    assert_call(1, "Buffer info not found", vim.log.levels.WARN, "実処理 WARN")

    -- 実処理経由: 現在バッファ削除不可 (ERROR) は notifications=false でも通知される
    reset_calls()
    local line = vim.fn.line(".")
    local current_picker = setmetatable({
      items = { [line] = { is_current = true } },
    }, { __index = Picker })
    current_picker:_on_delete()
    assert_eq(#calls, 1, "notifications=false でも実処理の ERROR が通知される")
    assert_call(1, "Cannot delete the current buffer", vim.log.levels.ERROR, "実処理 ERROR")

    -- notifications=true に戻すと INFO も再び通知される
    reset_calls()
    config.setup({ notifications = true })
    picker:_notify("復帰後 INFO", vim.log.levels.INFO)
    assert_eq(#calls, 1, "notifications=true に戻すと INFO も通知される")
    assert_call(1, "復帰後 INFO", vim.log.levels.INFO, "復帰後 INFO")
  end)

  -- 後始末: モックと設定を元に戻す
  vim.notify = orig_notify
  config.setup({})
  assert_eq(config.get().notifications, true, "後始末で notifications がデフォルトに戻る")
  assert_true(ok, "通知設定の検証がエラーなく完了する" .. (ok and "" or (": " .. vim.inspect(err))))
end)

----------------------------------------------------------------------
-- バッファ情報収集 (bufinfo.lua)
----------------------------------------------------------------------
suite("bufinfo.lua", function()
  local bufinfo = require("bufctl.bufinfo")

  -- 空のコレクション
  local items, longest = bufinfo.collect(vim.fn.win_getid())
  assert_eq(type(items), "table", "collect() がテーブルを返す")
  assert_eq(type(longest), "number", "longest が数値")

  -- テスト用バッファを作成
  local test_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(test_buf, "test_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = test_buf })

  local nofile_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_option_value("buflisted", true, { buf = nofile_buf })
  -- 名前なしバッファは空文字のまま

  items, longest = bufinfo.collect(vim.fn.win_getid())
  assert_true(#items >= 2, "作成したバッファが収集される")

  local found_test = false
  local found_nofile = false
  for _, item in ipairs(items) do
    assert_eq(type(item.bufnr), "number", "各 item に bufnr (数値) が含まれる")
    assert_eq(type(item.name), "string", "各 item に name が含まれる")
    assert_eq(type(item.text), "string", "各 item に text (表示行) が含まれる")
    assert_eq(type(item.is_current), "boolean", "各 item に is_current が含まれる")
    assert_eq(type(item.is_modified), "boolean", "各 item に is_modified が含まれる")
    assert_eq(type(item.is_term), "boolean", "各 item に is_term が含まれる")
    assert_eq(type(item.icon), "string", "各 item に icon が含まれる")
    assert_eq(type(item.icon_start), "number", "各 item に icon_start が含まれる")
    assert_eq(type(item.icon_end), "number", "各 item に icon_end が含まれる")
    assert_eq(item.icon_end, item.icon_start + #item.icon, "icon_end が icon_start + アイコンのバイト長と一致する")
    assert_eq(type(item.name_start), "number", "各 item に name_start が含まれる")
    assert_eq(type(item.name_end), "number", "各 item に name_end が含まれる")
    -- 位置情報が表示行のバイト位置として正しいか
    assert_eq(item.text:sub(item.icon_start + 1, item.icon_end), item.icon,
      "icon_start〜icon_end から icon の文字列が一致する")
    assert_eq(item.text:sub(item.name_start + 1, item.name_end), item.name,
      "name_start〜name_end が name と一致する")

    if item.bufnr == test_buf then
      found_test = true
      assert_eq(item.name, "test_file.lua", "名前付きバッファの name は basename")
    end
    if item.bufnr == nofile_buf then
      found_nofile = true
      assert_eq(item.name, "No Name", "名前なしバッファの name は 'No Name'")
    end
  end

  assert_true(found_test, "test_file.lua が結果に含まれる")
  assert_true(found_nofile, "名前なしバッファが結果に含まれる")

  -- 同じバッファを2ウィンドウで表示し、windows[1] でないウィンドウがカレントでも判定できるか確認
  local orig_win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_get_current_buf()
  local multi_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(multi_buf, "multi_window.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = multi_buf })
  vim.api.nvim_win_set_buf(orig_win, multi_buf)
  vim.cmd("split")
  local second_win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(second_win, multi_buf)

  -- getbufinfo の windows[1] ではない方のウィンドウを pre_winid にして検証する
  local winfo = vim.fn.getbufinfo(multi_buf)[1]
  local pre_winid = winfo.windows[1] == second_win and orig_win or second_win
  local multi_item
  for _, item in ipairs(bufinfo.collect(pre_winid)) do
    if item.bufnr == multi_buf then
      multi_item = item
      break
    end
  end
  assert_true(multi_item ~= nil, "複数ウィンドウで開いたバッファの item が収集される")
  if multi_item then
    assert_true(multi_item.is_current, "windows[1] でないウィンドウがカレントでも is_current が true")
  end
  -- 画面に表示していないバッファは is_current が false になること
  local hidden_item
  for _, item in ipairs(bufinfo.collect(pre_winid)) do
    if item.bufnr == test_buf then
      hidden_item = item
      break
    end
  end
  assert_true(hidden_item ~= nil, "非表示バッファの item が収集される")
  if hidden_item then
    assert_eq(hidden_item.is_current, false, "非表示バッファは is_current が false")
  end

  -- 後始末: 追加したウィンドウを閉じて元のバッファへ戻す
  if vim.api.nvim_win_is_valid(second_win) then
    vim.api.nvim_win_close(second_win, true)
  end
  vim.api.nvim_win_set_buf(orig_win, orig_buf)
  vim.api.nvim_buf_delete(multi_buf, { force = true })

  -- クリーンアップ
  vim.api.nvim_buf_delete(test_buf, { force = true })
  vim.api.nvim_buf_delete(nofile_buf, { force = true })
end)

----------------------------------------------------------------------
-- 同名バッファのディレクトリ表示 (bufinfo.lua)
----------------------------------------------------------------------
suite("同名バッファのディレクトリ表示", function()
  local bufinfo = require("bufctl.bufinfo")
  local win = vim.api.nvim_get_current_win()

  local function find_item(items, bufnr)
    for _, item in ipairs(items) do
      if item.bufnr == bufnr then
        return item
      end
    end
    return nil
  end

  -- 同名 basename のバッファを別ディレクトリに2つ、重複しない名前を1つ作る
  local buf_a = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_a, "dir_a/same_name.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_a })
  local buf_b = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_b, "dir_b/same_name.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_b })
  local unique_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(unique_buf, "unique_name.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = unique_buf })
  -- 重複が存在する状況でも無名バッファは No Name のまま
  local nofile_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_option_value("buflisted", true, { buf = nofile_buf })

  local items = bufinfo.collect(win)
  local item_a = find_item(items, buf_a)
  local item_b = find_item(items, buf_b)
  local unique_item = find_item(items, unique_buf)
  local nofile_item = find_item(items, nofile_buf)
  assert_true(item_a ~= nil and item_b ~= nil, "同名バッファの item が収集される")
  assert_true(unique_item ~= nil, "重複しないバッファの item が収集される")
  assert_true(nofile_item ~= nil, "無名バッファの item が収集される")
  if item_a and item_b then
    assert_eq(item_a.name, "dir_a/same_name.lua", "同名バッファ A に親ディレクトリが付与される")
    assert_eq(item_b.name, "dir_b/same_name.lua", "同名バッファ B に親ディレクトリが付与される")
    assert_eq(item_a.text:sub(item_a.name_start + 1, item_a.name_end), item_a.name,
      "同名バッファ A の name_start〜name_end が表示名と一致する")
    assert_eq(item_b.text:sub(item_b.name_start + 1, item_b.name_end), item_b.name,
      "同名バッファ B の name_start〜name_end が表示名と一致する")
  end
  if unique_item then
    assert_eq(unique_item.name, "unique_name.lua", "重複しないバッファは basename のみのまま")
    assert_eq(unique_item.text:sub(unique_item.name_start + 1, unique_item.name_end), unique_item.name,
      "重複しないバッファの name_start〜name_end が表示名と一致する")
  end
  if nofile_item then
    assert_eq(nofile_item.name, "No Name", "重複が存在しても無名バッファは No Name のまま")
  end

  -- 相対名 (dirname が ".") やルート直下は親ディレクトリを付けない
  local root_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(root_buf, "/root_dup_name.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = root_buf })
  local sub_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(sub_buf, "/sub_root/root_dup_name.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = sub_buf })
  items = bufinfo.collect(win)
  local root_item = find_item(items, root_buf)
  local sub_item = find_item(items, sub_buf)
  if root_item then
    assert_eq(root_item.name, "root_dup_name.lua", "ルート直下のバッファには親ディレクトリを付けない")
  end
  if sub_item then
    assert_eq(sub_item.name, "sub_root/root_dup_name.lua", "ルート直下と同名のバッファは親ディレクトリで区別される")
  end

  -- 同じ親ディレクトリ名でも衝突する場合は祖先を遡って区別する
  local deep_a = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(deep_a, "/bufctl_test_a/x/collision_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = deep_a })
  local deep_b = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(deep_b, "/bufctl_test_b/x/collision_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = deep_b })
  items = bufinfo.collect(win)
  local deep_item_a = find_item(items, deep_a)
  local deep_item_b = find_item(items, deep_b)
  if deep_item_a and deep_item_b then
    assert_eq(deep_item_a.name, "bufctl_test_a/x/collision_file.lua", "祖先ディレクトリまで遡って A を区別する")
    assert_eq(deep_item_b.name, "bufctl_test_b/x/collision_file.lua", "祖先ディレクトリまで遡って B を区別する")
  end

  -- マルチバイトの親ディレクトリ名でもバイト位置の不変条件を維持する
  local mb_a = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(mb_a, "日本語ディレクトリ/重複ファイル.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = mb_a })
  local mb_b = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(mb_b, "別ディレクトリ/重複ファイル.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = mb_b })
  items = bufinfo.collect(win)
  local mb_item_a = find_item(items, mb_a)
  local mb_item_b = find_item(items, mb_b)
  if mb_item_a and mb_item_b then
    assert_eq(mb_item_a.name, "日本語ディレクトリ/重複ファイル.lua", "マルチバイト親ディレクトリ A が付与される")
    assert_eq(mb_item_b.name, "別ディレクトリ/重複ファイル.lua", "マルチバイト親ディレクトリ B が付与される")
    assert_eq(mb_item_a.text:sub(mb_item_a.name_start + 1, mb_item_a.name_end), mb_item_a.name,
      "マルチバイト表示名 A の name_start〜name_end が一致する")
    assert_eq(mb_item_b.text:sub(mb_item_b.name_start + 1, mb_item_b.name_end), mb_item_b.name,
      "マルチバイト表示名 B の name_start〜name_end が一致する")
  end

  -- 後始末
  vim.api.nvim_buf_delete(mb_b, { force = true })
  vim.api.nvim_buf_delete(mb_a, { force = true })
  vim.api.nvim_buf_delete(deep_b, { force = true })
  vim.api.nvim_buf_delete(deep_a, { force = true })
  vim.api.nvim_buf_delete(sub_buf, { force = true })
  vim.api.nvim_buf_delete(root_buf, { force = true })
  vim.api.nvim_buf_delete(nofile_buf, { force = true })
  vim.api.nvim_buf_delete(unique_buf, { force = true })
  vim.api.nvim_buf_delete(buf_b, { force = true })
  vim.api.nvim_buf_delete(buf_a, { force = true })
end)

----------------------------------------------------------------------
-- devicons の遅延ロードと位置情報
----------------------------------------------------------------------
suite("devicons と位置情報", function()
  local orig_devicons = package.loaded["nvim-web-devicons"]
  -- devicons 未ロード状態から始める (bufinfo のキャッシュもリセット)
  package.loaded["nvim-web-devicons"] = nil
  package.loaded["bufctl.bufinfo"] = nil
  local bufinfo = require("bufctl.bufinfo")
  local Picker = require("bufctl.picker")

  local mock_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(mock_buf, "mock_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = mock_buf })

  local function find_item(items)
    for _, item in ipairs(items) do
      if item.bufnr == mock_buf then
        return item
      end
    end
    return nil
  end

  -- devicons 不在時はフォールバックアイコンになる
  local item_before = find_item(bufinfo.collect(vim.fn.win_getid()))
  assert_true(item_before ~= nil, "モックバッファの item が収集される")
  if item_before then
    assert_eq(item_before.icon_hl, nil, "devicons 不在時は icon_hl が nil")
    assert_eq(item_before.icon, "", "devicons 不在時は file アイコンを前後スペースなしで使う")
    assert_eq(item_before.icon_start, 1, "アイコンは左パディング1スペースの次から始まる")
    assert_eq(item_before.text:sub(1, item_before.icon_start), " ",
      "左パディングとして半角スペースが1つ入る")
    assert_eq(item_before.text:sub(item_before.icon_start + 1, item_before.icon_end), item_before.icon,
      "左パディングの直後にアイコンが続く")
    assert_eq(item_before.text, "  mock_file.lua ",
      "フォールバック行は左パディング + アイコン + 空白 + 名前 + 右パディングになる")
    assert_eq(item_before.name_start, #item_before.icon + 2,
      "name_start が左パディング + アイコン + 空白の次を指す")
    assert_eq(item_before.text:sub(item_before.name_end + 1), " ",
      "name_end の直後は右パディングのスペースのみ")
    assert_eq(vim.fn.strdisplaywidth(item_before.text:sub(1, item_before.icon_start)), 1,
      "フォールバック行のアイコン開始列が1セル")
  end

  -- 後から devicons がロードされた状況を模擬する
  package.loaded["nvim-web-devicons"] = {
    get_icon = function(name, ext)
      return "X", "DevIconMock"
    end,
  }
  local mock_item = find_item(bufinfo.collect(vim.fn.win_getid()))
  assert_true(mock_item ~= nil, "devicons ロード後の collect で item が取得できる")
  if mock_item then
    assert_eq(mock_item.icon, "X", "後からロードした devicons のアイコンが採用される")
    assert_eq(mock_item.icon_hl, "DevIconMock", "devicons のハイライトが設定される")
    assert_eq(mock_item.text, " X mock_file.lua ",
      "未カレント行は左パディング + アイコン + 空白 + 名前 + 右パディングになる")
    assert_eq(mock_item.icon_start, 1, "未カレント行の icon_start が 1 を指す")
    assert_eq(mock_item.icon_end, 2, "icon_end がファイルタイプアイコンの末尾を指す")
    assert_eq(mock_item.name_start, 3, "name_start が左パディング + icon + 空白の次を指す")
    assert_eq(mock_item.name_end, 3 + #"mock_file.lua", "name_end が名前の末尾を指す")
    assert_eq(mock_item.text:sub(mock_item.name_end + 1), " ",
      "name_end の直後は右パディングのスペースのみ")
    assert_eq(vim.fn.strdisplaywidth(mock_item.text:sub(1, mock_item.icon_start)), 1,
      "未カレント行のアイコン開始列が1セル")

    -- Picker:_render が位置情報どおりの extmark を設定するか確認
    local picker = Picker.new()
    picker.bufnr = vim.api.nvim_create_buf(false, true)
    picker.items = { mock_item }
    picker:_render()

    local ns = vim.api.nvim_get_namespaces()["bufctl_icons"]
    local marks = vim.api.nvim_buf_get_extmarks(picker.bufnr, ns, 0, -1, { details = true })
    local name_mark, icon_mark
    for _, mark in ipairs(marks) do
      local details = mark[4]
      if details.hl_group == "BufCtlNameNormal" then
        name_mark = { mark[3], details.end_col }
      elseif details.hl_group == "DevIconMock" then
        icon_mark = { mark[3], details.end_col }
      end
    end
    assert_true(name_mark ~= nil, "ファイル名の extmark が設定される")
    assert_true(icon_mark ~= nil, "アイコンの extmark が設定される")
    if name_mark then
      assert_eq(name_mark[1], mock_item.name_start, "ファイル名 extmark の開始位置が name_start と一致する")
      assert_eq(name_mark[2], mock_item.name_end, "ファイル名 extmark の終了位置が name_end と一致する")
      assert_true(name_mark[1] > 0, "名前 extmark に左パディングが含まれない")
    end
    if icon_mark then
      assert_eq(icon_mark[1], mock_item.icon_start, "アイコン extmark の開始位置が icon_start と一致する")
      assert_eq(icon_mark[2], mock_item.icon_end, "アイコン extmark の終了位置が icon_end と一致する")
      assert_eq(icon_mark[2], mock_item.icon_start + #mock_item.icon, "アイコン extmark がアイコンのみを覆う")
      assert_true(icon_mark[1] > 0, "アイコン extmark に左パディングが含まれない")
      assert_eq(#mock_item.text, mock_item.name_end + 1,
        "右パディングのスペースは extmark 範囲の外にある")
    end
    vim.api.nvim_buf_delete(picker.bufnr, { force = true })
  end

  -- 変更ありバッファの行: modified アイコンを出さず未編集行と同じレイアウトになるか確認
  local modified_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(modified_buf, "modified_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = modified_buf })
  vim.api.nvim_set_option_value("modified", true, { buf = modified_buf })

  local modified_item
  for _, item in ipairs(bufinfo.collect(vim.fn.win_getid())) do
    if item.bufnr == modified_buf then
      modified_item = item
      break
    end
  end
  assert_true(modified_item ~= nil, "変更ありバッファの item が収集される")
  if modified_item then
    assert_true(modified_item.is_modified, "変更ありバッファは is_modified が true")
    assert_eq(modified_item.text, " X modified_file.lua ",
      "変更ありバッファの text は未編集行と同じ形式になる (modified アイコンなし)")
    assert_eq(modified_item.text:sub(1, modified_item.icon_start), " ",
      "アイコンの前に左パディングのスペースが1つ入る")
    assert_eq(modified_item.icon_start, 1, "icon_start が左パディングの次 (1) を指す")
    assert_eq(modified_item.icon_end, modified_item.icon_start + #"X",
      "icon_end がファイル種別アイコンの末尾を指す")
    assert_eq(modified_item.text:sub(modified_item.icon_end + 1, modified_item.name_start), " ",
      "アイコンとバッファ名の間は区切りスペースだけになる")
    assert_eq(modified_item.name_start, modified_item.icon_end + 1,
      "name_start がアイコン + 空白の次を指す")
    assert_eq(modified_item.text:sub(modified_item.name_start + 1, modified_item.name_end), "modified_file.lua",
      "name_start〜name_end がバッファ名と一致する")
    assert_eq(modified_item.text:sub(modified_item.name_end + 1), " ",
      "name_end の直後は右パディングのスペースのみ")
    assert_eq(#modified_item.text, modified_item.name_end + 1,
      "右パディングのスペース1つ分だけ名前の後ろがある")
    assert_eq(vim.fn.strdisplaywidth(modified_item.text:sub(1, modified_item.icon_start)), 1,
      "変更ありバッファ行のアイコン開始列が1セル")
    if mock_item then
      local mock_col = vim.fn.strdisplaywidth(mock_item.text:sub(1, mock_item.name_start))
      assert_eq(mock_col, 3,
        "未カレント行の名前の直前までが左パディング + アイコン + 空白分の3セル")
    end
    local modified_col = vim.fn.strdisplaywidth(modified_item.text:sub(1, modified_item.name_start))
    assert_eq(modified_col, 3,
      "変更ありバッファ行の名前の直前までが左パディング + アイコン + 空白分の3セル")

    -- devicon の extmark がファイル種別アイコンのみを覆い先頭スペースやバッファ名を含まないことを確認
    local mod_picker = Picker.new()
    mod_picker.bufnr = vim.api.nvim_create_buf(false, true)
    mod_picker.items = { modified_item }
    mod_picker:_render()
    local ns = vim.api.nvim_get_namespaces()["bufctl_icons"]
    local mod_icon_mark
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(mod_picker.bufnr, ns, 0, -1, { details = true })) do
      local details = mark[4]
      if details.hl_group == "DevIconMock" then
        mod_icon_mark = { mark[3], details.end_col }
      end
    end
    assert_true(mod_icon_mark ~= nil, "変更ありバッファ行にもアイコンの extmark が設定される")
    if mod_icon_mark then
      assert_eq(mod_icon_mark[1], modified_item.icon_start, "アイコン extmark の開始位置が icon_start と一致する")
      assert_eq(mod_icon_mark[2], modified_item.icon_end, "アイコン extmark の終了位置が icon_end と一致する")
      assert_eq(mod_icon_mark[2], modified_item.icon_start + #modified_item.icon,
        "アイコン extmark がファイル種別アイコンのみを覆う")
      assert_eq(modified_item.text:sub(mod_icon_mark[1] + 1, mod_icon_mark[2]), "X",
        "アイコン extmark の範囲がファイル種別アイコンと一致する")
      assert_eq(mod_icon_mark[2], modified_item.name_start - 1,
        "アイコン extmark の終了位置がアイコンとバッファ名の間のスペース手前まで")
      assert_eq(modified_item.text:sub(mod_icon_mark[2] + 1, modified_item.name_end), " modified_file.lua",
        "アイコン extmark が区切りスペースやバッファ名を含まない")
      assert_true(mod_icon_mark[1] > 0, "アイコン extmark に左パディングが含まれない")
      assert_eq(mod_icon_mark[2], modified_item.icon_end,
        "末尾パディングはアイコン extmark の範囲外")
    end
    vim.api.nvim_buf_delete(mod_picker.bufnr, { force = true })
  end

  -- 端末バッファの行が devicons のファイル行と同じ位置に名前を表示するか確認
  local term_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(term_buf, "term://bufctl-test//99999:/bin/zsh")
  vim.api.nvim_set_option_value("buflisted", true, { buf = term_buf })

  local term_item
  for _, item in ipairs(bufinfo.collect(vim.fn.win_getid())) do
    if item.bufnr == term_buf then
      term_item = item
      break
    end
  end
  assert_true(term_item ~= nil, "端末バッファの item が収集される")
  if term_item then
    assert_eq(term_item.text, "  zsh ",
      "端末行の text が 左パディング + アイコン + 空白 + 名前 + 右パディングになる")
    assert_eq(term_item.icon_start, 1, "端末行の icon_start が 1 を指す")
    assert_eq(term_item.name_start, #term_item.icon + 2,
      "端末行の name_start が左パディング + アイコン + 空白の次を指す")
    assert_eq(term_item.text:sub(term_item.name_end + 1), " ",
      "端末行の name_end の直後は右パディングのスペースのみ")
    -- 名前の直前まで (区切りスペースを含む) の表示幅で比較し、他行と揃っているか確認する
    local term_col = vim.fn.strdisplaywidth(term_item.text:sub(1, term_item.name_start))
    assert_eq(term_col, 3, "端末行の名前の直前までが 3 セル")
    assert_eq(vim.fn.strdisplaywidth(term_item.text:sub(1, term_item.icon_start)), 1,
      "端末行のアイコン開始列が1セル")
    if mock_item then
      local file_col = vim.fn.strdisplaywidth(mock_item.text:sub(1, mock_item.name_start))
      assert_eq(term_col, file_col, "端末行と devicons 行の名前開始位置が揃う")
    end
    if item_before then
      local fallback_col = vim.fn.strdisplaywidth(item_before.text:sub(1, item_before.name_start))
      assert_eq(term_col, fallback_col, "端末行とフォールバック行の名前開始位置が揃う")
    end
  end
  vim.api.nvim_buf_delete(term_buf, { force = true })

  -- No Name 行も同じ位置に名前が始まるか確認
  local noname_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_option_value("buflisted", true, { buf = noname_buf })
  local noname_item
  for _, item in ipairs(bufinfo.collect(vim.fn.win_getid())) do
    if item.bufnr == noname_buf then
      noname_item = item
      break
    end
  end
  assert_true(noname_item ~= nil, "No Name バッファの item が収集される")
  if noname_item then
    assert_eq(noname_item.icon, "󱪟", "No Name 行は no_name アイコンを前後スペースなしで使う")
    assert_eq(vim.fn.strdisplaywidth(noname_item.icon), 1, "No Name 行のアイコン表示幅は1セル")
    assert_eq(noname_item.text, " 󱪟 No Name ",
      "No Name 行の text が 左パディング + アイコン + 空白 + 名前 + 右パディングになる")
    assert_true(noname_item.is_nofile, "No Name 行は is_nofile が true")
    assert_eq(noname_item.icon_start, 1, "No Name 行の icon_start が 1 を指す")
    assert_eq(noname_item.name_start, #noname_item.icon + 2,
      "No Name 行の name_start が左パディング + アイコン + 空白の次を指す")
    assert_eq(noname_item.text:sub(noname_item.name_end + 1), " ",
      "No Name 行の name_end の直後は右パディングのスペースのみ")
    local noname_col = vim.fn.strdisplaywidth(noname_item.text:sub(1, noname_item.name_start))
    assert_eq(noname_col, 3, "No Name 行の名前の直前までが 3 セル")
    assert_eq(vim.fn.strdisplaywidth(noname_item.text:sub(1, noname_item.icon_start)), 1,
      "No Name 行のアイコン開始列が1セル")
    if mock_item then
      local file_col = vim.fn.strdisplaywidth(mock_item.text:sub(1, mock_item.name_start))
      assert_eq(noname_col, file_col, "No Name 行と devicons 行の名前開始位置が揃う")
    end
    if item_before then
      local fallback_col = vim.fn.strdisplaywidth(item_before.text:sub(1, item_before.name_start))
      assert_eq(noname_col, fallback_col, "No Name 行とフォールバック行の名前開始位置が揃う")
    end
    if modified_item then
      local modified_col = vim.fn.strdisplaywidth(modified_item.text:sub(1, modified_item.name_start))
      assert_eq(modified_col, noname_col,
        "変更ありバッファ行も未編集行と同じ名前開始位置になる")
    end
  end
  vim.api.nvim_buf_delete(noname_buf, { force = true })

  -- 後始末: モックとキャッシュを元に戻す
  vim.api.nvim_buf_delete(modified_buf, { force = true })
  vim.api.nvim_buf_delete(mock_buf, { force = true })
  package.loaded["nvim-web-devicons"] = orig_devicons
  -- bufinfo 内部の devicons キャッシュをリセットするため再ロード
  package.loaded["bufctl.bufinfo"] = nil
  require("bufctl.bufinfo")
end)

----------------------------------------------------------------------
-- 行レイアウト (アイコン先頭揃え / カスタムアイコン)
----------------------------------------------------------------------
suite("行レイアウトとカスタムアイコン", function()
  local config = require("bufctl.config")
  local orig_devicons = package.loaded["nvim-web-devicons"]
  package.loaded["nvim-web-devicons"] = {
    get_icon = function()
      return "X", "DevIconMock"
    end,
  }
  package.loaded["bufctl.bufinfo"] = nil
  local bufinfo = require("bufctl.bufinfo")

  local win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_get_current_buf()

  local function collect_item(bufnr)
    for _, item in ipairs(bufinfo.collect(win)) do
      if item.bufnr == bufnr then
        return item
      end
    end
    return nil
  end

  -- カレント行と非カレント行を用意する
  local current_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(current_buf, "current_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = current_buf })
  vim.api.nvim_win_set_buf(win, current_buf)

  local other_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(other_buf, "other_file.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = other_buf })

  -- 全組み合わせのアイコン開始列を検証するため、4状態の item を集める
  local current_item = collect_item(current_buf)
  local other_item = collect_item(other_buf)
  assert_true(current_item ~= nil, "カレントバッファの item が収集される")
  assert_true(other_item ~= nil, "非カレントバッファの item が収集される")
  if current_item then
    assert_true(current_item.is_current, "カレントバッファは is_current が true")
    assert_eq(current_item.text, " X current_file.lua ",
      "カレント未編集行の text が 左パディング + アイコン + 空白 + 名前 + 右パディングになる")
    assert_eq(current_item.icon_start, 1, "カレント行の icon_start が 1 を指す")
    assert_eq(current_item.icon_end, current_item.icon_start + #"X", "icon_end がアイコンの末尾を指す")
    assert_eq(current_item.name_start, 3,
      "カレント行の name_start が左パディング 1 + アイコン 1 + 空白 1 の次を指す")
    assert_eq(current_item.text:sub(current_item.name_end + 1), " ",
      "カレント行の name_end の直後は右パディングのスペースのみ")
    local current_col = vim.fn.strdisplaywidth(current_item.text:sub(1, current_item.name_start))
    assert_eq(current_col, 3, "カレント行の名前の直前までが 3 セル")
    assert_eq(vim.fn.strdisplaywidth(current_item.text:sub(1, current_item.icon_start)), 1,
      "カレント行のアイコン開始列が1セル")
    if other_item then
      assert_eq(other_item.text, " X other_file.lua ",
        "未カレント未編集行は 左パディング + アイコン + 空白 + 名前 + 右パディングになる")
      assert_eq(other_item.text, current_item.text:gsub("current_file", "other_file"),
        "カレント/未カレントで表示レイアウトが同一になる")
      assert_eq(other_item.icon_start, 1, "非カレント行の icon_start が 1 を指す")
      assert_eq(other_item.icon_end, other_item.icon_start + #"X", "icon_end がアイコンの末尾を指す")
      assert_eq(other_item.name_start, 3,
        "非カレント行の name_start が左パディング 1 + アイコン 1 + 空白 1 の次を指す")
      assert_eq(other_item.text:sub(other_item.name_end + 1), " ",
        "非カレント行の name_end の直後は右パディングのスペースのみ")
      local other_col = vim.fn.strdisplaywidth(other_item.text:sub(1, other_item.name_start))
      assert_eq(other_col, 3, "非カレント行の名前の直前までが 3 セル")
      assert_eq(current_col, other_col, "カレント行と非カレント行の名前開始位置が揃う")
      assert_eq(vim.fn.strdisplaywidth(other_item.text:sub(1, other_item.icon_start)), 1,
        "非カレント行のアイコン開始列が1セル")
      assert_eq(other_item.text:sub(1, other_item.icon_start), " ",
        "非カレント未編集行のアイコン前に左パディングのスペースが1つ入る")
    end
  end

  -- 未カレントかつ変更あり: 表示テキストは未編集行と同じで位置も変わらない
  vim.api.nvim_set_option_value("modified", true, { buf = other_buf })
  local other_modified = collect_item(other_buf)
  assert_true(other_modified ~= nil, "未カレントかつ変更ありバッファの item が収集される")
  if other_modified then
    assert_true(other_modified.is_modified, "未カレントかつ変更ありの状態が反映される")
    assert_eq(other_modified.text, " X other_file.lua ",
      "未カレント編集済み行は modified アイコンを出さず未カレント未編集行と同じ text になる")
    assert_eq(other_modified.text:sub(1, other_modified.icon_start), " ",
      "未カレント編集済み行のアイコン前に左パディングのスペースが1つ入る")
    assert_eq(other_modified.icon_start, 1,
      "未カレント編集済み行の icon_start が 1 を指す")
    assert_eq(other_modified.icon_end, other_modified.icon_start + #"X",
      "icon_end がファイル種別アイコンの末尾を指す")
    assert_eq(other_modified.text:sub(other_modified.icon_end + 1, other_modified.name_start), " ",
      "アイコンとバッファ名の間は区切りスペースだけになる")
    assert_eq(other_modified.name_start, other_modified.icon_end + 1,
      "name_start がアイコン + 空白の次を指す")
    assert_eq(other_modified.text:sub(other_modified.name_start + 1, other_modified.name_end),
      "other_file.lua", "name_start〜name_end がバッファ名と一致する")
    assert_eq(other_modified.text:sub(other_modified.name_end + 1), " ",
      "未カレント編集済み行の name_end の直後は右パディングのスペースのみ")
    local other_modified_col = vim.fn.strdisplaywidth(
      other_modified.text:sub(1, other_modified.name_start))
    assert_eq(other_modified_col, 3, "未カレント編集済み行の名前の直前までが 3 セル")
    assert_eq(vim.fn.strdisplaywidth(other_modified.text:sub(1, other_modified.icon_start)), 1,
      "未カレント編集済み行のアイコン開始列が1セル")
  end

  -- カレントかつ変更あり: 表示テキストはカレント未編集行と同じで位置も変わらない
  vim.api.nvim_set_option_value("modified", true, { buf = current_buf })
  local current_modified = collect_item(current_buf)
  assert_true(current_modified ~= nil, "カレントかつ変更ありバッファの item が収集される")
  if current_modified then
    assert_true(current_modified.is_current and current_modified.is_modified, "カレントかつ変更ありの状態が反映される")
    assert_eq(current_modified.text, " X current_file.lua ",
      "カレント編集済み行は modified アイコンを出さずカレント未編集行と同じ text になる")
    assert_eq(current_modified.text:sub(2, 2), "X",
      "カレント編集済み行の左パディング直後はファイル種別アイコンになる")
    assert_eq(current_modified.text:sub(3, 3), " ",
      "カレント編集済み行のアイコン直後は区切りスペースになる")
    assert_eq(current_modified.icon_start, 1,
      "カレント編集済み行の icon_start が 1 を指す")
    assert_eq(current_modified.icon_end, current_modified.icon_start + #"X",
      "icon_end がファイル種別アイコンの末尾を指す")
    assert_eq(current_modified.text:sub(current_modified.icon_end + 1, current_modified.name_start), " ",
      "アイコンとバッファ名の間は区切りスペースだけになる")
    assert_eq(current_modified.name_start, current_modified.icon_end + 1,
      "name_start がアイコン + 空白の次を指す")
    assert_eq(current_modified.text:sub(current_modified.name_start + 1, current_modified.name_end),
      "current_file.lua", "name_start〜name_end がバッファ名と一致する")
    assert_eq(current_modified.text:sub(current_modified.name_end + 1), " ",
      "カレント編集済み行の name_end の直後は右パディングのスペースのみ")
    local current_modified_col = vim.fn.strdisplaywidth(
      current_modified.text:sub(1, current_modified.name_start))
    assert_eq(current_modified_col, 3, "カレント編集済み行の名前の直前までが 3 セル")
    assert_eq(vim.fn.strdisplaywidth(
      current_modified.text:sub(1, current_modified.icon_start)), 1,
      "カレント編集済み行のアイコン開始列が1セル")
  end

  -- 全組み合わせでファイルタイプアイコンの開始列が揃う
  if current_item and other_item and other_modified and current_modified then
    local expected_icon_col = 1
    for _, item in ipairs({ current_item, other_item, other_modified, current_modified }) do
      assert_eq(vim.fn.strdisplaywidth(item.text:sub(1, item.icon_start)), expected_icon_col,
        "カレント/編集済みの全組み合わせでファイルタイプアイコン列が1セルに揃う")
    end
    for _, item in ipairs({ current_item, other_item, other_modified, current_modified }) do
      assert_eq(vim.fn.strdisplaywidth(item.text:sub(1, item.name_start)), 3,
        "カレント/編集済みの全組み合わせでバッファ名開始列が3セルに揃う")
    end
  end

  -- カスタムアイコン: 前後スペースを含めない指定がそのまま使われるか確認
  config.setup({ icons = { no_name = "D", term = "T", file = "F" } })

  local custom_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_option_value("buflisted", true, { buf = custom_buf })
  vim.api.nvim_win_set_buf(win, custom_buf)
  vim.api.nvim_set_option_value("modified", true, { buf = custom_buf })

  local custom_item = collect_item(custom_buf)
  assert_true(custom_item ~= nil, "カスタムアイコンの No Name バッファが収集される")
  if custom_item then
    assert_eq(custom_item.icon, "D", "no_name アイコンを前後スペースなしでそのまま使う")
    assert_eq(custom_item.text, " D No Name ",
      "左パディング + no_name アイコン + 空白 + 名前 + 右パディングになる")
    assert_eq(custom_item.icon_start, 1, "カスタム行の icon_start が 1 を指す")
    assert_eq(custom_item.icon_end, 2, "カスタム行の icon_end がファイル種別アイコンの末尾を指す")
    assert_eq(custom_item.name_start, 3,
      "カスタム行の name_start が左パディング + アイコン + 空白の次を指す")
    assert_eq(custom_item.text:sub(custom_item.name_start + 1, custom_item.name_end), "No Name",
      "カスタム行の name_start〜name_end がバッファ名と一致する")
    assert_eq(custom_item.text:sub(custom_item.name_end + 1), " ",
      "カスタム行の name_end の直後は右パディングのスペースのみ")
    local custom_col = vim.fn.strdisplaywidth(custom_item.text:sub(1, custom_item.name_start))
    assert_eq(custom_col, 3, "カスタム行の名前の直前までが 3 セル")
    assert_eq(vim.fn.strdisplaywidth(custom_item.text:sub(1, custom_item.icon_start)), 1,
      "カスタム行のアイコン開始列が1セル")
  end

  local custom_term_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(custom_term_buf, "term://bufctl-custom//12345:/bin/sh")
  vim.api.nvim_set_option_value("buflisted", true, { buf = custom_term_buf })
  local custom_term_item = collect_item(custom_term_buf)
  assert_true(custom_term_item ~= nil, "カスタムアイコンの端末バッファが収集される")
  if custom_term_item then
    assert_eq(custom_term_item.icon, "T", "term アイコンを前後スペースなしでそのまま使う")
    assert_eq(custom_term_item.text, " T sh ",
      "未カレントのカスタム端末行は 左パディング + term アイコン + 空白 + 名前 + 右パディングになる")
    assert_eq(custom_term_item.icon_start, 1, "カスタム端末行の icon_start が 1 を指す")
    assert_eq(custom_term_item.name_start, 3,
      "カスタム端末行の name_start が左パディング + アイコン + 空白の次を指す")
    assert_eq(custom_term_item.text:sub(custom_term_item.name_end + 1), " ",
      "カスタム端末行の name_end の直後は右パディングのスペースのみ")
    local custom_term_col = vim.fn.strdisplaywidth(custom_term_item.text:sub(1, custom_term_item.name_start))
    assert_eq(custom_term_col, 3, "カスタム端末行の名前の直前までが 3 セル")
  end

  -- 後始末: 設定・バッファ・キャッシュを元に戻す
  vim.api.nvim_win_set_buf(win, orig_buf)
  vim.api.nvim_buf_delete(custom_term_buf, { force = true })
  vim.api.nvim_buf_delete(custom_buf, { force = true })
  vim.api.nvim_buf_delete(other_buf, { force = true })
  vim.api.nvim_buf_delete(current_buf, { force = true })
  config.setup({})
  package.loaded["nvim-web-devicons"] = orig_devicons
  package.loaded["bufctl.bufinfo"] = nil
  require("bufctl.bufinfo")
end)

----------------------------------------------------------------------
-- 名前ハイライトグループの定義 (状態の組み合わせ)
----------------------------------------------------------------------
suite("名前ハイライトグループの定義", function()
  local config = require("bufctl.config")
  local Picker = require("bufctl.picker")

  -- clearmatches の検証用に一時フロートウィンドウを開く
  local orig_win = vim.api.nvim_get_current_win()
  local test_buf = vim.api.nvim_create_buf(false, true)
  local test_win = vim.api.nvim_open_win(test_buf, true, {
    relative = "editor",
    row = 1,
    col = 1,
    width = 40,
    height = 3,
    style = "minimal",
  })
  local picker = Picker.new()
  picker.winid = test_win
  picker.bufnr = test_buf

  -- グループの属性を検証する (fg は数値、bold/underline は真偽値)
  local function assert_group(name, expected, label)
    local spec = vim.api.nvim_get_hl(0, { name = name })
    assert_eq(spec.fg, expected.fg, label .. ": " .. name .. " の fg が一致する")
    assert_eq(spec.bold == true, expected.bold == true, label .. ": " .. name .. " の bold が一致する")
    assert_eq(spec.underline == true, expected.underline == true,
      label .. ": " .. name .. " の underline が一致する")
  end

  -- デフォルト設定: 12 通りの組み合わせが仕様どおりの属性になる
  config.setup({})
  -- 古い matchadd が残っていても掃除されることを確認する
  vim.fn.matchadd('Search', '^\\Vtest', 10, 7)
  picker:_apply_highlights()
  assert_eq(#vim.fn.getmatches(test_win), 0, "旧 matchadd がすべて掃除される")

  local term_fg = 0xa6e3a1
  local nofile_fg = 0x6c7086
  local modified_fg = 0xf9e2af
  local normal = { fg = nil, bold = false, underline = false }
  local current = { fg = nil, bold = false, underline = true }
  local modified = { fg = modified_fg, bold = false, underline = false }
  local current_modified = { fg = modified_fg, bold = false, underline = true }
  local cases = {
    { "BufCtlNameNormal", normal },
    { "BufCtlNameNormalCurrent", current },
    { "BufCtlNameNormalModified", modified },
    { "BufCtlNameNormalCurrentModified", current_modified },
    { "BufCtlNameTerm", { fg = term_fg, bold = false, underline = false } },
    { "BufCtlNameTermCurrent", { fg = term_fg, bold = false, underline = true } },
    { "BufCtlNameTermModified", { fg = modified_fg, bold = false, underline = false } },
    { "BufCtlNameTermCurrentModified", { fg = modified_fg, bold = false, underline = true } },
    { "BufCtlNameNoFile", { fg = nofile_fg, bold = false, underline = false } },
    { "BufCtlNameNoFileCurrent", { fg = nofile_fg, bold = false, underline = true } },
    { "BufCtlNameNoFileModified", { fg = modified_fg, bold = false, underline = false } },
    { "BufCtlNameNoFileCurrentModified", { fg = modified_fg, bold = false, underline = true } },
  }
  for _, case in ipairs(cases) do
    assert_group(case[1], case[2], "デフォルト")
  end

  -- カスタム highlights 設定が各グループに反映される
  config.setup({
    highlights = {
      current = { italic = true },
      modified = { fg = '#abcdef' },
      term = { fg = '#112233' },
      nofile = { fg = '#445566' },
    },
  })
  picker:_apply_highlights()
  local term = vim.api.nvim_get_hl(0, { name = 'BufCtlNameTerm' })
  assert_eq(term.fg, 0x112233, "カスタム term 色が端末グループに反映される")
  local term_mod = vim.api.nvim_get_hl(0, { name = 'BufCtlNameTermModified' })
  assert_eq(term_mod.fg, 0xabcdef, "カスタム modified 色が端末ベースより優先して反映される")
  assert_eq(term_mod.bold == true, false, "デフォルトの modified に bold は付かない")
  local term_current = vim.api.nvim_get_hl(0, { name = 'BufCtlNameTermCurrent' })
  assert_eq(term_current.fg, 0x112233, "カレント端末は term 色のまま")
  assert_eq(term_current.italic == true, true, "カスタム current の italic が端末グループに反映される")
  local nofile_current = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFileCurrent' })
  assert_eq(nofile_current.fg, 0x445566, "カスタム nofile 色が無名グループに反映される")
  assert_eq(nofile_current.italic == true, true, "current のスタイルが無名グループにも加算される")
  local normal_current_modified = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNormalCurrentModified' })
  assert_eq(normal_current_modified.fg, 0xabcdef, "current+modified で modified の色が反映される")
  assert_eq(normal_current_modified.italic == true, true, "current+modified で両方の属性が加算される")
  assert_eq(normal_current_modified.underline == true, true,
    "指定しなかった属性はデフォルト設定から引き継がれる")

  -- link 指定: リンク先の色を解決した上で current/modified の属性とマージされる
  config.setup({
    highlights = {
      nofile = { link = 'Statement' },
      current = { underline = true },
      modified = { fg = '#f9e2af' },
    },
  })
  local ok_link = pcall(function()
    picker:_apply_highlights()
  end)
  assert_true(ok_link, "nofile に link を指定してエラーにならない")
  local statement = vim.api.nvim_get_hl(0, { name = 'Statement', link = false })
  local linked_nofile_current = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFileCurrent' })
  assert_eq(linked_nofile_current.fg, statement.fg,
    "link 先 (Statement) の fg が無名カレントグループに反映される")
  assert_eq(linked_nofile_current.underline == true, true,
    "link 指定でも current の下線が無名カレントグループに反映される")
  local linked_nofile_modified = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFileModified' })
  assert_eq(linked_nofile_modified.fg, 0xf9e2af,
    "link 先の fg より modified の黄色 fg が優先される")
  local linked_nofile_current_modified =
    vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFileCurrentModified' })
  assert_eq(linked_nofile_current_modified.fg, 0xf9e2af,
    "link 先の fg より modified の黄色 fg が優先される (current+modified)")
  assert_eq(linked_nofile_current_modified.underline == true, true,
    "link 指定でも current+modified の下線が反映される")

  -- current 側の link 指定もリンク先属性と modified 属性がマージされる
  config.setup({
    highlights = {
      current = { link = 'Search' },
      modified = { fg = '#f9e2af' },
      term = { fg = '#a6e3a1' },
    },
  })
  local ok_current_link = pcall(function()
    picker:_apply_highlights()
  end)
  assert_true(ok_current_link, "current に link を指定してエラーにならない")
  local search = vim.api.nvim_get_hl(0, { name = 'Search', link = false })
  local linked_term_current_modified =
    vim.api.nvim_get_hl(0, { name = 'BufCtlNameTermCurrentModified' })
  assert_eq(linked_term_current_modified.bg, search.bg,
    "current の link 先 (Search) の bg が端末グループに反映される")
  assert_eq(linked_term_current_modified.fg, 0xf9e2af,
    "modified の黄色 fg が current の link 先や term の fg より優先される")

  -- link 先が未定義の場合でも link を維持してエラーにならない
  config.setup({
    highlights = {
      nofile = { link = 'BufCtlUndefinedHighlightGroup' },
      current = { underline = true },
      modified = { fg = '#f9e2af' },
    },
  })
  local ok_missing_link = pcall(function()
    picker:_apply_highlights()
  end)
  assert_true(ok_missing_link, "未定義の link 先を指定してもエラーにならない")
  local missing_nofile = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFile' })
  assert_eq(missing_nofile.link, "BufCtlUndefinedHighlightGroup",
    "未定義の link 先では link が維持される")
  local missing_nofile_current = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFileCurrent' })
  assert_eq(missing_nofile_current.link, "BufCtlUndefinedHighlightGroup",
    "未定義の link 先でも current 付きグループに link が維持される")
  assert_eq(missing_nofile_current.underline == true, true,
    "未定義の link 先でも current の下線は保持される")
  local missing_nofile_modified = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNoFileModified' })
  assert_eq(missing_nofile_modified.fg, 0xf9e2af,
    "未定義の link 先でも modified の色は保持される")

  -- false / 非テーブルの指定でも落ちずにデフォルト相当へフォールバックする
  config.setup({
    highlights = {
      current = false,
      modified = 'invalid',
      nofile = false,
    },
  })
  local ok_invalid = pcall(function()
    picker:_apply_highlights()
  end)
  assert_true(ok_invalid, "false や非テーブルの highlights 指定でもエラーにならない")
  local invalid_normal = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNormal' })
  assert_eq(invalid_normal.underline == true, false,
    "false を渡した current は属性なしとして扱われる")
  local invalid_modified = vim.api.nvim_get_hl(0, { name = 'BufCtlNameNormalModified' })
  assert_eq(invalid_modified.fg == 0xf9e2af, false,
    "非テーブルの modified は無視され黄色 fg が付かない")

  -- 後始末: 設定・ウィンドウ・バッファを元に戻す
  vim.api.nvim_win_close(test_win, true)
  vim.api.nvim_buf_delete(test_buf, { force = true })
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.api.nvim_set_current_win(orig_win)
  end
  config.setup({})
end)

----------------------------------------------------------------------
-- バッファ名の状態ハイライト (下線 / 変更あり黄色 / 無名グレー / 端末緑)
----------------------------------------------------------------------
suite("バッファ名のハイライト", function()
  local config = require("bufctl.config")
  local Picker = require("bufctl.picker")

  config.setup({})

  local orig_win = vim.api.nvim_get_current_win()

  -- 表示行と位置情報を持つ item を作る (左右に半角スペース1つのパディング付き)
  local function make_item(name, icon, icon_hl, opts)
    opts = opts or {}
    local text = " " .. icon .. " " .. name .. " "
    local icon_start = 1
    local icon_end = icon_start + #icon
    local name_start = icon_end + 1
    return {
      bufnr = -1,
      name = name,
      text = text,
      is_current = opts.is_current == true,
      is_modified = opts.is_modified == true,
      is_term = opts.is_term == true,
      is_nofile = opts.is_nofile == true,
      icon = icon,
      icon_hl = icon_hl,
      icon_start = icon_start,
      icon_end = icon_end,
      name_start = name_start,
      name_end = name_start + #name,
    }
  end

  local items = {
    make_item("normal.lua", "X", "DevIconMock", {}),
    make_item("current.lua", "X", "DevIconMock", { is_current = true }),
    make_item("modified.lua", "X", "DevIconMock", { is_modified = true }),
    make_item("both.lua", "X", "DevIconMock", { is_current = true, is_modified = true }),
    make_item("zsh", "", nil, { is_term = true }),
    make_item("sh", "", nil, { is_term = true, is_modified = true }),
    make_item("fish", "", nil, { is_term = true, is_current = true }),
    make_item("No Name", "󱪟", "DevIconMock", { is_nofile = true }),
    make_item("No Name", "󱪟", "DevIconMock", { is_nofile = true, is_current = true }),
    make_item("No Name", "󱪟", "DevIconMock", { is_nofile = true, is_modified = true }),
    make_item("日本語ファイル名.lua", "X", "DevIconMock", {}),
    make_item("No Name", "󱪟", "DevIconMock",
      { is_nofile = true, is_current = true, is_modified = true }),
  }

  local picker = Picker.new()
  picker.bufnr = vim.api.nvim_create_buf(false, true)
  picker.winid = vim.api.nvim_open_win(picker.bufnr, false, {
    relative = "editor",
    row = 1,
    col = 1,
    width = 40,
    height = 6,
    style = "minimal",
  })
  picker.items = items
  picker:_apply_highlights()
  picker:_render()

  local ns = vim.api.nvim_get_namespaces()["bufctl_icons"]
  local marks_by_row = {}
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(picker.bufnr, ns, 0, -1, { details = true })) do
    local row = mark[2]
    marks_by_row[row] = marks_by_row[row] or {}
    table.insert(marks_by_row[row], {
      start_col = mark[3],
      end_col = mark[4].end_col,
      hl_group = mark[4].hl_group,
    })
  end

  local function find_mark(row, hl_group)
    for _, m in ipairs(marks_by_row[row] or {}) do
      if m.hl_group == hl_group then
        return m
      end
    end
    return nil
  end

  local green = 0xa6e3a1
  local gray = 0x6c7086
  local yellow = 0xf9e2af

  -- 名前 extmark の hl_group と、そのグループの実属性を検証する
  local expected_name_hl = {
    { index = 1, hl = "BufCtlNameNormal", fg = nil, bold = false, underline = false,
      label = "通常バッファ" },
    { index = 2, hl = "BufCtlNameNormalCurrent", fg = nil, bold = false, underline = true,
      label = "カレントバッファ" },
    { index = 3, hl = "BufCtlNameNormalModified", fg = yellow, bold = false, underline = false,
      label = "変更ありバッファ" },
    { index = 4, hl = "BufCtlNameNormalCurrentModified", fg = yellow, bold = false, underline = true,
      label = "カレントかつ変更ありバッファ" },
    { index = 5, hl = "BufCtlNameTerm", fg = green, bold = false, underline = false,
      label = "端末バッファ" },
    { index = 6, hl = "BufCtlNameTermModified", fg = yellow, bold = false, underline = false,
      label = "変更あり端末バッファ" },
    { index = 7, hl = "BufCtlNameTermCurrent", fg = green, bold = false, underline = true,
      label = "カレント端末バッファ" },
    { index = 8, hl = "BufCtlNameNoFile", fg = gray, bold = false, underline = false,
      label = "無名バッファ" },
    { index = 9, hl = "BufCtlNameNoFileCurrent", fg = gray, bold = false, underline = true,
      label = "カレント無名バッファ" },
    { index = 10, hl = "BufCtlNameNoFileModified", fg = yellow, bold = false, underline = false,
      label = "変更あり無名バッファ" },
    { index = 11, hl = "BufCtlNameNormal", fg = nil, bold = false, underline = false,
      label = "マルチバイト名の通常バッファ" },
    { index = 12, hl = "BufCtlNameNoFileCurrentModified", fg = yellow, bold = false, underline = true,
      label = "カレントかつ変更ありの無名バッファ" },
  }
  for _, case in ipairs(expected_name_hl) do
    local item = items[case.index]
    local row = case.index - 1
    local mark = find_mark(row, case.hl)
    assert_true(mark ~= nil, case.label .. "の名前 extmark が " .. case.hl .. " になる")
    if mark then
      assert_eq(mark.start_col, item.name_start,
        case.label .. "の名前 extmark 開始位置が name_start と一致する")
      assert_eq(mark.end_col, item.name_end,
        case.label .. "の名前 extmark 終了位置が name_end と一致する")
      local spec = vim.api.nvim_get_hl(0, { name = case.hl })
      assert_eq(spec.fg, case.fg, case.label .. "のグループ fg が仕様どおり")
      assert_eq(spec.bold == true, case.bold, case.label .. "のグループ bold が仕様どおり")
      assert_eq(spec.underline == true, case.underline, case.label .. "のグループ underline が仕様どおり")
    end
    -- 名前部分に別の hl_group の extmark が付いていないこと
    local name_mark_count = 0
    for _, m in ipairs(marks_by_row[row] or {}) do
      if m.start_col == item.name_start and m.end_col == item.name_end then
        name_mark_count = name_mark_count + 1
      end
    end
    assert_eq(name_mark_count, 1, case.label .. "の名前 extmark は1つだけ")
  end

  -- devicon のアイコン extmark は名前の着色の影響を受けない
  for _, index in ipairs({ 1, 2, 3, 4, 8, 9, 10, 11, 12 }) do
    local item = items[index]
    local row = index - 1
    local icon_mark = find_mark(row, "DevIconMock")
    assert_true(icon_mark ~= nil, "行 " .. index .. " のアイコン extmark が維持される")
    if icon_mark then
      assert_eq(icon_mark.start_col, item.icon_start,
        "行 " .. index .. " のアイコン extmark 開始位置が icon_start と一致する")
      assert_eq(icon_mark.end_col, item.icon_end,
        "行 " .. index .. " のアイコン extmark 終了位置が icon_end と一致する")
      assert_eq(icon_mark.start_col, 1,
        "行 " .. index .. " のアイコン extmark に左パディングが含まれない")
    end
    -- アイコン部分に名前用の extmark が付かないこと
    local other_icon_marks = 0
    for _, m in ipairs(marks_by_row[row] or {}) do
      if m.start_col == item.icon_start and m.hl_group ~= "DevIconMock" then
        other_icon_marks = other_icon_marks + 1
      end
    end
    assert_eq(other_icon_marks, 0, "行 " .. index .. " のアイコンに名前用 extmark が付かない")
  end

  -- 先頭パディングと末尾パディングの位置にハイライト extmark が付かないこと
  for index = 1, #items do
    local item = items[index]
    local row = index - 1
    assert_eq(vim.api.nvim_buf_get_lines(picker.bufnr, row, row + 1, false)[1]:sub(1, 1), " ",
      "行 " .. index .. " の先頭は左パディングのスペース")
    assert_eq(vim.api.nvim_buf_get_lines(picker.bufnr, row, row + 1, false)[1]:sub(-1), " ",
      "行 " .. index .. " の末尾は右パディングのスペース")
    local padded = 0
    for _, m in ipairs(marks_by_row[row] or {}) do
      -- 先頭パディング (col 0) を含む extmark
      if m.start_col < 1 then
        padded = padded + 1
      end
      -- 末尾パディング (最終バイト) を含む extmark
      if m.end_col > #item.text - 1 then
        padded = padded + 1
      end
    end
    assert_eq(padded, 0, "行 " .. index .. " の左右パディングにハイライトが付かない")
  end

  -- truncate 時も名前ハイライトが壊れず省略記号を含まない
  config.setup({ window = { max_width = 10 } })
  local long_item = make_item("very_long_name.lua", "X", nil, { is_modified = true })
  picker.items = { long_item }
  local rows = picker:_layout()
  picker:_render(rows)
  local line = vim.api.nvim_buf_get_lines(picker.bufnr, 0, 1, false)[1]
  assert_true(line:sub(-3) == "…", "truncate された行が省略記号で終わる")
  local trunc_marks = vim.api.nvim_buf_get_extmarks(picker.bufnr, ns, 0, -1, { details = true })
  local trunc_name_mark
  for _, mark in ipairs(trunc_marks) do
    if mark[4].hl_group == "BufCtlNameNormalModified" then
      trunc_name_mark = { mark[3], mark[4].end_col }
    end
  end
  assert_true(trunc_name_mark ~= nil, "truncate 時も変更ありの名前ハイライトが付く")
  if trunc_name_mark then
    assert_true(trunc_name_mark[1] >= 2 and trunc_name_mark[1] <= #line,
      "truncate 時の名前 extmark 開始位置が行内に収まり左パディングを含まない")
    assert_true(trunc_name_mark[2] <= #line - 3,
      "truncate 時の名前 extmark 終了位置が省略記号を含まない")
  end
  assert_eq(line:sub(1, 1), " ", "truncate 時も左パディングのスペースが残る")
  assert_eq(line:sub(-3), "…", "truncate 時は省略記号が行末に来る (右パディングは省略される)")

  -- 後始末: 設定・ウィンドウ・バッファを元に戻す
  if picker.winid and vim.api.nvim_win_is_valid(picker.winid) then
    vim.api.nvim_win_close(picker.winid, true)
  end
  if picker.bufnr and vim.api.nvim_buf_is_valid(picker.bufnr) then
    vim.api.nvim_buf_delete(picker.bufnr, { force = true })
  end
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.api.nvim_set_current_win(orig_win)
  end
  config.setup({})
end)

----------------------------------------------------------------------
-- Picker インスタンス生成 (UI なしの範囲で)
----------------------------------------------------------------------
suite("picker.lua (new)", function()
  local Picker = require("bufctl.picker")

  local picker = Picker.new()
  assert_eq(type(picker), "table", "new() がテーブルを返す")
  assert_eq(type(picker.open), "function", "picker.open が存在する")
  assert_eq(type(picker.close), "function", "picker.close が存在する")
  assert_eq(type(picker.items), "table", "picker.items が初期化されている")
  assert_eq(#picker.items, 0, "picker.items は空")
  assert_eq(picker.longest, 0, "picker.longest は 0")
  assert_eq(type(picker.pre_winid), "number", "pre_winid がウィンドウID")
end)

----------------------------------------------------------------------
-- Picker の開閉 (トグル動作)
----------------------------------------------------------------------
suite("picker.lua (開閉)", function()
  local bufctl = require("bufctl")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 表示対象のバッファを用意する
  local test_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_option_value("buflisted", true, { buf = test_buf })

  local picker_winid, picker_bufnr
  do
    -- 初回オープン: M.open() 経由でウィンドウが作成されピッカーがアクティブになる
    bufctl.open()
    picker_winid = vim.g.bufctl_winid
    picker_bufnr = vim.g.bufctl_bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid), "初回 open() でピッカーウィンドウが作成される")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid, "初回 open() でピッカーがアクティブになる")
    assert_eq(vim.o.guicursor, "a:ver1", "ピッカー表示中は guicursor が設定される")
    assert_eq(vim.api.nvim_get_option_value("signcolumn", { win = picker_winid }), "no", "初回 open() から signcolumn が no に設定される")

    -- 非アクティブだが表示中: 別インスタンスの M.open() でも既存ウィンドウへ移動し描画が継続する
    vim.fn.win_gotoid(orig_win)
    assert_eq(vim.api.nvim_get_current_win(), orig_win, "別ウィンドウへ移動できる")
    bufctl.open()
    assert_eq(vim.g.bufctl_winid, picker_winid, "表示中の open() でウィンドウが再利用される")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid, "表示中の open() でピッカーへ移動する")
    assert_eq(vim.o.guicursor, "a:ver1", "再表示後も guicursor が設定されている")

    -- アクティブな状態で再度 M.open(): エラーにならず閉じ、guicursor も元に戻る
    local ok, err = pcall(function() bufctl.open() end)
    assert_true(ok, "アクティブ時の再 open() がエラーにならない" .. (ok and "" or (": " .. vim.inspect(err))))
    assert_true(not vim.api.nvim_win_is_valid(picker_winid), "アクティブ時の再 open() でウィンドウが閉じる")
    assert_eq(vim.o.guicursor, orig_guicursor, "トグルで閉じた後に guicursor が元に戻る")
    assert_eq(vim.g.bufctl_orig_guicursor, nil, "復元後に保存した guicursor がクリアされる")
  end

  -- クリーンアップ: テスト用バッファ (ピッカーのバッファ含む) とグローバルを元に戻す
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  vim.api.nvim_buf_delete(test_buf, { force = true })
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker の最大幅と省略表示
----------------------------------------------------------------------
suite("picker.lua (最大幅と省略表示)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 省略対象になる長い名前のバッファを用意する
  local long_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(long_buf, "very_long_file_name_for_truncation_test.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = long_buf })

  config.setup({ window = { max_width = 20 } })

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid), "max_width 設定でもピッカーが開く")

  if picker_winid and vim.api.nvim_win_is_valid(picker_winid) then
    local lines = vim.api.nvim_buf_get_lines(picker_bufnr, 0, -1, false)
    local long_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == long_buf then
        long_row = i
        break
      end
    end
    assert_true(long_row ~= nil, "長い名前のバッファが一覧に含まれる")
    if long_row then
      local line = lines[long_row]
      assert_true(vim.fn.strdisplaywidth(line) <= 20, "長い名前の行が max_width セル以内に収まる")
      assert_eq(line:sub(-3), "…", "省略された行が '…' で終わる")
    end
    for _, line in ipairs(lines) do
      assert_true(vim.fn.strdisplaywidth(line) <= 20, "すべての行が max_width セル以内に収まる")
    end

    local max_display = 0
    for _, line in ipairs(lines) do
      max_display = math.max(max_display, vim.fn.strdisplaywidth(line))
    end
    local wcfg = win_config(picker_winid)
    assert_true(wcfg.width <= 20, "ウィンドウ幅が max_width 以下")
    assert_eq(wcfg.width, max_display, "ウィンドウ幅が描画後の最長行の表示幅と一致する")

    -- extmark の名前範囲が描画行内に収まり、省略記号を含まないことを確認する
    local ns = vim.api.nvim_get_namespaces()["bufctl_icons"]
    local marks = vim.api.nvim_buf_get_extmarks(picker_bufnr, ns, 0, -1, { details = true })
    for _, mark in ipairs(marks) do
      local row = mark[2] + 1
      local line_len = #lines[row]
      local end_col = mark[4].end_col
      assert_true(mark[3] >= 0 and mark[3] <= line_len, "extmark の開始位置が描画行内に収まる")
      assert_true(end_col >= mark[3] and end_col <= line_len, "extmark の終了位置が描画行内に収まる")
      if long_row and row == long_row then
        assert_true(end_col <= line_len - 3, "省略記号がハイライト範囲に含まれない")
      end
    end

    -- ambiwidth=double でも省略後の表示幅が max_width を超えない
    local orig_ambiwidth = vim.o.ambiwidth
    vim.o.ambiwidth = "double"
    local double_rows = picker:_layout()
    local double_within = true
    for _, row in ipairs(double_rows) do
      if vim.fn.strdisplaywidth(row.text) > 20 then
        double_within = false
      end
    end
    vim.o.ambiwidth = orig_ambiwidth
    assert_true(double_within, "ambiwidth=double でも省略後の描画行が max_width 以内に収まる")
  end

  -- 後始末: ピッカー・バッファ・設定・グローバルを元に戻す
  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  vim.api.nvim_buf_delete(long_buf, { force = true })
  config.setup({ window = { max_width = 80 } })
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker の表示幅計測 (全角文字・タブ)
----------------------------------------------------------------------
suite("picker.lua (表示幅計測)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 全角文字とタブを含む名前のバッファを用意する
  local wide_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(wide_buf, "あいうえお_buf.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = wide_buf })
  local tab_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(tab_buf, "tab\tname_buf.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = tab_buf })

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "全角文字・タブを含むバッファでピッカーが開く")
  if picker_winid and vim.api.nvim_win_is_valid(picker_winid) then
    local lines = vim.api.nvim_buf_get_lines(picker_bufnr, 0, -1, false)
    local max_display = 0
    local has_wide = false
    local has_tab = false
    for _, line in ipairs(lines) do
      max_display = math.max(max_display, vim.fn.strdisplaywidth(line))
      if line:find("あ", 1, true) then
        has_wide = true
      end
      if line:find("\t", 1, true) then
        has_tab = true
      end
    end
    local wcfg = win_config(picker_winid)
    assert_true(has_wide, "全角文字を含む行が描画される")
    assert_true(has_tab, "タブを含む行が描画される")
    assert_eq(wcfg.width, max_display, "全角文字・タブがあってもウィンドウ幅が描画幅と一致する")
  end

  -- 後始末: ピッカー・バッファ・設定・グローバルを元に戻す
  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      vim.api.nvim_win_close(w, true)
    end
  end
  vim.api.nvim_buf_delete(tab_buf, { force = true })
  vim.api.nvim_buf_delete(wide_buf, { force = true })
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker のウィンドウ位置設定
----------------------------------------------------------------------
suite("picker.lua (ウィンドウ位置設定)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_laststatus = vim.o.laststatus
  local orig_showtabline = vim.o.showtabline
  local orig_tab = vim.api.nvim_get_current_tabpage()
  local orig_win = vim.api.nvim_get_current_win()
  -- テストで増えたウィンドウを後始末するため、開始時のウィンドウを記録する
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil
  -- 基本の端密着を検証するため、タブライン・ステータスラインを非表示にする
  vim.o.laststatus = 0
  vim.o.showtabline = 0

  local function open_once()
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_pre_winid = nil
    local picker = Picker.new()
    picker:open()
    local wcfg = nil
    if picker.winid and vim.api.nvim_win_is_valid(picker.winid) then
      wcfg = win_config(picker.winid)
    end
    local bufnr = picker.bufnr
    picker:close()
    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end
    return wcfg
  end

  -- anchor/row/col と幅・高さから画面内に収まるかを値ベースで確認する
  local function assert_within_screen(wcfg, msg)
    local left, top, right, bottom
    if wcfg.anchor == "NW" then
      left, top, right, bottom = wcfg.col, wcfg.row, wcfg.col + wcfg.width, wcfg.row + wcfg.height
    elseif wcfg.anchor == "NE" then
      left, top, right, bottom = wcfg.col - wcfg.width, wcfg.row, wcfg.col, wcfg.row + wcfg.height
    elseif wcfg.anchor == "SW" then
      left, top, right, bottom = wcfg.col, wcfg.row - wcfg.height, wcfg.col + wcfg.width, wcfg.row
    elseif wcfg.anchor == "SE" then
      left, top, right, bottom = wcfg.col - wcfg.width, wcfg.row - wcfg.height, wcfg.col, wcfg.row
    else
      assert_true(false, msg .. " (不明な anchor: " .. tostring(wcfg.anchor) .. ")")
      return
    end
    assert_true(left >= 0 and top >= 0 and right <= vim.o.columns and bottom <= vim.o.lines, msg)
  end

  -- 未指定時はデフォルト位置 (左下・画面端に余白なし) に配置される
  config.setup({ window = { row = false, col = false } })
  local auto = open_once()
  assert_true(auto ~= nil, "未指定時にピッカーが開く")
  if auto then
    assert_eq(auto.anchor, "SW", "未指定時は anchor が SW になる")
    assert_eq(auto.row, vim.o.lines - vim.o.cmdheight, "未指定時は row が画面下端の配置になる")
    assert_eq(auto.col, 0, "未指定時は col が 0 になる")
  end

  -- 4隅それぞれの配置 (anchor / row / col はボーダーを含む外枠の角座標)
  local corners = {
    { position = "top-left", anchor = "NW", row = 0, col = 0 },
    { position = "top-right", anchor = "NE", row = 0, col = vim.o.columns },
    { position = "bottom-left", anchor = "SW", row = vim.o.lines - vim.o.cmdheight, col = 0 },
    { position = "bottom-right", anchor = "SE", row = vim.o.lines - vim.o.cmdheight, col = vim.o.columns },
  }
  for _, c in ipairs(corners) do
    config.setup({ window = { position = c.position } })
    local corner_cfg = open_once()
    assert_true(corner_cfg ~= nil, "position=" .. c.position .. " でピッカーが開く")
    if corner_cfg then
      assert_eq(corner_cfg.anchor, c.anchor, "position=" .. c.position .. " の anchor が一致する")
      assert_eq(corner_cfg.row, c.row,
        "position=" .. c.position .. " の外枠の row が画面端に一致する")
      assert_eq(corner_cfg.col, c.col,
        "position=" .. c.position .. " の外枠の col が画面端に一致する")
      assert_within_screen(corner_cfg, "position=" .. c.position .. " のウィンドウが画面内に収まる")
    end
  end

  -- 不正な position は bottom-left にフォールバックする
  config.setup({ window = { position = "invalid" } })
  local invalid_pos = open_once()
  assert_true(invalid_pos ~= nil, "不正な position でもピッカーが開く")
  if invalid_pos then
    assert_eq(invalid_pos.anchor, "SW", "不正な position は bottom-left の anchor にフォールバックする")
    assert_eq(invalid_pos.row, vim.o.lines - vim.o.cmdheight,
      "不正な position は bottom-left の row にフォールバックする")
    assert_eq(invalid_pos.col, 0, "不正な position は bottom-left の col にフォールバックする")
  end

  -- row / col を指定した場合はその値が使われる
  config.setup({ window = { position = "top-right", row = 5, col = 10 } })
  local fixed = open_once()
  assert_true(fixed ~= nil, "位置指定でもピッカーが開く")
  if fixed then
    assert_eq(fixed.anchor, "NE", "position 由来の anchor は維持される")
    assert_eq(fixed.row, 5, "指定した window.row が反映される")
    assert_eq(fixed.col, 10, "指定した window.col が反映される")
  end

  -- anchor を文字列で指定した場合は position 由来の anchor を上書きする
  config.setup({ window = { position = "bottom-left", anchor = "NE" } })
  local anchor_override = open_once()
  assert_true(anchor_override ~= nil, "anchor 指定でもピッカーが開く")
  if anchor_override then
    assert_eq(anchor_override.anchor, "NE", "指定した window.anchor が反映される")
    assert_eq(anchor_override.row, vim.o.lines - vim.o.cmdheight,
      "anchor 上書きでも position 由来の row は維持される")
    assert_eq(anchor_override.col, 0, "anchor 上書きでも position 由来の col は維持される")
  end

  -- 不正な anchor はエラーにならず position 由来の anchor にフォールバックする
  config.setup({ window = { position = "top-left", anchor = "invalid" } })
  local ok_invalid_anchor, invalid_anchor = pcall(open_once)
  assert_true(ok_invalid_anchor, "不正な anchor でもエラーにならずピッカーが開く"
    .. (ok_invalid_anchor and "" or (": " .. vim.inspect(invalid_anchor))))
  if ok_invalid_anchor and invalid_anchor then
    assert_eq(invalid_anchor.anchor, "NW", "不正な anchor は position 由来の anchor にフォールバックする")
  end

  -- anchor=false の場合は position 由来の anchor を使う
  config.setup({ window = { position = "bottom-right", anchor = false } })
  local false_anchor = open_once()
  assert_true(false_anchor ~= nil, "anchor=false でもピッカーが開く")
  if false_anchor then
    assert_eq(false_anchor.anchor, "SE", "anchor=false は position 由来の anchor になる")
  end

  -- 一度数値で設定した後に false を渡すと position の自動配置に戻る
  config.setup({ window = { row = false, col = false } })
  local reset = open_once()
  assert_true(reset ~= nil, "false 指定でもピッカーが開く")
  if reset then
    assert_eq(reset.row, vim.o.lines - vim.o.cmdheight, "false で row が自動配置に戻る")
    assert_eq(reset.col, 0, "false で col が自動配置に戻る")
  end

  -- 数値以外 (文字列) を渡した場合は position の自動配置にフォールバックする
  config.setup({ window = { row = "invalid", col = "invalid" } })
  local fallback = open_once()
  assert_true(fallback ~= nil, "数値以外の位置指定でもピッカーが開く")
  if fallback then
    assert_eq(fallback.row, vim.o.lines - vim.o.cmdheight, "数値以外の row は自動配置にフォールバックする")
    assert_eq(fallback.col, 0, "数値以外の col は自動配置にフォールバックする")
  end

  -- ステータスライン表示時は bottom 系の row がその分内側にずれる
  vim.o.laststatus = 2
  config.setup({ window = { position = "bottom-left" } })
  local sl_bl = open_once()
  assert_true(sl_bl ~= nil, "laststatus=2 の bottom-left でピッカーが開く")
  if sl_bl then
    assert_eq(sl_bl.row, vim.o.lines - vim.o.cmdheight - 1,
      "laststatus=2 では bottom-left の row がステータスライン分内側になる")
  end
  config.setup({ window = { position = "bottom-right" } })
  local sl_br = open_once()
  assert_true(sl_br ~= nil, "laststatus=2 の bottom-right でピッカーが開く")
  if sl_br then
    assert_eq(sl_br.row, vim.o.lines - vim.o.cmdheight - 1,
      "laststatus=2 では bottom-right の row がステータスライン分内側になる")
  end

  -- laststatus=3 (グローバルステータスライン) でもステータスラインあり扱い
  vim.o.laststatus = 3
  config.setup({ window = { position = "bottom-left" } })
  local ls3_bl = open_once()
  assert_true(ls3_bl ~= nil, "laststatus=3 の bottom-left でピッカーが開く")
  if ls3_bl then
    assert_eq(ls3_bl.row, vim.o.lines - vim.o.cmdheight - 1,
      "laststatus=3 では bottom-left の row がステータスライン分内側になる")
  end

  -- laststatus=0 ではステータスラインなし扱いで画面端に密着する
  vim.o.laststatus = 0
  config.setup({ window = { position = "bottom-left" } })
  local no_sl = open_once()
  assert_true(no_sl ~= nil, "laststatus=0 の bottom-left でピッカーが開く")
  if no_sl then
    assert_eq(no_sl.row, vim.o.lines - vim.o.cmdheight,
      "laststatus=0 では bottom-left の row が画面端に密着する")
  end

  -- laststatus=1 では通常ウィンドウが1枚ならなし、2枚ならステータスラインあり扱い
  vim.o.laststatus = 1
  config.setup({ window = { position = "bottom-left" } })
  local ls1_single = open_once()
  assert_true(ls1_single ~= nil, "laststatus=1 (1ウィンドウ) でピッカーが開く")
  if ls1_single then
    assert_eq(ls1_single.row, vim.o.lines - vim.o.cmdheight,
      "laststatus=1 で通常ウィンドウ1枚ならステータスラインなし扱い")
  end

  -- laststatus=1 でもフロートウィンドウは通常ウィンドウとして数えない
  local float_buf = vim.api.nvim_create_buf(false, true)
  local float_win = vim.api.nvim_open_win(float_buf, false, {
    relative = "editor",
    row = 1,
    col = 1,
    width = 5,
    height = 2,
    focusable = false,
  })
  local ls1_float = open_once()
  assert_true(ls1_float ~= nil, "laststatus=1 (通常1枚＋フロート1枚) でピッカーが開く")
  if ls1_float then
    assert_eq(ls1_float.row, vim.o.lines - vim.o.cmdheight,
      "laststatus=1 で別のフロート1枚があってもステータスラインなし扱い")
  end
  if vim.api.nvim_win_is_valid(float_win) then
    vim.api.nvim_win_close(float_win, true)
  end
  if vim.api.nvim_buf_is_valid(float_buf) then
    vim.api.nvim_buf_delete(float_buf, { force = true })
  end

  vim.cmd("split")
  local split_win = vim.api.nvim_get_current_win()
  local ls1_split = open_once()
  assert_true(ls1_split ~= nil, "laststatus=1 (2ウィンドウ) でピッカーが開く")
  if ls1_split then
    assert_eq(ls1_split.row, vim.o.lines - vim.o.cmdheight - 1,
      "laststatus=1 で通常ウィンドウ2枚ならステータスラインあり扱い")
  end
  if vim.api.nvim_win_is_valid(split_win) then
    vim.api.nvim_win_close(split_win, true)
  end

  -- タブライン表示時は top 系の row がその分内側にずれる
  vim.o.laststatus = 0
  vim.o.showtabline = 0
  config.setup({ window = { position = "top-left" } })
  local tl_none = open_once()
  assert_true(tl_none ~= nil, "showtabline=0 の top-left でピッカーが開く")
  if tl_none then
    assert_eq(tl_none.row, 0, "showtabline=0 では top-left の row が 0 になる")
  end
  config.setup({ window = { position = "top-right" } })
  local tr_none = open_once()
  assert_true(tr_none ~= nil, "showtabline=0 の top-right でピッカーが開く")
  if tr_none then
    assert_eq(tr_none.row, 0, "showtabline=0 では top-right の row が 0 になる")
  end

  -- showtabline=2 はタブ1枚でもタブラインあり扱い
  vim.o.showtabline = 2
  config.setup({ window = { position = "top-left" } })
  local tl_always = open_once()
  assert_true(tl_always ~= nil, "showtabline=2 の top-left でピッカーが開く")
  if tl_always then
    assert_eq(tl_always.row, 1, "showtabline=2 では top-left の row が 1 になる")
  end
  config.setup({ window = { position = "top-right" } })
  local tr_always = open_once()
  assert_true(tr_always ~= nil, "showtabline=2 の top-right でピッカーが開く")
  if tr_always then
    assert_eq(tr_always.row, 1, "showtabline=2 では top-right の row が 1 になる")
  end

  -- showtabline=1 はタブ1枚ならなし、2枚でタブラインあり扱い
  vim.o.showtabline = 1
  config.setup({ window = { position = "top-left" } })
  local tl_single = open_once()
  assert_true(tl_single ~= nil, "showtabline=1 (1タブ) の top-left でピッカーが開く")
  if tl_single then
    assert_eq(tl_single.row, 0, "showtabline=1 でタブ1枚なら top-left の row は 0")
  end

  vim.cmd("tabnew")
  local extra_tab = vim.api.nvim_get_current_tabpage()
  local extra_tab_buf = vim.api.nvim_get_current_buf()
  local tl_two = open_once()
  assert_true(tl_two ~= nil, "showtabline=1 (2タブ) の top-left でピッカーが開く")
  if tl_two then
    assert_eq(tl_two.row, 1, "showtabline=1 でタブ2枚なら top-left の row は 1")
  end
  if extra_tab ~= orig_tab and vim.api.nvim_tabpage_is_valid(extra_tab) then
    vim.cmd("tabclose!")
  end
  vim.api.nvim_set_current_tabpage(orig_tab)
  -- tabnew で作られたバッファが残っていれば削除する
  if extra_tab_buf and vim.api.nvim_buf_is_valid(extra_tab_buf) then
    vim.api.nvim_buf_delete(extra_tab_buf, { force = true })
  end

  -- 数値の window.row はマージン計算より優先される
  vim.o.showtabline = 2
  vim.o.laststatus = 2
  config.setup({ window = { position = "top-left", row = 5 } })
  local top_row_override = open_once()
  assert_true(top_row_override ~= nil, "row 指定の top-left でピッカーが開く")
  if top_row_override then
    assert_eq(top_row_override.row, 5, "top-left でも数値 row がマージンより優先される")
  end
  config.setup({ window = { position = "bottom-left", row = 5 } })
  local bottom_row_override = open_once()
  assert_true(bottom_row_override ~= nil, "row 指定の bottom-left でピッカーが開く")
  if bottom_row_override then
    assert_eq(bottom_row_override.row, 5, "bottom-left でも数値 row がマージンより優先される")
  end

  -- タブラインとステータスラインを両方有効にしても top はタブライン分、bottom はステータスライン分のみ
  vim.o.showtabline = 2
  vim.o.laststatus = 2
  config.setup({ window = { position = "top-left" } })
  local both_top = open_once()
  assert_true(both_top ~= nil, "両方表示時の top-left でピッカーが開く")
  if both_top then
    assert_eq(both_top.row, 1, "両方表示時も top-left の row はタブライン分の 1")
  end
  config.setup({ window = { position = "bottom-left" } })
  local both_bottom = open_once()
  assert_true(both_bottom ~= nil, "両方表示時の bottom-left でピッカーが開く")
  if both_bottom then
    assert_eq(both_bottom.row, vim.o.lines - vim.o.cmdheight - 1,
      "両方表示時も bottom-left の row はステータスライン分のみ内側になる")
  end

  -- 表示中のピッカーも再表示時に最新の画面状態・設定へ位置を更新する
  vim.o.showtabline = 0
  vim.o.laststatus = 0
  config.setup({ window = { position = "bottom-left" } })
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  local reuse_picker = Picker.new()
  reuse_picker:open()
  local reuse_winid = reuse_picker.winid
  local reuse_bufnr = reuse_picker.bufnr
  assert_true(reuse_winid ~= nil and vim.api.nvim_win_is_valid(reuse_winid),
    "再表示テスト用ピッカーが開く")
  if reuse_winid and vim.api.nvim_win_is_valid(reuse_winid) then
    assert_eq(win_config(reuse_winid).row, vim.o.lines - vim.o.cmdheight,
      "再表示前は画面端に配置される")
    -- フォーカスを移して非アクティブにする
    vim.fn.win_gotoid(orig_win)
    vim.o.laststatus = 2
    local reopen_sl = Picker.new()
    reopen_sl:open()
    assert_eq(win_config(reuse_winid).row, vim.o.lines - vim.o.cmdheight - 1,
      "再表示時にステータスライン分の row へ更新される")
    assert_eq(vim.api.nvim_get_current_win(), reuse_winid,
      "再表示時に既存のピッカーへフォーカスが移る")
    -- 位置と設定を変えて再度再表示する
    vim.fn.win_gotoid(orig_win)
    vim.o.showtabline = 2
    config.setup({ window = { position = "top-left" } })
    local reopen_tl = Picker.new()
    reopen_tl:open()
    local reused_cfg = win_config(reuse_winid)
    assert_eq(reused_cfg.row, 1, "再表示時にタブライン分の row へ更新される")
    assert_eq(reused_cfg.anchor, "NW", "再表示時に position 由来の anchor へ更新される")
    reopen_tl:close()
  end
  if reuse_bufnr and vim.api.nvim_buf_is_valid(reuse_bufnr) then
    vim.api.nvim_buf_delete(reuse_bufnr, { force = true })
  end
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil

  -- Neovim 0.9 系のテーブル形式の座標値も数値へ正規化される
  assert_true(
    Picker._config_number(42) == 42
      and Picker._config_number({ [false] = 42, [true] = 7 }) == 42
      and Picker._config_number({ [true] = 7 }) == 0
      and Picker._config_number(nil) == 0,
    "config_number が数値とテーブル座標を正規化する"
  )

  -- 後始末: 残ったウィンドウ・設定・グローバルを元に戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      vim.api.nvim_win_close(w, true)
    end
  end
  vim.o.laststatus = orig_laststatus
  vim.o.showtabline = orig_showtabline
  config.setup({ window = { row = false, col = false, anchor = false, position = "bottom-left" } })
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker の削除後の幅再計算
----------------------------------------------------------------------
suite("picker.lua (削除後の幅再計算)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({ window = { max_width = 80 } })

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 最長行になる長い名前と、短い名前のバッファを用意する
  local long_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(long_buf, "this_is_a_very_long_buffer_name_for_width_recalc_test.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = long_buf })
  local short_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(short_buf, "short_name.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = short_buf })

  local picker = Picker.new()
  picker:open()
  assert_true(picker.winid ~= nil and vim.api.nvim_win_is_valid(picker.winid), "ピッカーが開く")

  local function max_line_width()
    local lines = vim.api.nvim_buf_get_lines(picker.bufnr, 0, -1, false)
    local max_width = 0
    for _, line in ipairs(lines) do
      max_width = math.max(max_width, vim.fn.strdisplaywidth(line))
    end
    return max_width
  end

  if picker.winid and vim.api.nvim_win_is_valid(picker.winid) then
    local before_width = win_config(picker.winid).width
    assert_eq(before_width, max_line_width(), "オープン時の幅が描画後の最長行の表示幅と一致する")

    -- 最長行のバッファを選択して削除する
    local long_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == long_buf then
        long_row = i
        break
      end
    end
    assert_true(long_row ~= nil, "削除対象の長い名前バッファが一覧に含まれる")
    if long_row then
      vim.api.nvim_win_set_cursor(picker.winid, { long_row, 0 })
      picker:_on_delete()
      local after_width = win_config(picker.winid).width
      assert_eq(after_width, max_line_width(), "削除後の幅が残りの最長行の表示幅へ再計算される")
      assert_true(after_width < before_width, "最長行の削除でウィンドウ幅が縮む")
    end
  end

  -- 後始末: ピッカーとテスト用バッファを閉じて元に戻す
  local picker_bufnr = picker.bufnr
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    picker:close()
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  if vim.api.nvim_buf_is_valid(long_buf) then
    vim.api.nvim_buf_delete(long_buf, { force = true })
  end
  if vim.api.nvim_buf_is_valid(short_buf) then
    vim.api.nvim_buf_delete(short_buf, { force = true })
  end
  config.setup({ window = { max_width = 80 } })
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker の削除後処理 (カーソル位置のクランプ)
----------------------------------------------------------------------
suite("picker.lua (削除後処理)", function()
  local Picker = require("bufctl.picker")

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 削除対象 (先頭) と残るバッファ (末尾) を用意する
  local delete_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(delete_buf, "delete_target.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = delete_buf })
  local keep_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(keep_buf, "keep_target.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = keep_buf })

  local picker = Picker.new()
  picker:open()
  assert_true(picker.winid ~= nil and vim.api.nvim_win_is_valid(picker.winid), "ピッカーが開く")

  -- 先頭行の削除対象を選択する (見つからなければ末尾行を使う)
  local delete_row
  for i, item in ipairs(picker.items) do
    if item.bufnr == delete_buf then
      delete_row = i
      break
    end
  end
  assert_true(delete_row ~= nil, "削除対象バッファが一覧に含まれる")
  if delete_row then
    -- 削除対象が末尾行になるよう並べ替えて、行数減少時のクランプを確実に検証する
    local target_item = table.remove(picker.items, delete_row)
    table.insert(picker.items, target_item)
    local before_count = #picker.items
    picker:_render()
    vim.api.nvim_win_set_cursor(picker.winid, { before_count, 0 })
    picker:_on_delete()

    assert_eq(#picker.items, before_count - 1, "削除後に item が1件減る")
    local row = vim.api.nvim_win_get_cursor(picker.winid)[1]
    assert_true(row >= 1 and row <= #picker.items, "削除後もカーソルが有効範囲に収まる")
    assert_eq(row, #picker.items, "末尾行を削除した場合は最終行へクランプされる")
  end

  -- 後始末: ピッカーとテスト用バッファを閉じて元に戻す
  local picker_bufnr = picker.bufnr
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    picker:close()
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  if vim.api.nvim_buf_is_valid(delete_buf) then
    vim.api.nvim_buf_delete(delete_buf, { force = true })
  end
  if vim.api.nvim_buf_is_valid(keep_buf) then
    vim.api.nvim_buf_delete(keep_buf, { force = true })
  end
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker から分割・タブで開くキーマップ
----------------------------------------------------------------------
suite("picker.lua (分割・タブで開く)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_win_get_buf(orig_win)
  local orig_tab = vim.api.nvim_get_current_tabpage()
  local orig_win_count = #vim.api.nvim_list_wins()
  local orig_tab_count = #vim.api.nvim_list_tabpages()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 開く対象のバッファを用意する
  local target_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(target_buf, "open_target.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

  -- 追加したタブ・ウィンドウを閉じて元の状態に戻す
  local function reset_windows()
    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      if tab ~= orig_tab and vim.api.nvim_tabpage_is_valid(tab) then
        vim.api.nvim_set_current_tabpage(tab)
        vim.cmd("tabclose!")
      end
    end
    vim.api.nvim_set_current_tabpage(orig_tab)
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if win ~= orig_win and vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
    end
    vim.fn.win_gotoid(orig_win)
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_pre_winid = nil
  end

  -- キー操作を実行してピッカーを閉じ、対象バッファを現在のウィンドウに開く
  local function run_action(key)
    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    local picker_bufnr = picker.bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid), key .. " 用のピッカーが開く")

    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
        break
      end
    end
    assert_true(target_row ~= nil, key .. " 用の対象バッファが一覧に含まれる")
    if target_row then
      vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
    end

    -- バッファローカルのキーマップにコールバックが登録されている
    local map = vim.fn.maparg(key, "n", false, true)
    assert_true(type(map) == "table" and type(map.callback) == "function",
      key .. " のキーマップが登録されている")
    if type(map) == "table" and type(map.callback) == "function" then
      map.callback()
    end

    assert_true(not vim.api.nvim_win_is_valid(picker_winid), key .. " 実行後にピッカーが閉じる")
    assert_eq(vim.api.nvim_get_current_buf(), target_buf, key .. " 実行後に選択バッファがカレントになる")
    assert_eq(vim.fn.winbufnr(orig_win), orig_buf, key .. " 実行後も元のウィンドウのバッファは置き換わらない")
    if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
      vim.api.nvim_buf_delete(picker_bufnr, { force = true })
    end
  end

  -- s: 水平分割
  run_action("s")
  assert_eq(#vim.api.nvim_list_wins(), orig_win_count + 1, "s でウィンドウが1つ増える")
  local split_pos = vim.api.nvim_win_get_position(vim.api.nvim_get_current_win())
  local orig_pos = vim.api.nvim_win_get_position(orig_win)
  assert_eq(split_pos[2], orig_pos[2], "s は左右位置が揃う水平分割になる")
  reset_windows()

  -- v: 垂直分割
  run_action("v")
  assert_eq(#vim.api.nvim_list_wins(), orig_win_count + 1, "v でウィンドウが1つ増える")
  local vsplit_pos = vim.api.nvim_win_get_position(vim.api.nvim_get_current_win())
  local vsplit_orig_pos = vim.api.nvim_win_get_position(orig_win)
  assert_eq(vsplit_pos[1], vsplit_orig_pos[1], "v は上下位置が揃う垂直分割になる")
  reset_windows()

  -- t: 新しいタブ
  run_action("t")
  assert_eq(#vim.api.nvim_list_tabpages(), orig_tab_count + 1, "t でタブが1つ増える")
  assert_true(vim.api.nvim_get_current_tabpage() ~= orig_tab, "t で新しいタブがカレントになる")
  reset_windows()

  -- 後始末: 追加したタブ・ウィンドウ・バッファとグローバルを元に戻す
  reset_windows()
  vim.api.nvim_buf_delete(target_buf, { force = true })
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
end)

----------------------------------------------------------------------
-- Picker のカスタムキーマップと再設定
----------------------------------------------------------------------
suite("picker.lua (キーマップ再設定)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_win_get_buf(orig_win)
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 開く対象のバッファを用意する
  local target_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(target_buf, "custom_key_target.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

  -- 対象バッファを選択した状態でピッカーを開く
  local function open_at_target()
    local picker = Picker.new()
    picker:open()
    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
        break
      end
    end
    assert_true(target_row ~= nil, "対象バッファが一覧に含まれる")
    if target_row then
      vim.api.nvim_win_set_cursor(picker.winid, { target_row, 0 })
    end
    return picker
  end

  -- カスタムキーに変更するとそのキーだけが登録される
  config.setup({ keymaps = { split = "x", vsplit = "y", tab = "z" } })
  local picker = open_at_target()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  for _, key in ipairs({ "x", "y", "z" }) do
    local map = vim.fn.maparg(key, "n", false, true)
    assert_true(type(map) == "table" and type(map.callback) == "function",
      "カスタムキー " .. key .. " のコールバックが登録される")
  end
  for _, key in ipairs({ "s", "v", "t" }) do
    assert_eq(vim.fn.maparg(key, "n"), "", "デフォルトキー " .. key .. " は登録されない")
  end

  -- カスタムキーを実行すると分割で開き、元のウィンドウのバッファは変わらない
  local xmap = vim.fn.maparg("x", "n", false, true)
  if type(xmap) == "table" and type(xmap.callback) == "function" then
    xmap.callback()
  end
  assert_true(not vim.api.nvim_win_is_valid(picker_winid), "カスタムキー実行後にピッカーが閉じる")
  assert_eq(vim.api.nvim_get_current_buf(), target_buf, "カスタム split キーで選択バッファが開く")
  assert_eq(vim.fn.winbufnr(orig_win), orig_buf, "分割後も元のウィンドウのバッファは置き換わらない")

  -- 後始末: 追加されたウィンドウを閉じて元のウィンドウへ戻す (ピッカーバッファは再利用させる)
  local split_win = vim.api.nvim_get_current_win()
  if split_win ~= orig_win and vim.api.nvim_win_is_valid(split_win) then
    vim.api.nvim_win_close(split_win, true)
  end
  vim.fn.win_gotoid(orig_win)

  -- setup({}) でデフォルトに戻して同じピッカーバッファを開き直すと、古いカスタムキーが残らない
  config.setup({})
  picker = open_at_target()
  for _, key in ipairs({ "x", "y", "z" }) do
    assert_eq(vim.fn.maparg(key, "n"), "", "再設定後に旧カスタムキー " .. key .. " が残らない")
  end
  for _, key in ipairs({ "s", "v", "t" }) do
    local map = vim.fn.maparg(key, "n", false, true)
    assert_true(type(map) == "table" and type(map.callback) == "function",
      "再設定後にデフォルトキー " .. key .. " が再登録される")
  end

  -- 後始末: ピッカー・テスト用バッファ・設定・グローバルを元に戻す
  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  vim.api.nvim_buf_delete(target_buf, { force = true })
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker のキーマップヘルプ
----------------------------------------------------------------------
suite("picker.lua (キーマップヘルプ)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 表示対象のバッファを用意する
  local test_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(test_buf, "help_test_target.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = test_buf })

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  -- ヘルプ内容に設定中のキーがすべて含まれるか確認する
  local function assert_help_content(bufnr, prefix)
    local help_lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local content = table.concat(help_lines, "\n")
    local cfg = config.get()
    local close_keys = table.concat(cfg.keymaps.close, " / ")
    -- セクションヘッダは0列目、配下の行は2スペースインデント、キー行は単一スペース区切りで確認する
    assert_eq(help_lines[1], "Key maps:", prefix .. "の先頭が Key maps: ヘッダ")
    local expected_key_lines = {
      "  " .. cfg.keymaps.select .. " Switch to selected buffer",
      "  " .. cfg.keymaps.split .. " Open in horizontal split",
      "  " .. cfg.keymaps.vsplit .. " Open in vertical split",
      "  " .. cfg.keymaps.tab .. " Open in new tab",
      "  " .. cfg.keymaps.delete .. " Delete buffer",
      "  " .. cfg.keymaps.preview .. " Preview selected buffer",
      "  " .. cfg.keymaps.preview_focus .. " Toggle picker/preview focus",
      "  " .. cfg.keymaps.help .. " Show keymap help",
      "  " .. close_keys .. " Close picker",
    }
    for _, expected_line in ipairs(expected_key_lines) do
      local found = false
      for _, line in ipairs(help_lines) do
        if line == expected_line then
          found = true
        end
      end
      assert_true(found, prefix .. "にインデント付きキー行 " .. expected_line .. " が単一スペース区切りで含まれる")
    end
    -- バッファ状態のラベル行はあるが、説明単語は書かず実際のスタイルを extmark で付ける
    local styles_idx = nil
    for i, line in ipairs(help_lines) do
      if line == "Buffer styles:" then
        styles_idx = i
      end
    end
    assert_true(styles_idx ~= nil, prefix .. "に Buffer styles: の見出しが含まれる")
    if styles_idx then
      assert_true(styles_idx > 1 and help_lines[styles_idx - 1] == "",
        prefix .. "の Buffer styles: の直前に空行が1行入る")
      -- ヘッダは0列目、直後の各行とキー行は先頭に半角スペース2つが付く
      assert_true(help_lines[styles_idx]:sub(1, 1) ~= " ",
        prefix .. "の Buffer styles: ヘッダはインデントなし")
      assert_eq(help_lines[1]:sub(1, 1) ~= " ", true,
        prefix .. "の Key maps: ヘッダはインデントなし")
      for _, line in ipairs(help_lines) do
        if line ~= "" and line ~= "Key maps:" and line ~= "Buffer styles:" then
          assert_true(line:sub(1, 2) == "  ",
            prefix .. "の行 " .. line .. " が2スペースで始まる")
          assert_true(line:sub(1, 3) ~= "   ",
            prefix .. "の行 " .. line .. " のインデントが2スペースのみ")
        end
      end
      -- キー行は "  " .. key .. " " .. desc の形式 (列揃えなし) である
      local key_rows = 0
      for i = 2, styles_idx - 2 do
        local line = help_lines[i]
        assert_true(line:sub(1, 2) == "  ", prefix .. "のキー行が2スペースで始まる")
        local matched_key = false
        for _, entry in ipairs({
          cfg.keymaps.select .. " Switch to selected buffer",
          cfg.keymaps.split .. " Open in horizontal split",
          cfg.keymaps.vsplit .. " Open in vertical split",
          cfg.keymaps.tab .. " Open in new tab",
          cfg.keymaps.delete .. " Delete buffer",
          cfg.keymaps.preview .. " Preview selected buffer",
          cfg.keymaps.preview_focus .. " Toggle picker/preview focus",
          cfg.keymaps.help .. " Show keymap help",
          close_keys .. " Close picker",
        }) do
          if line == "  " .. entry then
            matched_key = true
          end
        end
        assert_true(matched_key, prefix .. "のキー行 " .. line .. " が形式に一致する")
        key_rows = key_rows + 1
      end
      assert_eq(key_rows, #expected_key_lines, prefix .. "のキー行数が一致する")
    end
    for _, forbidden in ipairs({
      "underlined", "yellow", "green", "muted/disabled color",
    }) do
      assert_true(content:find(forbidden, 1, true) == nil,
        prefix .. "に説明単語 " .. forbidden .. " は含まれない")
    end
    local help_ns = vim.api.nvim_create_namespace("bufctl_help")
    local help_marks = vim.api.nvim_buf_get_extmarks(bufnr, help_ns, 0, -1, { details = true })
    local function find_mark_at(row)
      local matched = nil
      for _, mark in ipairs(help_marks) do
        if mark[2] == row then
          matched = mark
        end
      end
      return matched
    end
    -- セクションヘッダ 2 箇所に BufCtlHelpHeader が付き Title にリンクされている
    for _, header in ipairs({ "Key maps:", "Buffer styles:" }) do
      local header_row = nil
      for i, line in ipairs(help_lines) do
        if line == header then
          header_row = i
        end
      end
      assert_true(header_row ~= nil, prefix .. "に " .. header .. " 行がある")
      if header_row then
        local mark = find_mark_at(header_row - 1)
        assert_true(mark ~= nil, prefix .. "の " .. header .. " に extmark が付く")
        if mark then
          assert_eq(mark[3], 0, prefix .. "の " .. header .. " extmark が先頭から始まる")
          assert_eq(mark[4].end_col, #header, prefix .. "の " .. header .. " extmark が行全体を覆う")
          assert_eq(mark[4].hl_group, "BufCtlHelpHeader",
            prefix .. "の " .. header .. " extmark の hl_group が一致する")
        end
      end
    end
    local header_hl = vim.api.nvim_get_hl(0, { name = "BufCtlHelpHeader" })
    if header_hl.link ~= nil then
      assert_eq(header_hl.link, "Title", prefix .. "のヘッダグループが Title にリンクする")
    else
      local title_hl = vim.api.nvim_get_hl(0, { name = "Title", link = false })
      assert_eq(header_hl.fg, title_hl.fg, prefix .. "のヘッダグループの fg が Title と一致する")
      assert_eq(header_hl.bold == true, title_hl.bold == true,
        prefix .. "のヘッダグループの bold が Title と一致する")
    end
    local expected_styles = {
      { label = "Current buffer", hl = "BufCtlNameNormalCurrent" },
      { label = "Modified buffer", hl = "BufCtlNameNormalModified" },
      { label = "Terminal buffer", hl = "BufCtlNameTerm" },
      { label = "No name buffer", hl = "BufCtlNameNoFile" },
    }
    for _, style in ipairs(expected_styles) do
      local label_row = nil
      for i, line in ipairs(help_lines) do
        if line == "  " .. style.label then
          label_row = i
        end
      end
      assert_true(label_row ~= nil,
        prefix .. "に2スペースインデントしたラベル行 " .. style.label .. " が含まれる")
      if label_row then
        local matched = find_mark_at(label_row - 1)
        assert_true(matched ~= nil, prefix .. "の " .. style.label .. " 行に extmark が付く")
        if matched then
          assert_eq(matched[3], 2,
            prefix .. "の " .. style.label .. " extmark の開始列が 2 (インデントを除く)")
          assert_eq(matched[4].end_col, 2 + #style.label,
            prefix .. "の " .. style.label .. " extmark はラベル文字列のみを覆う")
          assert_eq(matched[4].hl_group, style.hl,
            prefix .. "の " .. style.label .. " extmark の hl_group が一致する")
        end
      end
    end
    -- 既定のハイライト属性 (underlined / yellow / green / gray) が各ラベルに使われる
    local current_hl = vim.api.nvim_get_hl(0, { name = "BufCtlNameNormalCurrent" })
    assert_eq(current_hl.underline == true, true, prefix .. "の Current は下線属性")
    local modified_hl = vim.api.nvim_get_hl(0, { name = "BufCtlNameNormalModified" })
    assert_eq(modified_hl.fg, 0xf9e2af, prefix .. "の Modified は黄色 fg")
    local term_hl = vim.api.nvim_get_hl(0, { name = "BufCtlNameTerm" })
    assert_eq(term_hl.fg, 0xa6e3a1, prefix .. "の Terminal は緑 fg")
    local nofile_hl = vim.api.nvim_get_hl(0, { name = "BufCtlNameNoFile" })
    assert_eq(nofile_hl.fg, 0x6c7086, prefix .. "の No name はグレー fg")
  end

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid), "ヘルプテスト用ピッカーが開く")

  -- g? でヘルプが開き、グローバルにも状態が保存される
  assert_true(run_buf_map(picker_bufnr, "g?"), "g? のキーマップが登録されている")
  local help_winid = picker.help_winid
  local help_bufnr = picker.help_bufnr
  assert_true(help_winid ~= nil and vim.api.nvim_win_is_valid(help_winid), "g? でヘルプウィンドウが開く")
  assert_true(help_bufnr ~= nil and vim.api.nvim_buf_is_valid(help_bufnr), "ヘルプバッファが作成される")
  assert_eq(vim.g.bufctl_help_winid, help_winid, "ヘルプ winid がグローバルに保存される")
  assert_eq(vim.g.bufctl_help_bufnr, help_bufnr, "ヘルプ bufnr がグローバルに保存される")
  assert_eq(vim.api.nvim_get_current_win(), help_winid, "ヘルプ表示中はヘルプウィンドウがカレントになる")
  -- ヘルプウィンドウの幅は最長行の表示幅と一致する (余白なし・最低1セル)
  do
    local help_lines = vim.api.nvim_buf_get_lines(help_bufnr, 0, -1, false)
    -- strdisplaywidth が現在のウィンドウ状態に影響される場合があるため、幅計測時と同じ文脈で測る
    local current_win = vim.api.nvim_get_current_win()
    vim.api.nvim_set_current_win(picker_winid)
    local help_max = 0
    for _, line in ipairs(help_lines) do
      help_max = math.max(help_max, vim.fn.strdisplaywidth(line))
    end
    vim.api.nvim_set_current_win(current_win)
    local help_cfg = win_config(help_winid)
    assert_eq(help_cfg.width, math.max(1, help_max), "ヘルプウィンドウ幅が最長行の表示幅と一致する")
  end
  if help_bufnr and vim.api.nvim_buf_is_valid(help_bufnr) then
    assert_eq(vim.api.nvim_get_option_value("modifiable", { buf = help_bufnr }), false,
      "ヘルプバッファは modifiable=false")
    assert_eq(vim.api.nvim_get_option_value("readonly", { buf = help_bufnr }), true,
      "ヘルプバッファは readonly=true")
    assert_eq(vim.api.nvim_get_option_value("bufhidden", { buf = help_bufnr }), "wipe",
      "ヘルプバッファは bufhidden=wipe")
    assert_help_content(help_bufnr, "ヘルプ")
    -- プレビュー表示とフォーカス切り替えの説明が両方含まれる
    do
      local content = table.concat(vim.api.nvim_buf_get_lines(help_bufnr, 0, -1, false), "\n")
      assert_true(content:find("Preview selected buffer", 1, true) ~= nil,
        "ヘルプ内容にプレビュー表示の説明が含まれる")
      assert_true(content:find("Toggle picker/preview focus", 1, true) ~= nil,
        "ヘルプ内容にフォーカス切り替えの説明が含まれる")
    end
  end

  -- ヘルプウィンドウで q を実行すると閉じてピッカーへフォーカスが戻る
  assert_true(run_buf_map(help_bufnr, "q"), "ヘルプウィンドウに q のキーマップが登録されている")
  assert_true(help_winid == nil or not vim.api.nvim_win_is_valid(help_winid),
    "q でヘルプウィンドウが閉じる")
  assert_true(not vim.api.nvim_buf_is_valid(help_bufnr), "q でヘルプバッファも破棄される")
  assert_eq(vim.api.nvim_get_current_win(), picker_winid, "ヘルプを閉じるとピッカーへフォーカスが戻る")
  assert_eq(picker.help_winid, nil, "ヘルプを閉じると help_winid がクリアされる")
  assert_eq(vim.g.bufctl_help_winid, nil, "ヘルプを閉じるとグローバルの winid がクリアされる")
  assert_eq(vim.g.bufctl_help_bufnr, nil, "ヘルプを閉じるとグローバルの bufnr がクリアされる")
  -- ヘルプを閉じた後もピッカーのキーマップが有効なまま
  local split_map = vim.fn.maparg("s", "n", false, true)
  assert_true(type(split_map) == "table" and type(split_map.callback) == "function",
    "ヘルプを閉じた後もピッカーのキーマップが有効")

  -- ヘルプ表示中に g? を押すと閉じてピッカーへ戻る (トグル)
  assert_true(run_buf_map(picker_bufnr, "g?"), "再度 g? でヘルプが開く")
  local toggle_help_winid = picker.help_winid
  local toggle_help_bufnr = picker.help_bufnr
  assert_true(toggle_help_winid ~= nil and vim.api.nvim_win_is_valid(toggle_help_winid),
    "トグルテスト用ヘルプが開く")
  assert_true(run_buf_map(toggle_help_bufnr, "g?"), "ヘルプウィンドウに g? のキーマップが登録されている")
  assert_true(not vim.api.nvim_win_is_valid(toggle_help_winid), "ヘルプ表示中の g? でヘルプが閉じる")
  assert_eq(vim.api.nvim_get_current_win(), picker_winid, "g? でヘルプを閉じるとピッカーへ戻る")

  -- ヘルプ表示中に <Esc> で閉じる
  assert_true(run_buf_map(picker_bufnr, "g?"), "Esc テスト用に g? でヘルプが開く")
  local esc_help_winid = picker.help_winid
  local esc_help_bufnr = picker.help_bufnr
  assert_true(run_buf_map(esc_help_bufnr, "<Esc>"),
    "ヘルプウィンドウに <Esc> のキーマップが登録されている")
  assert_true(not vim.api.nvim_win_is_valid(esc_help_winid), "<Esc> でヘルプウィンドウが閉じる")
  assert_eq(vim.api.nvim_get_current_win(), picker_winid, "<Esc> でヘルプを閉じるとピッカーへ戻る")
  assert_true(not vim.api.nvim_buf_is_valid(esc_help_bufnr), "<Esc> でヘルプバッファも破棄される")

  -- ヘルプ表示中にピッカーを close するとヘルプも閉じる
  assert_true(run_buf_map(picker_bufnr, "g?"), "close テスト用に g? でヘルプが開く")
  local help_winid2 = picker.help_winid
  assert_true(help_winid2 ~= nil and vim.api.nvim_win_is_valid(help_winid2),
    "close テスト用ヘルプウィンドウが開く")
  picker:close()
  assert_true(help_winid2 == nil or not vim.api.nvim_win_is_valid(help_winid2),
    "ピッカーを close するとヘルプウィンドウも閉じる")
  assert_eq(vim.g.bufctl_help_winid, nil, "ピッカー close 後にグローバルの help winid がクリアされる")
  assert_true(picker_bufnr == nil or not vim.api.nvim_buf_is_valid(picker_bufnr)
    or not vim.api.nvim_win_is_valid(picker_winid), "ピッカーも閉じる")
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end

  -- カスタム keymaps.help でヘルプを開き、内容にも反映される
  config.setup({ keymaps = { help = "K" } })
  local picker_custom = Picker.new()
  picker_custom:open()
  local custom_winid = picker_custom.winid
  local custom_bufnr = picker_custom.bufnr
  assert_true(custom_winid ~= nil and vim.api.nvim_win_is_valid(custom_winid),
    "カスタムキー用ピッカーが開く")
  assert_eq(vim.fn.maparg("g?", "n"), "", "カスタム help 設定時はデフォルトの g? が登録されない")
  assert_true(run_buf_map(custom_bufnr, "K"), "カスタムキー K でヘルプが開く")
  local custom_help_bufnr = picker_custom.help_bufnr
  assert_true(custom_help_bufnr ~= nil and vim.api.nvim_buf_is_valid(custom_help_bufnr),
    "カスタムキーでヘルプバッファが作成される")
  assert_help_content(custom_help_bufnr, "カスタムキーのヘルプ")
  assert_true(run_buf_map(custom_help_bufnr, "K"), "ヘルプウィンドウでもカスタムキー K で閉じられる")
  assert_eq(vim.api.nvim_get_current_win(), custom_winid, "K で閉じるとカスタムピッカーへ戻る")
  picker_custom:close()
  if custom_bufnr and vim.api.nvim_buf_is_valid(custom_bufnr) then
    vim.api.nvim_buf_delete(custom_bufnr, { force = true })
  end

  -- ヘルプ表示中に新しい Picker を開いても孤児ヘルプが残らない
  config.setup({})
  local picker_orphan = Picker.new()
  picker_orphan:open()
  local orphan_winid = picker_orphan.winid
  local orphan_bufnr = picker_orphan.bufnr
  assert_true(run_buf_map(orphan_bufnr, "g?"), "孤児テスト用に g? でヘルプが開く")
  local orphan_help_winid = picker_orphan.help_winid
  local orphan_help_bufnr = picker_orphan.help_bufnr
  assert_eq(vim.api.nvim_get_current_win(), orphan_help_winid, "孤児テストではヘルプがカレント")
  local next_picker = Picker.new()
  assert_true(not vim.api.nvim_win_is_valid(orphan_help_winid),
    "新しい Picker 作成時にヘルプウィンドウが閉じられる")
  assert_true(not vim.api.nvim_buf_is_valid(orphan_help_bufnr),
    "新しい Picker 作成時にヘルプバッファも破棄される")
  assert_eq(vim.api.nvim_get_current_win(), orphan_winid,
    "新しい Picker 作成時にピッカーへフォーカスが戻る")
  assert_true(next_picker.pre_winid ~= orphan_help_winid,
    "新しい Picker の pre_winid にヘルプウィンドウを採用しない")
  assert_eq(vim.g.bufctl_help_winid, nil, "孤児ヘルプを閉じた後はグローバルがクリアされる")
  -- ピッカーがアクティブなので open() は既存のトグル動作で閉じる
  next_picker:open()
  assert_true(not vim.api.nvim_win_is_valid(orphan_winid),
    "ヘルプ表示中に新しい Picker を open() すると既存ピッカーがトグルで閉じる")
  if orphan_bufnr and vim.api.nvim_buf_is_valid(orphan_bufnr) then
    vim.api.nvim_buf_delete(orphan_bufnr, { force = true })
  end

  -- ヘルプウィンドウが外部操作で閉じられてもバッファが残らず、再度 g? で開ける
  local picker_ext = Picker.new()
  picker_ext:open()
  local ext_winid = picker_ext.winid
  local ext_bufnr = picker_ext.bufnr
  assert_true(ext_winid ~= nil and vim.api.nvim_win_is_valid(ext_winid),
    "外部クローズテスト用ピッカーが開く")
  assert_true(run_buf_map(ext_bufnr, "g?"), "外部クローズテスト用に g? でヘルプが開く")
  local ext_help_winid = picker_ext.help_winid
  local ext_help_bufnr = picker_ext.help_bufnr
  vim.api.nvim_win_close(ext_help_winid, true)
  assert_true(not vim.api.nvim_buf_is_valid(ext_help_bufnr),
    "外部操作でヘルプウィンドウを閉じると bufhidden=wipe でバッファも消える")
  vim.fn.win_gotoid(ext_winid)
  assert_true(run_buf_map(ext_bufnr, "g?"), "無効なヘルプ状態の後でも g? で再度ヘルプが開く")
  local ext_help_winid2 = picker_ext.help_winid
  assert_true(ext_help_winid2 ~= nil and vim.api.nvim_win_is_valid(ext_help_winid2),
    "無効なヘルプ状態を掃除して新しいヘルプウィンドウが開く")
  assert_true(ext_help_winid2 ~= ext_help_winid, "新しいヘルプウィンドウが作り直される")
  assert_eq(vim.g.bufctl_help_winid, ext_help_winid2, "新しいヘルプ winid がグローバルに保存される")
  picker_ext:close()
  assert_true(not vim.api.nvim_win_is_valid(ext_help_winid2),
    "ピッカー close で新しいヘルプも閉じる")
  if ext_bufnr and vim.api.nvim_buf_is_valid(ext_bufnr) then
    vim.api.nvim_buf_delete(ext_bufnr, { force = true })
  end

  -- カスタムハイライト設定がヘルプのバッファスタイルにも追従する
  config.setup({ highlights = { modified = { fg = '#ff0000' } } })
  local picker_hl = Picker.new()
  picker_hl:open()
  local hl_bufnr = picker_hl.bufnr
  assert_true(run_buf_map(hl_bufnr, "g?"), "カスタムハイライトテスト用に g? でヘルプが開く")
  local custom_hl_help_bufnr = picker_hl.help_bufnr
  assert_true(custom_hl_help_bufnr ~= nil and vim.api.nvim_buf_is_valid(custom_hl_help_bufnr),
    "カスタムハイライトテスト用のヘルプバッファが作成される")
  if custom_hl_help_bufnr and vim.api.nvim_buf_is_valid(custom_hl_help_bufnr) then
    local custom_lines = vim.api.nvim_buf_get_lines(custom_hl_help_bufnr, 0, -1, false)
    local modified_row = nil
    for i, line in ipairs(custom_lines) do
      if line == "  Modified buffer" then
        modified_row = i
      end
    end
    assert_true(modified_row ~= nil, "カスタムハイライト用ヘルプにも Modified buffer 行がある")
    local hl_ns = vim.api.nvim_create_namespace("bufctl_help")
    local custom_marks = vim.api.nvim_buf_get_extmarks(custom_hl_help_bufnr, hl_ns, 0, -1,
      { details = true })
    local modified_mark = nil
    for _, mark in ipairs(custom_marks) do
      if modified_row and mark[2] == modified_row - 1 then
        modified_mark = mark
      end
    end
    assert_true(modified_mark ~= nil, "カスタムハイライト用ヘルプの Modified buffer にも extmark が付く")
    if modified_mark then
      assert_eq(modified_mark[4].hl_group, "BufCtlNameNormalModified",
        "Modified buffer の extmark hl_group が一致する")
    end
    local custom_modified_hl = vim.api.nvim_get_hl(0, { name = "BufCtlNameNormalModified" })
    assert_eq(custom_modified_hl.fg, 0xff0000,
      "カスタム modified 色がヘルプの Modified buffer 表示に反映される")
  end
  picker_hl:close()
  if hl_bufnr and vim.api.nvim_buf_is_valid(hl_bufnr) then
    vim.api.nvim_buf_delete(hl_bufnr, { force = true })
  end
  config.setup({})

  -- 後始末: バッファ・設定・グローバルを元に戻す
  if vim.api.nvim_buf_is_valid(test_buf) then
    vim.api.nvim_buf_delete(test_buf, { force = true })
  end
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker のバッファプレビュー
----------------------------------------------------------------------
suite("picker.lua (バッファプレビュー)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil
  -- テスト前から存在するウィンドウ・バッファを記録し、後始末で差分だけ閉じる
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  local function run_tests()
  -- 余白検証を決定的にするためタブライン・ステータスラインを非表示にする
  vim.o.showtabline = 0
  vim.o.laststatus = 0

  -- プレビュー対象のバッファを用意する
  local buf_a = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_a, "preview_a.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_a })
  vim.api.nvim_buf_set_lines(buf_a, 0, -1, false, { "line_a_1", "line_a_2" })

  local buf_b = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_b, "preview_b.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_b })
  vim.api.nvim_buf_set_lines(buf_b, 0, -1, false, { "line_b_1", "line_b_2", "line_b_3" })

  local empty_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(empty_buf, "preview_empty.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = empty_buf })

  local unloaded_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(unloaded_buf, "preview_unloaded.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = unloaded_buf })
  vim.api.nvim_buf_set_lines(unloaded_buf, 0, -1, false, { "unloaded_line" })

  -- 端末バッファは term:// 名を持つ通常バッファで模擬する (実端末は起動しない)
  local term_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(term_buf, "term://bufctl-preview//7777:/bin/sh")
  vim.api.nvim_set_option_value("buflisted", true, { buf = term_buf })
  vim.api.nvim_buf_set_lines(term_buf, 0, -1, false, { "term_line" })

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  local function find_row(picker, bufnr)
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        return i
      end
    end
    return nil
  end

  local function preview_content(picker)
    if not (picker.preview_bufnr and vim.api.nvim_buf_is_valid(picker.preview_bufnr)) then
      return {}
    end
    return vim.api.nvim_buf_get_lines(picker.preview_bufnr, 0, -1, false)
  end

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "プレビューテスト用ピッカーが開く")

  local row_a = find_row(picker, buf_a)
  local row_b = find_row(picker, buf_b)
  local row_empty = find_row(picker, empty_buf)
  local row_unloaded = find_row(picker, unloaded_buf)
  local row_term = find_row(picker, term_buf)
  assert_true(row_a ~= nil and row_b ~= nil, "プレビュー対象バッファが一覧に含まれる")
  assert_true(row_empty ~= nil and row_unloaded ~= nil and row_term ~= nil,
    "空・未ロード・端末バッファが一覧に含まれる")

  if picker_winid and vim.api.nvim_win_is_valid(picker_winid) then
    -- A を選択して p でプレビューを開く
    if row_a then
      vim.api.nvim_win_set_cursor(picker_winid, { row_a, 0 })
    end
    assert_true(run_buf_map(picker_bufnr, "p"), "p のキーマップが登録されている")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "p でプレビューウィンドウが開く")
    assert_true(preview_bufnr ~= nil and vim.api.nvim_buf_is_valid(preview_bufnr),
      "プレビューバッファが作成される")
    assert_eq(vim.g.bufctl_preview_winid, preview_winid, "プレビュー winid がグローバルに保存される")
    assert_eq(vim.g.bufctl_preview_bufnr, preview_bufnr, "プレビュー bufnr がグローバルに保存される")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "p で開いた直後のフォーカスはピッカーのまま")
    if preview_winid and vim.api.nvim_win_is_valid(preview_winid) then
      local wcfg = win_config(preview_winid)
      assert_eq(wcfg.focusable, true, "プレビューウィンドウは focusable=true")
      assert_eq(wcfg.anchor, "NW", "プレビューウィンドウは anchor=NW で配置される")
      -- ピッカーとプレビューの外枠 (ボーダー含む) が重ならず隣接することを確認する
      local pcfg = win_config(picker_winid)
      local ppos = vim.api.nvim_win_get_position(picker_winid)
      local pv_pos = vim.api.nvim_win_get_position(preview_winid)
      -- rounded ボーダーは左右上下とも1セル
      local picker_left, picker_right = ppos[2], ppos[2] + pcfg.width + 2
      local preview_left, preview_right = pv_pos[2], pv_pos[2] + wcfg.width + 2
      assert_eq(preview_left, picker_right,
        "ピッカーが左側ならプレビュー外枠が隙間なく右隣に隣接する")
      assert_true(preview_left >= picker_right,
        "プレビュー外枠がピッカー外枠と重ならない")
      assert_eq(preview_right, vim.o.columns,
        "プレビューが画面右端まで残り幅いっぱいに広がる")
      -- 縦方向は内容が短くても利用可能領域いっぱいの高さを維持する
      assert_eq(pv_pos[1], 0, "showtabline=0 ではプレビュー外枠が画面の上端に密着する")
      assert_eq(wcfg.height + 2, vim.o.lines - vim.o.cmdheight,
        "laststatus=0 ではプレビュー外枠がコマンドライン直前まで広がる")
      assert_true(wcfg.height > #preview_content(picker),
        "内容行数より短くてもプレビューは利用可能領域いっぱいの高さになる")
    end
    if preview_bufnr and vim.api.nvim_buf_is_valid(preview_bufnr) then
      assert_eq(vim.api.nvim_get_option_value("modifiable", { buf = preview_bufnr }), false,
        "プレビューバッファは modifiable=false")
      assert_eq(vim.api.nvim_get_option_value("readonly", { buf = preview_bufnr }), true,
        "プレビューバッファは readonly=true")
      assert_eq(vim.api.nvim_get_option_value("bufhidden", { buf = preview_bufnr }), "wipe",
        "プレビューバッファは bufhidden=wipe")
      local lines = preview_content(picker)
      assert_eq(lines[1], "line_a_1", "プレビューに選択バッファの1行目が表示される")
      assert_eq(lines[2], "line_a_2", "プレビューに選択バッファの2行目が表示される")
      -- プレビューには表示トグルとフォーカス切り替えの両キーが登録される
      local preview_maps = {}
      for _, map in ipairs(vim.api.nvim_buf_get_keymap(preview_bufnr, "n")) do
        preview_maps[map.lhs] = map
      end
      assert_true(type(preview_maps["p"]) == "table"
        and type(preview_maps["p"].callback) == "function",
        "プレビューバッファに preview キー p が登録されている")
      assert_true(type(preview_maps["P"]) == "table"
        and type(preview_maps["P"].callback) == "function",
        "プレビューバッファに preview_focus キー P が登録されている")
    end

    -- P でピッカーとプレビューのフォーカスを切り替える
    assert_true(run_buf_map(picker_bufnr, "P"), "ピッカーで P のキーマップが登録されている")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "ピッカーで P を押すとプレビューへフォーカスが移る")
    assert_true(run_buf_map(preview_bufnr, "P"), "プレビューで P のキーマップが登録されている")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューで P を押すとピッカーへフォーカスが戻る")

    -- プレビューにフォーカスがある状態で p を押すと閉じてピッカーへ戻る
    assert_true(run_buf_map(picker_bufnr, "P"), "プレビュー側 p テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "プレビュー側 p テストではプレビューがカレント")
    assert_true(run_buf_map(preview_bufnr, "p"), "プレビューで p のキーマップが登録されている")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューで p を押すとプレビューウィンドウが閉じる")
    assert_true(not vim.api.nvim_buf_is_valid(preview_bufnr),
      "プレビューで p を押すとプレビューバッファも破棄される")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューで p を押すとピッカーへフォーカスが戻る")
    assert_eq(picker.preview_winid, nil, "プレビュー側 p で閉じた後は preview_winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_winid, nil, "プレビュー側 p で閉じた後はグローバルの preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil, "プレビュー側 p で閉じた後はグローバルの preview bufnr がクリアされる")
    -- 続く内容更新テスト用に p でプレビューを開き直す
    assert_true(run_buf_map(picker_bufnr, "p"), "内容更新テスト用に p でプレビューを開き直す")

    -- カーソルを別バッファ行に移動すると内容が更新される
    if row_b then
      vim.api.nvim_win_set_cursor(picker_winid, { row_b, 0 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
      local lines = preview_content(picker)
      assert_eq(lines[1], "line_b_1", "カーソル移動でプレビュー内容が選択バッファ B に更新される")
      assert_eq(lines[3], "line_b_3", "プレビューの末尾行も選択バッファ B の内容になる")
    end

    -- 空バッファではプレースホルダが表示される
    if row_empty then
      vim.api.nvim_win_set_cursor(picker_winid, { row_empty, 0 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
      local lines = preview_content(picker)
      assert_eq(lines[1], "(empty buffer)", "空バッファではプレースホルダが表示される")
    end

    -- 未ロードバッファではプレースホルダが表示される
    if row_unloaded then
      vim.cmd("bunload! " .. unloaded_buf)
      assert_eq(vim.api.nvim_buf_is_loaded(unloaded_buf), false, "未ロードバッファを用意できる")
      vim.api.nvim_win_set_cursor(picker_winid, { row_unloaded, 0 })
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
      local lines = preview_content(picker)
      assert_eq(lines[1], "(buffer not loaded)", "未ロードバッファではプレースホルダが表示される")
    end

    -- 端末バッファを模擬したバッファでもエラーにならず内容が表示される
    if row_term then
      local ok, err = pcall(function()
        vim.api.nvim_win_set_cursor(picker_winid, { row_term, 0 })
        vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
      end)
      assert_true(ok, "端末バッファを模擬したバッファでもプレビュー更新がエラーにならない"
        .. (ok and "" or (": " .. vim.inspect(err))))
      local lines = preview_content(picker)
      assert_eq(lines[1], "term_line", "端末バッファを模擬したバッファの内容がプレビューに表示される")
    end

    -- もう一度 p を押すとプレビューが閉じる
    if row_a then
      vim.api.nvim_win_set_cursor(picker_winid, { row_a, 0 })
    end
    local old_preview_winid = picker.preview_winid
    local old_preview_bufnr = picker.preview_bufnr
    assert_true(run_buf_map(picker_bufnr, "p"), "再度 p を実行できる")
    assert_true(old_preview_winid == nil or not vim.api.nvim_win_is_valid(old_preview_winid),
      "もう一度 p を押すとプレビューウィンドウが閉じる")
    assert_true(old_preview_bufnr == nil or not vim.api.nvim_buf_is_valid(old_preview_bufnr),
      "もう一度 p を押すとプレビューバッファも破棄される")
    assert_eq(picker.preview_winid, nil, "閉じた後は preview_winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_winid, nil, "閉じた後はグローバルの preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil, "閉じた後はグローバルの preview bufnr がクリアされる")

    -- プレビュー非表示時に P を押してもフォーカスはピッカーのままでエラーにならない
    local focus_ok, focus_err = pcall(function()
      run_buf_map(picker_bufnr, "P")
    end)
    assert_true(focus_ok, "プレビュー非表示時の P がエラーにならない"
      .. (focus_ok and "" or (": " .. vim.inspect(focus_err))))
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビュー非表示時に P を押してもフォーカスはピッカーのまま")
    assert_eq(picker.preview_winid, nil, "プレビュー非表示時に P を押しても preview_winid は nil のまま")

    -- 外部操作でプレビューウィンドウが閉じられても安全に扱える
    assert_true(run_buf_map(picker_bufnr, "p"), "外部クローズテスト用に p でプレビューを開く")
    local ext_preview_winid = picker.preview_winid
    local ext_preview_bufnr = picker.preview_bufnr
    assert_true(ext_preview_winid ~= nil and vim.api.nvim_win_is_valid(ext_preview_winid),
      "外部クローズテスト用プレビューが開く")
    vim.api.nvim_win_close(ext_preview_winid, true)
    assert_true(not vim.api.nvim_buf_is_valid(ext_preview_bufnr),
      "外部操作でプレビューウィンドウを閉じると bufhidden=wipe でバッファも消える")
    assert_true(run_buf_map(picker_bufnr, "p"), "無効なプレビュー状態の後でも p で再度開ける")
    local re_preview_winid = picker.preview_winid
    assert_true(re_preview_winid ~= nil and vim.api.nvim_win_is_valid(re_preview_winid),
      "無効なプレビュー状態を掃除して新しいプレビューウィンドウが開く")
    assert_true(re_preview_winid ~= ext_preview_winid, "新しいプレビューウィンドウが作り直される")
    assert_eq(vim.g.bufctl_preview_winid, re_preview_winid,
      "新しいプレビュー winid がグローバルに保存される")

    -- プレビューにフォーカスがある状態で閉じるとピッカーへフォーカスが戻る
    assert_true(run_buf_map(picker_bufnr, "P"), "フォーカス復帰テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), re_preview_winid,
      "フォーカス復帰テストではプレビューがカレント")
    picker:_close_preview()
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューにフォーカスがある状態で閉じるとピッカーへ戻る")
    assert_true(run_buf_map(picker_bufnr, "p"), "close テスト用に p でプレビューを開き直す")
    local close_preview_winid = picker.preview_winid

    -- プレビュー表示中に close() するとプレビューも閉じる
    picker:close()
    assert_true(close_preview_winid == nil or not vim.api.nvim_win_is_valid(close_preview_winid),
      "ピッカーを close するとプレビューウィンドウも閉じる")
    assert_eq(vim.g.bufctl_preview_winid, nil, "ピッカー close 後にグローバルの preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil, "ピッカー close 後にグローバルの preview bufnr がクリアされる")
  end
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end

  -- カスタム keymaps.preview の反映とヘルプ内容
  config.setup({ keymaps = { preview = "K" } })
  local picker_custom = Picker.new()
  picker_custom:open()
  local custom_winid = picker_custom.winid
  local custom_bufnr = picker_custom.bufnr
  assert_true(custom_winid ~= nil and vim.api.nvim_win_is_valid(custom_winid),
    "カスタム preview 用ピッカーが開く")
  assert_eq(vim.fn.maparg("p", "n"), "", "カスタム preview 設定時はデフォルトの p が登録されない")
  assert_true(vim.fn.maparg("P", "n") ~= "", "カスタム preview 設定時も preview_focus の P は登録される")
  local help_lines = picker_custom:_help_lines()
  local help_content = table.concat(help_lines, "\n")
  assert_eq(help_lines[1], "Key maps:", "_help_lines() の先頭が Key maps: ヘッダ")
  assert_true(help_content:find("  K Preview selected buffer", 1, true) ~= nil,
    "ヘルプ内容にカスタム preview キーの2スペースインデント付き単一スペース区切り行が含まれる")
  assert_true(help_content:find("Toggle picker/preview focus", 1, true) ~= nil,
    "ヘルプ内容にフォーカス切り替えの説明が含まれる")
  assert_true(help_content:find("Buffer styles:\n  Current buffer", 1, true) ~= nil,
    "ヘルプ内容に Buffer styles: ヘッダと2スペースインデントのラベルが含まれる")
  assert_true(run_buf_map(custom_bufnr, "K"), "カスタム preview キー K が登録されている")
  assert_true(picker_custom.preview_winid ~= nil
    and vim.api.nvim_win_is_valid(picker_custom.preview_winid),
    "カスタム preview キーでプレビューが開く")
  picker_custom:close()
  if custom_bufnr and vim.api.nvim_buf_is_valid(custom_bufnr) then
    vim.api.nvim_buf_delete(custom_bufnr, { force = true })
  end

  -- カスタム keymaps.preview_focus がピッカー・プレビュー双方に反映される
  config.setup({ keymaps = { preview_focus = "K" } })
  local picker_focus = Picker.new()
  picker_focus:open()
  local focus_winid = picker_focus.winid
  local focus_bufnr = picker_focus.bufnr
  assert_true(focus_winid ~= nil and vim.api.nvim_win_is_valid(focus_winid),
    "カスタム preview_focus 用ピッカーが開く")
  assert_eq(vim.fn.maparg("P", "n"), "",
    "カスタム preview_focus 設定時はデフォルトの P が登録されない")
  assert_true(run_buf_map(focus_bufnr, "p"), "カスタム preview_focus テスト用に p でプレビューを開く")
  local focus_preview_winid = picker_focus.preview_winid
  local focus_preview_bufnr = picker_focus.preview_bufnr
  assert_true(focus_preview_winid ~= nil and vim.api.nvim_win_is_valid(focus_preview_winid),
    "カスタム preview_focus テスト用プレビューが開く")

  -- バッファのノーマルマップを lhs -> map の表にする
  local function buf_normal_maps(bufnr)
    local maps = {}
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      maps[map.lhs] = map
    end
    return maps
  end

  local function has_callback(maps, lhs)
    return type(maps[lhs]) == "table" and type(maps[lhs].callback) == "function"
  end

  local focus_picker_maps = buf_normal_maps(focus_bufnr)
  local focus_preview_maps = buf_normal_maps(focus_preview_bufnr)
  assert_true(has_callback(focus_picker_maps, "K"), "ピッカーにカスタム preview_focus キー K が登録される")
  assert_true(has_callback(focus_preview_maps, "K"), "プレビューにカスタム preview_focus キー K が登録される")
  assert_eq(focus_picker_maps["P"], nil, "ピッカーにデフォルトの P は残らない")
  assert_eq(focus_preview_maps["P"], nil, "プレビューにデフォルトの P は残らない")

  -- カスタムキー K でピッカーとプレビューのフォーカスを切り替えられる
  assert_true(run_buf_map(focus_bufnr, "K"), "ピッカーで K を実行できる")
  assert_eq(vim.api.nvim_get_current_win(), focus_preview_winid,
    "ピッカーで K を押すとプレビューへフォーカスが移る")
  assert_true(run_buf_map(focus_preview_bufnr, "K"), "プレビューで K を実行できる")
  assert_eq(vim.api.nvim_get_current_win(), focus_winid,
    "プレビューで K を押すとピッカーへフォーカスが戻る")

  -- キー変更後の再設定で古いキーが残らない (プレビュー再描画時)
  config.setup({ keymaps = { preview_focus = "J" } })
  picker_focus:_render_preview(picker_focus.items[1])
  focus_preview_maps = buf_normal_maps(focus_preview_bufnr)
  assert_true(has_callback(focus_preview_maps, "J"),
    "キー変更後の再描画でプレビューに新しいキー J が登録される")
  assert_eq(focus_preview_maps["K"], nil, "キー変更後の再描画で古いキー K は残らない")

  -- キー変更後の再設定で古いキーが残らない (ピッカーとプレビューの再設定時)
  picker_focus:_setup_keymaps()
  focus_picker_maps = buf_normal_maps(focus_bufnr)
  focus_preview_maps = buf_normal_maps(focus_preview_bufnr)
  assert_true(has_callback(focus_picker_maps, "J"),
    "キー再設定でピッカーに新しいキー J が登録される")
  assert_eq(focus_picker_maps["K"], nil, "キー再設定でピッカーの古いキー K は残らない")
  assert_true(has_callback(focus_preview_maps, "J"),
    "キー再設定でプレビューにも新しいキー J が登録される")
  assert_eq(focus_preview_maps["K"], nil, "キー再設定でプレビューの古いキー K は残らない")

  picker_focus:close()
  if focus_bufnr and vim.api.nvim_buf_is_valid(focus_bufnr) then
    vim.api.nvim_buf_delete(focus_bufnr, { force = true })
  end

  end

  local ok, err = pcall(run_tests)

  -- 後始末: ウィンドウを閉じてからテスト用バッファ・設定・グローバルを元に戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  config.setup({})
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビューのスクロール
----------------------------------------------------------------------
suite("picker.lua (プレビューのスクロール)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・画面設定を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil
  -- テスト前から存在するウィンドウ・バッファを記録し、後始末で差分だけ閉じる
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  local function run_tests()
  -- 画面サイズを固定してプレビューの表示範囲を検証しやすくする
  vim.o.columns = 80
  vim.o.lines = 24
  vim.o.showtabline = 0
  vim.o.laststatus = 0

  -- 画面高さより多い行数 (100行) のバッファを用意する
  local long_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(long_buf, "preview_scroll_long.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = long_buf })
  local long_lines = {}
  for i = 1, 100 do
    long_lines[i] = string.format("scroll_line_%03d", i)
  end
  vim.api.nvim_buf_set_lines(long_buf, 0, -1, false, long_lines)

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  local function find_row(picker, bufnr)
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        return i
      end
    end
    return nil
  end

  local function preview_view(winid)
    return vim.api.nvim_win_call(winid, function()
      return vim.fn.winsaveview()
    end)
  end

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "スクロールテスト用ピッカーが開く")

  local long_row = find_row(picker, long_buf)
  assert_true(long_row ~= nil, "長いバッファが一覧に含まれる")

  if long_row then
    vim.api.nvim_win_set_cursor(picker_winid, { long_row, 0 })
    assert_true(run_buf_map(picker_bufnr, "p"), "p のキーマップが登録されている")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "長いバッファのプレビューウィンドウが開く")
    assert_true(preview_bufnr ~= nil and vim.api.nvim_buf_is_valid(preview_bufnr),
      "長いバッファのプレビューバッファが作成される")

    -- プレビューの高さより多くの行がすべて読み込まれている
    local preview_lines_all = vim.api.nvim_buf_get_lines(preview_bufnr, 0, -1, false)
    local preview_height = win_config(preview_winid).height
    assert_true(preview_height < 100, "プレビューウィンドウの高さは100行より小さい")
    assert_eq(#preview_lines_all, 100, "プレビューには対象バッファの全100行が読み込まれる")
    assert_eq(preview_lines_all[1], "scroll_line_001", "プレビューの1行目が対象バッファの1行目と一致する")
    assert_eq(preview_lines_all[100], "scroll_line_100", "プレビューの最終行が対象バッファの最終行と一致する")

    -- P でプレビューへフォーカスし、G で末尾までスクロールできる
    assert_true(run_buf_map(picker_bufnr, "P"), "ピッカーで P を実行できる")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "P でプレビューへフォーカスが移る")
    local first_view = preview_view(preview_winid)
    assert_eq(first_view.topline, 1, "フォーカス直後のプレビューは先頭から表示される")
    vim.cmd("normal! G")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 100,
      "プレビューで G を押すと最終行へ移動する")
    local last_view = preview_view(preview_winid)
    assert_true(last_view.topline > first_view.topline,
      "プレビューで G を押すとウィンドウの表示範囲が末尾へ動く")
    vim.cmd("normal! gg")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 1,
      "プレビューで gg を押すと先頭行へ戻る")
    local top_view = preview_view(preview_winid)
    assert_eq(top_view.topline, 1, "プレビューで gg を押すと表示範囲が先頭へ戻る")

    -- プレビューを再描画してもエラーにならず、全行とスクロール可能な状態を維持する
    local redraw_winid = picker.preview_winid
    local redraw_ok, redraw_err = pcall(function()
      picker:_render_preview(picker.items[long_row])
    end)
    assert_true(redraw_ok, "プレビューの再描画がエラーにならない"
      .. (redraw_ok and "" or (": " .. vim.inspect(redraw_err))))
    assert_eq(#vim.api.nvim_buf_get_lines(picker.preview_bufnr, 0, -1, false), 100,
      "再描画後もプレビューに全100行が読み込まれている")
    assert_true(redraw_winid ~= nil and vim.api.nvim_win_is_valid(redraw_winid),
      "再描画後もプレビューウィンドウが開いたまま")
  end

  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  end

  local ok, err = pcall(run_tests)

  -- 後始末: 追加されたウィンドウ・バッファを閉じて設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  config.setup({})
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビューを閉じるキー
----------------------------------------------------------------------
suite("picker.lua (プレビューを閉じるキー)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・画面設定を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil
  -- テスト前から存在するウィンドウ・バッファを記録し、後始末で差分だけ閉じる
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  local function run_tests()
  vim.o.showtabline = 0
  vim.o.laststatus = 0

  -- プレビュー対象のバッファを用意する
  local target_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(target_buf, "preview_close_target.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })
  vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "close_1", "close_2", "close_3" })

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  -- 指定バッファのノーマルマップを lhs -> map の表にする
  local function buf_normal_maps(bufnr)
    local maps = {}
    if not (bufnr and vim.api.nvim_buf_is_valid(bufnr)) then
      return maps
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      maps[map.lhs] = map
    end
    return maps
  end

  local function has_callback(maps, lhs)
    return type(maps[lhs]) == "table" and type(maps[lhs].callback) == "function"
  end

  local function find_row(picker, bufnr)
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        return i
      end
    end
    return nil
  end

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "プレビュー閉じるキーテスト用ピッカーが開く")

  local target_row = find_row(picker, target_buf)
  assert_true(target_row ~= nil, "閉じるキーテストの対象バッファが一覧に含まれる")

  if target_row then
    vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
    assert_true(run_buf_map(picker_bufnr, "p"), "p のキーマップが登録されている")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "閉じるキーテスト用プレビューウィンドウが開く")
    assert_true(preview_bufnr ~= nil and vim.api.nvim_buf_is_valid(preview_bufnr),
      "閉じるキーテスト用プレビューバッファが作成される")

    -- プレビューのキーマップに p / P / 閉じるキー (q, <Esc>) が登録される
    local maps = buf_normal_maps(preview_bufnr)
    assert_true(has_callback(maps, "p"), "プレビューに preview キー p が登録されている")
    assert_true(has_callback(maps, "P"), "プレビューに preview_focus キー P が登録されている")
    assert_true(has_callback(maps, "q"), "プレビューに close キー q が登録されている")
    assert_true(has_callback(maps, "<Esc>"), "プレビューに close キー <Esc> が登録されている")

    -- プレビューにフォーカス中に q を押すとプレビューだけ閉じてピッカーへ戻る
    local items_before = #picker.items
    assert_true(run_buf_map(picker_bufnr, "P"), "q テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "q テストではプレビューがカレント")
    assert_true(run_buf_map(preview_bufnr, "q"), "プレビューで q のキーマップを実行できる")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューで q を押すとプレビューウィンドウだけが閉じる")
    assert_true(not vim.api.nvim_buf_is_valid(preview_bufnr),
      "プレビューで q を押すとプレビューバッファも破棄される")
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "プレビューで q を押してもピッカーは開いたまま")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューで q を押すとピッカーへフォーカスが戻る")
    assert_eq(picker.preview_winid, nil, "q で閉じた後は preview_winid がクリアされる")
    assert_eq(picker.preview_bufnr, nil, "q で閉じた後は preview_bufnr がクリアされる")
    assert_eq(vim.g.bufctl_preview_winid, nil, "q で閉じた後はグローバルの preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil, "q で閉じた後はグローバルの preview bufnr がクリアされる")
    assert_eq(#picker.items, items_before, "q で閉じてもピッカーの一覧は変わらない")
    assert_true(vim.api.nvim_buf_is_valid(target_buf), "q で閉じても対象バッファは削除されない")

    -- 閉じた後も p で再びプレビューを開ける
    assert_true(run_buf_map(picker_bufnr, "p"), "q で閉じた後も p でプレビューを開き直せる")
    local reopened_winid = picker.preview_winid
    local reopened_bufnr = picker.preview_bufnr
    assert_true(reopened_winid ~= nil and vim.api.nvim_win_is_valid(reopened_winid),
      "再度 p でプレビューウィンドウが開く")
    assert_true(reopened_bufnr ~= nil and vim.api.nvim_buf_is_valid(reopened_bufnr),
      "再度 p でプレビューバッファが作成される")

    -- <Esc> でもプレビューだけ閉じてピッカーへ戻る
    assert_true(run_buf_map(picker_bufnr, "P"), "<Esc> テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), reopened_winid,
      "<Esc> テストではプレビューがカレント")
    assert_true(run_buf_map(reopened_bufnr, "<Esc>"), "プレビューで <Esc> を実行できる")
    assert_true(not vim.api.nvim_win_is_valid(reopened_winid),
      "プレビューで <Esc> を押すとプレビューウィンドウが閉じる")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューで <Esc> を押すとピッカーへフォーカスが戻る")

    -- カスタム keymaps.close の反映と古いキー削除・ftplugin マップ保持
    assert_true(run_buf_map(picker_bufnr, "p"), "カスタム close テスト用に p でプレビューを開く")
    local custom_winid = picker.preview_winid
    local custom_bufnr = picker.preview_bufnr
    assert_true(custom_winid ~= nil and vim.api.nvim_win_is_valid(custom_winid),
      "カスタム close テスト用プレビューが開く")
    -- ftplugin を模擬したバッファローカルマップを追加する
    vim.api.nvim_buf_set_keymap(custom_bufnr, "n", "Y", "", {
      noremap = true,
      callback = function() end,
    })
    config.setup({ keymaps = { close = { "Z" } } })
    picker:_setup_keymaps()
    maps = buf_normal_maps(custom_bufnr)
    assert_true(has_callback(maps, "Z"), "カスタム close キー Z がプレビューに登録される")
    assert_eq(maps["q"], nil, "close 変更後のプレビューに古い q は残らない")
    assert_eq(maps["<Esc>"], nil, "close 変更後のプレビューに古い <Esc> は残らない")
    assert_true(has_callback(maps, "Y"), "close 変更後も ftplugin のバッファローカルマップ Y が残る")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "キー再設定でフォーカスはピッカーのまま")
    -- カスタム close キー Z でもプレビューだけ閉じてピッカーへ戻る
    assert_true(run_buf_map(picker_bufnr, "P"), "カスタム close テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), custom_winid,
      "カスタム close テストではプレビューがカレント")
    assert_true(run_buf_map(custom_bufnr, "Z"), "プレビューでカスタム close キー Z を実行できる")
    assert_true(not vim.api.nvim_win_is_valid(custom_winid),
      "プレビューでカスタム close キー Z を押すとプレビューウィンドウが閉じる")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューでカスタム close キー Z を押すとピッカーへフォーカスが戻る")
  end

  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  end

  local ok, err = pcall(run_tests)

  -- 後始末: 追加されたウィンドウ・バッファを閉じて設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  config.setup({})
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビュー再描画と ftplugin のキーマップ上書き
----------------------------------------------------------------------
suite("picker.lua (プレビューの再描画と ftplugin)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・画面設定を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil
  -- テスト前から存在するウィンドウ・バッファを記録し、後始末で差分だけ閉じる
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end
  -- テスト用に作成する FileType autocmd のグループ (後始末で必ず削除する)
  local ft_group = nil

  local function run_tests()
  -- 画面サイズを固定してプレビューの表示範囲を検証しやすくする
  vim.o.columns = 80
  vim.o.lines = 24
  vim.o.showtabline = 0
  vim.o.laststatus = 0

  -- 長いバッファを2つと、filetype 付きのバッファを用意する
  local buf_a = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_a, "preview_redraw_a.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_a })
  local lines_a = {}
  for i = 1, 100 do
    lines_a[i] = string.format("a_line_%03d", i)
  end
  vim.api.nvim_buf_set_lines(buf_a, 0, -1, false, lines_a)

  local buf_b = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_b, "preview_redraw_b.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_b })
  local lines_b = {}
  for i = 1, 100 do
    lines_b[i] = string.format("b_line_%03d", i)
  end
  vim.api.nvim_buf_set_lines(buf_b, 0, -1, false, lines_b)

  local buf_ft = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf_ft, "preview_redraw_ft.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = buf_ft })
  vim.api.nvim_buf_set_lines(buf_ft, 0, -1, false, { "ft_line_1", "ft_line_2", "ft_line_3" })
  vim.api.nvim_set_option_value("filetype", "bufctlpreviewft", { buf = buf_ft })

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  -- 指定バッファのノーマルマップを lhs -> map の表にする
  local function buf_normal_maps(bufnr)
    local maps = {}
    if not (bufnr and vim.api.nvim_buf_is_valid(bufnr)) then
      return maps
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      maps[map.lhs] = map
    end
    return maps
  end

  local function has_callback(maps, lhs)
    return type(maps[lhs]) == "table" and type(maps[lhs].callback) == "function"
  end

  local function find_row(picker, bufnr)
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        return i
      end
    end
    return nil
  end

  local function preview_view(winid)
    return vim.api.nvim_win_call(winid, function()
      return vim.fn.winsaveview()
    end)
  end

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "再描画テスト用ピッカーが開く")

  local row_a = find_row(picker, buf_a)
  local row_b = find_row(picker, buf_b)
  local row_ft = find_row(picker, buf_ft)
  assert_true(row_a ~= nil and row_b ~= nil and row_ft ~= nil,
    "再描画テスト用の対象バッファが一覧に含まれる")

  if row_a and row_b and row_ft then
    -- 長いバッファ A のプレビューを開く
    vim.api.nvim_win_set_cursor(picker_winid, { row_a, 0 })
    assert_true(run_buf_map(picker_bufnr, "p"), "再描画テスト用に p でプレビューを開ける")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "長いバッファ A のプレビューウィンドウが開く")

    -- 同じ対象バッファの再描画では内容を再書き込みせず、ビューを維持する
    assert_true(run_buf_map(picker_bufnr, "P"), "A のビュー検証用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "A のビュー検証ではプレビューがカレント")
    vim.cmd("normal! 60G")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 60,
      "A のプレビューで 60 行目へ移動できる")
    local view_a = preview_view(preview_winid)
    assert_true(view_a.topline > 1, "A のプレビューで表示範囲がスクロールしている")
    local preview_tick_before = vim.api.nvim_buf_get_changedtick(preview_bufnr)
    picker:_render_preview(picker.items[row_a])
    assert_eq(vim.api.nvim_buf_get_changedtick(preview_bufnr), preview_tick_before,
      "同一対象バッファの再描画ではプレビュー内容を再書き込みしない")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 60,
      "同一対象バッファの再描画ではカーソル位置を維持する")
    assert_eq(preview_view(preview_winid).topline, view_a.topline,
      "同一対象バッファの再描画ではスクロール位置を維持する")

    -- ピッカーへ戻り、別バッファ B へ選択を移すと先頭から表示される
    assert_true(run_buf_map(preview_bufnr, "P"), "B へ切り替えるため P でピッカーへ戻る")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "P でピッカーへ戻る")
    vim.api.nvim_win_set_cursor(picker_winid, { row_b, 0 })
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
    local preview_lines_b = vim.api.nvim_buf_get_lines(preview_bufnr, 0, -1, false)
    assert_eq(preview_lines_b[1], "b_line_001",
      "対象バッファを B に変えるとプレビュー内容が B に update される")
    assert_eq(preview_lines_b[100], "b_line_100",
      "対象バッファを B に変えても全100行が読み込まれる")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 1,
      "対象バッファを変えるとプレビューのカーソルが先頭行へ戻る")
    assert_eq(preview_view(preview_winid).topline, 1,
      "対象バッファを変えるとプレビューのスクロールが先頭へ戻る")

    -- 同じ対象バッファ B の内容が変わった場合は再読み込みし、ビューを維持する
    assert_true(run_buf_map(picker_bufnr, "P"), "B の内容変更検証用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "B の内容変更検証ではプレビューがカレント")
    vim.cmd("normal! 50G")
    local view_b = preview_view(preview_winid)
    assert_true(view_b.topline > 1, "B のプレビューで表示範囲がスクロールしている")
    local preview_tick_b = vim.api.nvim_buf_get_changedtick(preview_bufnr)
    vim.api.nvim_buf_set_lines(buf_b, 0, 1, false, { "b_line_001_changed" })
    picker:_render_preview(picker.items[row_b])
    assert_eq(vim.api.nvim_buf_get_lines(preview_bufnr, 0, 1, false)[1], "b_line_001_changed",
      "対象バッファの内容が変わるとプレビューが再読み込みされる")
    assert_true(vim.api.nvim_buf_get_changedtick(preview_bufnr) > preview_tick_b,
      "対象バッファの内容変更時はプレビュー内容が再書き込みされる")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 50,
      "同一対象バッファの内容変更時はカーソル位置を維持する")
    assert_eq(preview_view(preview_winid).topline, view_b.topline,
      "同一対象バッファの内容変更時はスクロール位置を維持する")

    -- FileType autocmd でプレビューと同じキーを上書きする ftplugin を模擬する
    local ft_p_called = false
    local ft_q_called = false
    local ft_focus_called = false
    ft_group = vim.api.nvim_create_augroup("bufctl_test_preview_ftplugin", { clear = true })
    vim.api.nvim_create_autocmd("FileType", {
      group = ft_group,
      pattern = "bufctlpreviewft",
      callback = function(args)
        if not vim.api.nvim_buf_is_valid(args.buf) then
          return
        end
        vim.api.nvim_buf_set_keymap(args.buf, "n", "p", "", {
          noremap = true,
          callback = function() ft_p_called = true end,
        })
        vim.api.nvim_buf_set_keymap(args.buf, "n", "P", "", {
          noremap = true,
          callback = function() ft_focus_called = true end,
        })
        vim.api.nvim_buf_set_keymap(args.buf, "n", "q", "", {
          noremap = true,
          callback = function() ft_q_called = true end,
        })
        vim.api.nvim_buf_set_keymap(args.buf, "n", "X", "", {
          noremap = true,
          callback = function() end,
        })
      end,
    })

    -- B のプレビューからピッカーへ戻り、filetype 付きバッファ FT を選択する
    assert_true(run_buf_map(preview_bufnr, "P"), "FT へ切り替えるため P でピッカーへ戻る")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "FT へ切り替える前にピッカーがカレント")
    vim.api.nvim_win_set_cursor(picker_winid, { row_ft, 0 })
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
    local ft_preview_winid = picker.preview_winid
    local ft_preview_bufnr = picker.preview_bufnr
    assert_true(ft_preview_winid ~= nil and vim.api.nvim_win_is_valid(ft_preview_winid),
      "FT のプレビューウィンドウが開く")
    assert_eq(vim.api.nvim_buf_get_lines(ft_preview_bufnr, 0, 1, false)[1], "ft_line_1",
      "FT の内容がプレビューに表示される")

    -- 初期表示直後: ftplugin の非衝突マップは残り、プラグインの p/P/q が優先される
    local ft_maps = buf_normal_maps(ft_preview_bufnr)
    assert_true(has_callback(ft_maps, "X"), "初期表示後も ftplugin の非衝突マップ X が残る")
    assert_true(has_callback(ft_maps, "p"), "初期表示後も preview キー p が登録されている")
    assert_true(has_callback(ft_maps, "P"), "初期表示後も preview_focus キー P が登録されている")
    assert_true(has_callback(ft_maps, "q"), "初期表示後も close キー q が登録されている")
    assert_true(has_callback(ft_maps, "<Esc>"), "初期表示後も close キー <Esc> が登録されている")
    -- P がプラグイン側のコールバックならフォーカスがプレビューへ移る
    assert_true(run_buf_map(ft_preview_bufnr, "P"), "FT のプレビューで P のマップを実行できる")
    assert_eq(vim.api.nvim_get_current_win(), ft_preview_winid,
      "ftplugin が P を上書きしてもプラグイン側のコールバックが有効")
    assert_eq(ft_focus_called, false,
      "ftplugin の P コールバックは実行されない")
    -- p がプラグイン側のコールバックならプレビューが閉じてピッカーへ戻る
    assert_true(run_buf_map(ft_preview_bufnr, "p"), "FT のプレビューで p のマップを実行できる")
    assert_true(not vim.api.nvim_win_is_valid(ft_preview_winid),
      "ftplugin が p を上書きしてもプラグイン側のコールバックでプレビューが閉じる")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "p で閉じるとピッカーへフォーカスが戻る")
    assert_eq(ft_p_called, false, "ftplugin の p コールバックは実行されない")

    -- 再度 FT のプレビューを開き、再描画 (filetype 再設定) 後もプラグインが優先される
    vim.api.nvim_win_set_cursor(picker_winid, { row_ft, 0 })
    assert_true(run_buf_map(picker_bufnr, "p"), "再描画検証用に p で FT のプレビューを開き直す")
    local ft2_winid = picker.preview_winid
    local ft2_bufnr = picker.preview_bufnr
    assert_true(ft2_winid ~= nil and vim.api.nvim_win_is_valid(ft2_winid),
      "再描画検証用の FT プレビューウィンドウが開く")
    -- 描画後に ftplugin が再度キーを上書きした状況を作る
    vim.api.nvim_exec_autocmds("FileType", { buffer = ft2_bufnr })
    picker:_render_preview(picker.items[row_ft])
    local ft2_maps = buf_normal_maps(ft2_bufnr)
    assert_true(has_callback(ft2_maps, "X"), "再描画後も ftplugin の非衝突マップ X が残る")
    assert_true(has_callback(ft2_maps, "q"), "再描画後も close キー q が登録されている")
    assert_true(has_callback(ft2_maps, "p"), "再描画後も preview キー p が登録されている")
    assert_true(has_callback(ft2_maps, "P"), "再描画後も preview_focus キー P が登録されている")
    assert_true(has_callback(ft2_maps, "<Esc>"), "再描画後も close キー <Esc> が登録されている")
    assert_true(run_buf_map(picker_bufnr, "P"), "再描画後の q 検証用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), ft2_winid,
      "再描画後の q 検証ではプレビューがカレント")
    assert_true(run_buf_map(ft2_bufnr, "q"), "再描画後のプレビューで q のマップを実行できる")
    assert_true(not vim.api.nvim_win_is_valid(ft2_winid),
      "再描画後に ftplugin が q を上書きしてもプラグイン側のコールバックで閉じる")
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "q で閉じてもピッカーは開いたまま")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "q で閉じるとピッカーへフォーカスが戻る")
    assert_eq(ft_q_called, false, "ftplugin の q コールバックは実行されない")
  end

  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  end

  local ok, err = pcall(run_tests)

  -- 後始末: 追加された autocmd・ウィンドウ・バッファを閉じて設定・グローバルを戻す
  if ft_group then
    pcall(vim.api.nvim_del_augroup_by_id, ft_group)
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  config.setup({})
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビュー再表示での状態維持
----------------------------------------------------------------------
suite("picker.lua (プレビューの再表示)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・画面設定を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil
  -- テスト前から存在するウィンドウ・バッファを記録し、後始末で差分だけ閉じる
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  local function run_tests()
  -- 画面サイズを固定してプレビューの表示範囲を検証しやすくする
  vim.o.columns = 80
  vim.o.lines = 24
  vim.o.showtabline = 0
  vim.o.laststatus = 0

  -- 画面高さより多い行数 (100行) のバッファを用意する
  local long_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(long_buf, "preview_restore_long.lua")
  vim.api.nvim_set_option_value("buflisted", true, { buf = long_buf })
  local long_lines = {}
  for i = 1, 100 do
    long_lines[i] = string.format("restore_line_%03d", i)
  end
  vim.api.nvim_buf_set_lines(long_buf, 0, -1, false, long_lines)

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  local function find_row(picker, bufnr)
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        return i
      end
    end
    return nil
  end

  local function preview_view(winid)
    return vim.api.nvim_win_call(winid, function()
      return vim.fn.winsaveview()
    end)
  end

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "再表示テスト用ピッカーが開く")

  local long_row = find_row(picker, long_buf)
  assert_true(long_row ~= nil, "再表示テスト用の長いバッファが一覧に含まれる")

  if long_row then
    vim.api.nvim_win_set_cursor(picker_winid, { long_row, 0 })
    assert_true(run_buf_map(picker_bufnr, "p"), "再表示テスト用に p でプレビューを開ける")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "再表示テスト用のプレビューウィンドウが開く")
    assert_eq(vim.g.bufctl_preview_target_bufnr, long_buf,
      "プレビュー描画後に対象バッファがグローバルへ保存される")

    -- P でプレビューへフォーカスして中盤までスクロールする
    assert_true(run_buf_map(picker_bufnr, "P"), "再表示テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "再表示テストではプレビューがカレント")
    vim.cmd("normal! 60G")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 60,
      "再表示テスト前のプレビューで 60 行目へ移動できる")
    local saved_view = preview_view(preview_winid)
    assert_true(saved_view.topline > 1,
      "再表示テスト前のプレビューで表示範囲がスクロールしている")
    local saved_tick = vim.api.nvim_buf_get_changedtick(preview_bufnr)
    assert_eq(vim.g.bufctl_preview_target_tick, saved_tick,
      "プレビュー描画後に changedtick がグローバルへ保存される")

    -- 通常ウィンドウへフォーカスを移してピッカーを非アクティブにする
    vim.fn.win_gotoid(orig_win)
    assert_eq(vim.api.nvim_get_current_win(), orig_win,
      "通常ウィンドウへフォーカスを移せる")

    -- 新しい Picker インスタンスで既存ピッカーを再表示する
    local picker2 = Picker.new()
    assert_eq(picker2.preview_target_bufnr, long_buf,
      "Picker.new() が対象バッファをグローバルから引き継ぐ")
    assert_eq(picker2.preview_target_tick, saved_tick,
      "Picker.new() が changedtick をグローバルから引き継ぐ")
    picker2:open()
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "再表示で既存ピッカーへフォーカスが戻る")
    assert_eq(picker2.preview_winid, preview_winid,
      "再表示後も同じプレビューウィンドウが使われる")
    assert_eq(picker2.preview_bufnr, preview_bufnr,
      "再表示後も同じプレビューバッファが使われる")
    assert_eq(vim.api.nvim_buf_get_changedtick(preview_bufnr), saved_tick,
      "再表示時に同じ対象ならプレビュー内容を再書き込みしない")
    assert_eq(vim.api.nvim_win_get_cursor(preview_winid)[1], 60,
      "再表示後もプレビューのカーソル位置が維持される")
    assert_eq(preview_view(preview_winid).topline, saved_view.topline,
      "再表示後もプレビューのスクロール位置が維持される")
    assert_eq(vim.api.nvim_buf_get_lines(preview_bufnr, 0, 1, false)[1], "restore_line_001",
      "再表示後もプレビューの内容が維持される")
    assert_eq(#vim.api.nvim_buf_get_lines(preview_bufnr, 0, -1, false), 100,
      "再表示後もプレビューに全100行が残っている")

    -- 閉じると対象バッファ・changedtick のグローバルもクリアされる
    picker2:close()
    assert_eq(vim.g.bufctl_preview_target_bufnr, nil,
      "close() 後に対象バッファのグローバルがクリアされる")
    assert_eq(vim.g.bufctl_preview_target_tick, nil,
      "close() 後に changedtick のグローバルがクリアされる")
  end

  picker:close()
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  end

  local ok, err = pcall(run_tests)

  -- 後始末: 追加されたウィンドウ・バッファを閉じて設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  config.setup({})
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビュー削除後追従
----------------------------------------------------------------------
suite("picker.lua (プレビューの削除後追従)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_win_get_buf(orig_win)
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil

  -- 他のバッファの listed 状態を保存して一時的に非表示にする
  local saved_listed = {}
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(bufnr) then
      saved_listed[bufnr] = vim.api.nvim_get_option_value("buflisted", { buf = bufnr })
      vim.api.nvim_set_option_value("buflisted", false, { buf = bufnr })
    end
  end
  -- カレントウィンドウには非表示のスクラッチバッファを表示しておく
  local scratch_buf = vim.api.nvim_create_buf(false, false)
  vim.api.nvim_win_set_buf(orig_win, scratch_buf)

  local del_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(del_buf, "preview_delete_target.lua")
  vim.api.nvim_buf_set_lines(del_buf, 0, -1, false, { "delete_1", "delete_2" })
  vim.api.nvim_set_option_value("modified", false, { buf = del_buf })
  vim.api.nvim_set_option_value("buflisted", true, { buf = del_buf })

  local keep_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(keep_buf, "preview_keep_target.lua")
  vim.api.nvim_buf_set_lines(keep_buf, 0, -1, false, { "keep_1", "keep_2" })
  vim.api.nvim_set_option_value("modified", false, { buf = keep_buf })
  vim.api.nvim_set_option_value("buflisted", true, { buf = keep_buf })

  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "削除追従テスト用ピッカーが開く")
  assert_eq(#picker.items, 2, "対象バッファ2件だけが一覧に表示される")

  -- 削除対象が先頭行になるよう並べ替える
  local del_row, keep_row
  for i, item in ipairs(picker.items) do
    if item.bufnr == del_buf then
      del_row = i
    elseif item.bufnr == keep_buf then
      keep_row = i
    end
  end
  if del_row and keep_row and del_row > keep_row then
    local item = table.remove(picker.items, del_row)
    table.insert(picker.items, 1, item)
    picker:_render()
  end
  vim.api.nvim_win_set_cursor(picker_winid, { 1, 0 })
  picker:_on_preview()
  assert_true(picker.preview_winid ~= nil and vim.api.nvim_win_is_valid(picker.preview_winid),
    "削除前に p でプレビューが開く")
  local lines = vim.api.nvim_buf_get_lines(picker.preview_bufnr, 0, -1, false)
  assert_eq(lines[1], "delete_1", "削除前は削除対象バッファの内容がプレビューに表示される")

  -- プレビュー表示中に選択バッファを削除すると、次の選択行の内容へ更新される
  picker:_on_delete()
  assert_eq(#picker.items, 1, "削除後に一覧が1件になる")
  assert_eq(vim.api.nvim_get_current_win(), picker_winid, "削除後もピッカーがカレントのまま")
  assert_true(picker.preview_winid ~= nil and vim.api.nvim_win_is_valid(picker.preview_winid),
    "削除後もプレビューが開いている")
  lines = vim.api.nvim_buf_get_lines(picker.preview_bufnr, 0, -1, false)
  assert_eq(lines[1], "keep_1", "削除後は次の選択行バッファの内容へプレビューが更新される")
  assert_eq(lines[2], "keep_2", "削除後のプレビューに残りバッファの内容が表示される")

  -- 最後の1件を削除するとピッカーが閉じ、プレビューも閉じる
  local last_preview_winid = picker.preview_winid
  local last_preview_bufnr = picker.preview_bufnr
  picker:_on_delete()
  assert_true(not vim.api.nvim_win_is_valid(picker_winid), "最後の1件を削除するとピッカーが閉じる")
  assert_true(last_preview_winid == nil or not vim.api.nvim_win_is_valid(last_preview_winid),
    "最後の1件を削除するとプレビューも閉じる")
  assert_true(last_preview_bufnr == nil or not vim.api.nvim_buf_is_valid(last_preview_bufnr),
    "最後の1件を削除するとプレビューバッファも破棄される")
  assert_eq(vim.g.bufctl_preview_winid, nil, "最後の1件を削除すると preview winid がクリアされる")
  assert_eq(vim.g.bufctl_preview_bufnr, nil, "最後の1件を削除すると preview bufnr がクリアされる")

  -- 後始末: テスト用バッファ・元の listed 状態・グローバルを元に戻す
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end
  if vim.api.nvim_buf_is_valid(orig_buf) then
    vim.api.nvim_win_set_buf(orig_win, orig_buf)
  end
  for _, bufnr in ipairs({ del_buf, keep_buf, scratch_buf }) do
    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end
  end
  for bufnr, listed in pairs(saved_listed) do
    if vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_set_option_value("buflisted", listed, { buf = bufnr })
    end
  end
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker のプレビュー配置計算
----------------------------------------------------------------------
suite("picker.lua (プレビュー配置計算)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local created_wins = {}
  local created_bufs = {}

  -- ピッカーを模したフロートウィンドウを作る
  local function make_picker_window(row, col, width, height, border)
    local bufnr = vim.api.nvim_create_buf(false, true)
    table.insert(created_bufs, bufnr)
    local winid = vim.api.nvim_open_win(bufnr, false, {
      relative = 'editor',
      anchor = 'NW',
      row = row,
      col = col,
      width = width,
      height = height,
      style = 'minimal',
      border = border or 'none',
      focusable = false,
    })
    table.insert(created_wins, winid)
    return winid, bufnr
  end

  -- 計算結果から実際のプレビューウィンドウを開く
  local function open_preview_window(geo, border)
    local bufnr = vim.api.nvim_create_buf(false, true)
    table.insert(created_bufs, bufnr)
    local winid = vim.api.nvim_open_win(bufnr, false, {
      relative = 'editor',
      anchor = 'NW',
      row = geo.row,
      col = geo.col,
      width = geo.width,
      height = geo.height,
      style = 'minimal',
      border = border,
      focusable = false,
    })
    table.insert(created_wins, winid)
    return winid, bufnr
  end

  local function close_pair(winid, bufnr)
    if winid and vim.api.nvim_win_is_valid(winid) then
      vim.api.nvim_win_close(winid, true)
    end
    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end
  end

  -- 実ウィンドウの外枠 (ボーダー含む) を実際の配置とボーダーから求める
  local function window_outer_box(winid)
    local wcfg = win_config(winid)
    local pos = vim.api.nvim_win_get_position(winid)
    local top, right, bottom, left = 0, 0, 0, 0
    -- nvim_win_get_config の border は 'none' か8要素配列
    if type(wcfg.border) == "table" then
      local function visible(side)
        if type(side) == "table" then
          side = side[1]
        end
        return type(side) == "string" and side ~= ""
      end
      top = visible(wcfg.border[2]) and 1 or 0
      right = visible(wcfg.border[4]) and 1 or 0
      bottom = visible(wcfg.border[6]) and 1 or 0
      left = visible(wcfg.border[8]) and 1 or 0
    end
    return {
      left = pos[2],
      right = pos[2] + wcfg.width + left + right,
      top = pos[1],
      bottom = pos[1] + wcfg.height + top + bottom,
      width = wcfg.width,
      height = wcfg.height,
    }
  end

  local function run_tests()
    -- テストを決定的にするため画面サイズと余白を明示する
    config.setup({ window = { border = 'rounded' } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    -- ピッカーが左側なら右隣に隙間なく配置し、残り幅いっぱいまで広がる
    local right_win, right_buf = make_picker_window(3, 2, 12, 4, 'rounded')
    local right_pbox = window_outer_box(right_win)
    local right_geo = Picker._preview_geometry(right_win)
    assert_true(right_geo ~= nil, "収まる画面ではプレビュー配置が計算できる")
    if right_geo then
      local pwin, pbuf = open_preview_window(right_geo, 'rounded')
      local vbox = window_outer_box(pwin)
      assert_eq(vbox.left, right_pbox.right,
        "ピッカーが左側なら実際のプレビュー外枠が隙間なく右隣に隣接する")
      assert_true(vbox.left >= right_pbox.right, "右隣配置でピッカー外枠と重ならない")
      assert_eq(vbox.right, 80, "実際のプレビューが画面右端まで残り幅いっぱいに広がる")
      assert_true(right_geo.width > 60, "プレビュー幅は最大60セルに制限されない")
      assert_eq(vbox.top, 0, "showtabline=0 では実際のプレビュー外枠の上端が 0 になる")
      assert_eq(vbox.bottom, 24 - vim.o.cmdheight,
        "laststatus=0 では実際のプレビュー外枠の下端がコマンドライン直前になる")
      assert_eq(vbox.height, right_geo.height, "実際のプレビュー内寸の高さが geometry と一致する")
      assert_eq(vbox.width, right_geo.width, "実際のプレビュー内寸の幅が geometry と一致する")
      close_pair(pwin, pbuf)
    end
    close_pair(right_win, right_buf)

    -- ピッカーが右側なら左隣に隙間なく配置し、画面左端から残り幅いっぱいまで広がる
    local left_win, left_buf = make_picker_window(3, 64, 12, 4, 'rounded')
    local left_pbox = window_outer_box(left_win)
    local left_geo = Picker._preview_geometry(left_win)
    assert_true(left_geo ~= nil, "ピッカーが右側でもプレビュー配置が計算できる")
    if left_geo then
      local pwin, pbuf = open_preview_window(left_geo, 'rounded')
      local vbox = window_outer_box(pwin)
      assert_eq(vbox.right, left_pbox.left,
        "ピッカーが右側なら実際のプレビュー外枠が隙間なく左隣に隣接する")
      assert_true(vbox.right <= left_pbox.left, "左隣配置でもピッカー外枠と重ならない")
      assert_eq(vbox.left, 0, "実際のプレビューが画面左端まで残り幅いっぱいに広がる")
      assert_eq(vbox.top, 0, "左隣配置でも実際のプレビュー外枠の上端が 0 になる")
      assert_eq(vbox.bottom, 24 - vim.o.cmdheight,
        "左隣配置でも実際のプレビュー外枠の下端がコマンドライン直前になる")
      close_pair(pwin, pbuf)
    end
    close_pair(left_win, left_buf)

    -- 左右の残り幅が同数なら右側に配置される
    local tie_win, tie_buf = make_picker_window(3, 35, 8, 4, 'rounded')
    local tie_pbox = window_outer_box(tie_win)
    local tie_geo = Picker._preview_geometry(tie_win)
    assert_true(tie_geo ~= nil, "左右同数の画面でもプレビュー配置が計算できる")
    if tie_geo then
      local pwin, pbuf = open_preview_window(tie_geo, 'rounded')
      local vbox = window_outer_box(pwin)
      assert_eq(vbox.left, tie_pbox.right, "左右の残り幅が同数なら右隣に配置される")
      close_pair(pwin, pbuf)
    end
    close_pair(tie_win, tie_buf)

    -- タブライン・ステータスライン表示時はその分内側に収まり、重ならない
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    local margin_win, margin_buf = make_picker_window(3, 2, 12, 4, 'rounded')
    local margin_pbox = window_outer_box(margin_win)
    local margin_geo = Picker._preview_geometry(margin_win)
    assert_true(margin_geo ~= nil, "余白表示時もプレビュー配置が計算できる")
    if margin_geo then
      local pwin, pbuf = open_preview_window(margin_geo, 'rounded')
      local vbox = window_outer_box(pwin)
      assert_eq(vbox.top, 1, "タブライン表示時は実際のプレビュー外枠の上端が 1 になる")
      assert_true(vbox.top >= 1, "プレビュー外枠がタブライン行に重ならない")
      assert_eq(vbox.bottom, 24 - vim.o.cmdheight - 1,
        "ステータスライン表示時は実際のプレビュー外枠の下端がステータスラインの直前になる")
      assert_true(vbox.bottom <= 24 - vim.o.cmdheight - 1,
        "プレビュー外枠がステータスライン・コマンドライン行に重ならない")
      assert_eq(vbox.left, margin_pbox.right, "余白表示時もピッカー外枠に隣接する")
      assert_eq(vbox.right, 80, "余白表示時も残り幅いっぱいに広がる")
      assert_eq(vbox.height, margin_geo.height, "余白表示時の高さが geometry と一致する")
      close_pair(pwin, pbuf)
    end
    close_pair(margin_win, margin_buf)

    -- 各ボーダー種別で実際にプレビューウィンドウを開いて配置を検証する
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    local border_cases = {
      { name = "rounded", border = "rounded" },
      { name = "single", border = "single" },
      { name = "double", border = "double" },
      { name = "solid", border = "solid" },
      { name = "shadow", border = "shadow" },
      { name = "none", border = "none" },
      -- 上・下・左は表示、右だけ空の混在テーブル
      { name = "mixed", border = { " ", "─", " ", " ", " ", "─", " ", "│" } },
      -- 右辺だけ厚み0 ("") の左右非対称な混在テーブル
      { name = "mixed-right-empty", border = { " ", "─", " ", "", " ", "─", " ", "│" } },
    }
    local border_win, border_buf = make_picker_window(3, 2, 12, 4, 'rounded')
    local border_pbox = window_outer_box(border_win)
    for _, case in ipairs(border_cases) do
      config.setup({ window = { border = case.border } })
      local geo = Picker._preview_geometry(border_win)
      assert_true(geo ~= nil, case.name .. " ボーダーでもプレビュー配置が計算できる")
      if geo then
        local pwin, pbuf = open_preview_window(geo, case.border)
        local vbox = window_outer_box(pwin)
        assert_true(vbox.left >= border_pbox.right,
          case.name .. " ボーダーで実際のプレビュー外枠がピッカー外枠と重ならない")
        assert_eq(vbox.left, border_pbox.right,
          case.name .. " ボーダーで実際のプレビュー外枠が隙間なく隣接する")
        assert_eq(vbox.right, 80, case.name .. " ボーダーで画面右端まで残り幅いっぱいになる")
        assert_eq(vbox.top, 1, case.name .. " ボーダーでタブラインの直下に収まる")
        assert_eq(vbox.bottom, 24 - vim.o.cmdheight - 1,
          case.name .. " ボーダーでステータスラインの直前に収まる")
        assert_true(vbox.right <= 80 and vbox.bottom <= 24,
          case.name .. " ボーダーで実際のプレビューが画面内に収まる")
        assert_eq(vbox.width, geo.width, case.name .. " ボーダーで内寸の幅が geometry と一致する")
        assert_eq(vbox.height, geo.height, case.name .. " ボーダーで内寸の高さが geometry と一致する")
        close_pair(pwin, pbuf)
      end
    end
    close_pair(border_win, border_buf)

    -- ピッカーもプレビューもボーダーなしで隙間・干渉なく配置できる
    config.setup({ window = { border = 'none' } })
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local none_win, none_buf = make_picker_window(2, 2, 10, 3, 'none')
    local none_pbox = window_outer_box(none_win)
    local none_geo = Picker._preview_geometry(none_win)
    assert_true(none_geo ~= nil, "ボーダーなしでもプレビュー配置が計算できる")
    if none_geo then
      local pwin, pbuf = open_preview_window(none_geo, 'none')
      local vbox = window_outer_box(pwin)
      assert_eq(vbox.left, none_pbox.right,
        "ボーダーなしでも実際のプレビュー外枠がピッカー外枠に隙間なく隣接する")
      assert_true(vbox.left >= none_pbox.right, "ボーダーなしでもピッカー外枠と重ならない")
      assert_eq(vbox.right, 80, "ボーダーなしでも画面右端まで残り幅いっぱいに広がる")
      assert_eq(vbox.top, 0, "ボーダーなしでも実際のプレビュー外枠が上端に密着する")
      assert_eq(vbox.bottom, 24 - vim.o.cmdheight,
        "ボーダーなしでもコマンドライン直前まで高さいっぱいに広がる")
      close_pair(pwin, pbuf)
    end
    close_pair(none_win, none_buf)

    -- 残り幅がちょうどボーダーと1セルの内寸なら表示できる
    config.setup({ window = { border = 'rounded' } })
    local edge_win, edge_buf = make_picker_window(1, 0, 77, 2, 'none')
    local edge_geo = Picker._preview_geometry(edge_win)
    assert_true(edge_geo ~= nil, "残り幅がボーダーと1セルの内寸ならプレビュー配置を返す")
    if edge_geo then
      assert_eq(edge_geo.width, 1, "最小の内寸幅は1セルになる")
      assert_eq(edge_geo.col, 77, "最小の内寸幅でもピッカー外枠の右端に隣接する")
      local pwin, pbuf = open_preview_window(edge_geo, 'rounded')
      local vbox = window_outer_box(pwin)
      assert_eq(vbox.right, 80, "最小の内寸幅でもプレビュー外枠が画面内に収まる")
      assert_eq(vbox.left, 77, "最小の内寸幅でもピッカー外枠と重ならない")
      close_pair(pwin, pbuf)
    end
    close_pair(edge_win, edge_buf)

    -- 残り幅がボーダー分に満たない狭い画面では nil を返す
    vim.o.columns = 12
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local narrow_win, narrow_buf = make_picker_window(1, 0, 10, 2, 'none')
    local narrow_geo = Picker._preview_geometry(narrow_win)
    assert_eq(narrow_geo, nil,
      "右側の残り幅がボーダー分に満たない場合はプレビュー配置が nil になる")
    close_pair(narrow_win, narrow_buf)

    local left_narrow_win, left_narrow_buf = make_picker_window(1, 2, 10, 2, 'none')
    local left_narrow_geo = Picker._preview_geometry(left_narrow_win)
    assert_eq(left_narrow_geo, nil,
      "左側の残り幅がボーダー分に満たない場合もプレビュー配置が nil になる")
    close_pair(left_narrow_win, left_narrow_buf)

    -- 利用可能な高さがボーダー分に満たない画面では nil を返す
    vim.o.columns = 80
    vim.o.lines = 4
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    local short_win, short_buf = make_picker_window(0, 2, 10, 1, 'none')
    local short_geo = Picker._preview_geometry(short_win)
    assert_eq(short_geo, nil,
      "利用可能な高さがボーダー分に満たない場合はプレビュー配置が nil になる")
    close_pair(short_win, short_buf)
  end

  local ok, err = pcall(run_tests)

  -- 後始末: ウィンドウを閉じてからバッファを削除し、画面設定を元に戻す
  for _, w in ipairs(created_wins) do
    if vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(created_bufs) do
    if vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビューの余白追従とボーダー同期
----------------------------------------------------------------------
suite("picker.lua (プレビューの余白追従)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  -- 実ウィンドウの外枠 (ボーダー含む) を実際の配置とボーダーから求める
  local function window_outer_box(winid)
    local wcfg = win_config(winid)
    local pos = vim.api.nvim_win_get_position(winid)
    local top, right, bottom, left = 0, 0, 0, 0
    if type(wcfg.border) == "table" then
      local function visible(side)
        if type(side) == "table" then
          side = side[1]
        end
        return type(side) == "string" and side ~= ""
      end
      top = visible(wcfg.border[2]) and 1 or 0
      right = visible(wcfg.border[4]) and 1 or 0
      bottom = visible(wcfg.border[6]) and 1 or 0
      left = visible(wcfg.border[8]) and 1 or 0
    end
    return {
      left = pos[2],
      right = pos[2] + wcfg.width + left + right,
      top = pos[1],
      bottom = pos[1] + wcfg.height + top + bottom,
      width = wcfg.width,
      height = wcfg.height,
    }
  end

  local function run_tests()
    config.setup({ window = { border = 'rounded' } })
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_help_winid = nil
    vim.g.bufctl_help_bufnr = nil
    vim.g.bufctl_preview_winid = nil
    vim.g.bufctl_preview_bufnr = nil
    vim.g.bufctl_preview_target_bufnr = nil
    vim.g.bufctl_preview_target_tick = nil
    vim.g.bufctl_orig_guicursor = nil
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    -- プレビュー対象のバッファを用意する
    local target_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target_buf, "preview_margin_target.lua")
    vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "margin_1", "margin_2" })
    vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    local picker_bufnr = picker.bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "余白追従テスト用ピッカーが開く")

    -- 対象バッファの行を探して選択する
    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
      end
    end
    assert_true(target_row ~= nil, "余白追従の対象バッファが一覧に含まれる")

    if picker_winid and vim.api.nvim_win_is_valid(picker_winid) and target_row then
      vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
      picker:_on_preview()
      local preview_winid = picker.preview_winid
      assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
        "プレビューが開く")

      if preview_winid and vim.api.nvim_win_is_valid(preview_winid) then
        local pbox = window_outer_box(picker_winid)
        local before = window_outer_box(preview_winid)
        assert_eq(before.top, 0, "showtabline=0 ではプレビュー外枠の上端が 0 になる")
        assert_eq(before.bottom, vim.o.lines - vim.o.cmdheight,
          "laststatus=0 ではプレビュー外枠の下端がコマンドライン直前になる")
        assert_eq(before.left, pbox.right, "プレビュー外枠がピッカー外枠に隣接する")
        assert_eq(before.right, vim.o.columns, "プレビュー外枠が画面右端まで残り幅いっぱいに広がる")

        -- タブライン・ステータスラインを表示するとカーソル移動で追従する
        vim.o.showtabline = 2
        vim.o.laststatus = 2
        vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
        local after_move = window_outer_box(preview_winid)
        assert_eq(after_move.top, 1,
          "showtabline=2 にするとカーソル移動でプレビュー外枠の上端が 1 行下がる")
        assert_eq(after_move.bottom, vim.o.lines - vim.o.cmdheight - 1,
          "laststatus=2 にするとカーソル移動でプレビュー外枠の下端がステータスラインの直前になる")
        assert_eq(after_move.left, pbox.right, "余白変更後もピッカー外枠に隣接する")
        assert_eq(after_move.right, vim.o.columns, "余白変更後も画面右端まで残り幅いっぱいに広がる")
        assert_true(after_move.height < before.height,
          "余白が増えるとプレビューの高さがその分縮む")

        -- 余白を戻してピッカーを再表示する経路でも最新の余白に追従する
        vim.o.showtabline = 0
        vim.o.laststatus = 0
        vim.fn.win_gotoid(orig_win)
        local reopened = Picker.new()
        reopened:open()
        assert_eq(vim.api.nvim_get_current_win(), picker_winid,
          "再表示で既存のピッカーへフォーカスが戻る")
        local after_reopen = window_outer_box(preview_winid)
        assert_eq(after_reopen.top, 0,
          "再表示時にも showtabline=0 に合わせてプレビュー外枠の上端が更新される")
        assert_eq(after_reopen.bottom, vim.o.lines - vim.o.cmdheight,
          "再表示時にも laststatus=0 に合わせてプレビュー外枠の下端が更新される")
        assert_eq(after_reopen.left, pbox.right,
          "再表示時にもプレビュー外枠がピッカー外枠に隣接する")
        assert_eq(after_reopen.right, vim.o.columns,
          "再表示時にもプレビュー外枠が画面右端まで残り幅いっぱいに広がる")
        assert_eq(after_reopen.height, before.height,
          "再表示時のプレビュー高さが元の利用可能領域と同じになる")

        -- setup() でボーダーを変えてカーソル移動すると実ウィンドウのボーダーも追従する
        config.setup({ window = { border = 'shadow' } })
        vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
        local shadow_cfg = win_config(preview_winid)
        assert_true(type(shadow_cfg.border) == "table"
          and shadow_cfg.border[2] == "" and shadow_cfg.border[8] == "",
          "setup() 後のカーソル移動でプレビューのボーダーが shadow に更新される")
        local after_shadow = window_outer_box(preview_winid)
        assert_eq(after_shadow.left, pbox.right,
          "shadow 変更後もプレビュー外枠がピッカー外枠に隙間なく隣接する")
        assert_eq(after_shadow.right, vim.o.columns,
          "shadow 変更後もプレビュー外枠が画面右端まで残り幅いっぱいに広がる")
        assert_eq(after_shadow.top, 0, "shadow 変更後もプレビュー外枠の上端が 0 になる")
        assert_eq(after_shadow.bottom, vim.o.lines - vim.o.cmdheight,
          "shadow 変更後もプレビュー外枠の下端がコマンドライン直前になる")
        assert_eq(after_shadow.width, shadow_cfg.width,
          "shadow 変更後の実際の内寸幅がウィンドウ設定と一致する")

        -- setup() でボーダーを変えてプレビューを再描画しても実ウィンドウのボーダーも追従する
        config.setup({ window = { border = 'double' } })
        picker:_render_preview(picker.items[target_row])
        local double_cfg = win_config(preview_winid)
        assert_true(type(double_cfg.border) == "table" and double_cfg.border[2] == "═",
          "setup() 後の再描画でプレビューのボーダーが double に更新される")
        local after_redraw = window_outer_box(preview_winid)
        assert_eq(after_redraw.left, pbox.right,
          "再描画後もプレビュー外枠がピッカー外枠に隙間なく隣接する")
        assert_eq(after_redraw.right, vim.o.columns,
          "再描画後もプレビュー外枠が画面右端まで残り幅いっぱいに広がる")
        assert_eq(after_redraw.top, 0, "再描画後もプレビュー外枠の上端が 0 になる")
        assert_eq(after_redraw.bottom, vim.o.lines - vim.o.cmdheight,
          "再描画後もプレビュー外枠の下端がコマンドライン直前になる")
        assert_eq(after_redraw.width, double_cfg.width,
          "再描画後の実際の内寸幅がウィンドウ設定と一致する")
        assert_eq(after_redraw.height, double_cfg.height,
          "再描画後の実際の内寸高さがウィンドウ設定と一致する")

        -- setup() でボーダーを変えて再表示しても実ウィンドウのボーダーも追従する
        config.setup({ window = { border = 'none' } })
        vim.fn.win_gotoid(orig_win)
        local reopened2 = Picker.new()
        reopened2:open()
        local none_cfg = win_config(preview_winid)
        -- Neovim 0.9.5〜0.11.0 では border='none' でも border フィールドを省略して nil を返す場合があり、
        -- 0.13.0 では "none" を返すため両方を許容する
        assert_true(none_cfg.border == nil or none_cfg.border == "none",
          "setup() 後の再表示でプレビューのボーダーが none に更新される")
        local after_none = window_outer_box(preview_winid)
        assert_eq(after_none.left, pbox.right,
          "none 変更後もプレビュー外枠がピッカー外枠に隙間なく隣接する")
        assert_eq(after_none.right, vim.o.columns,
          "none 変更後もプレビュー外枠が画面右端まで残り幅いっぱいに広がる")
        assert_eq(after_none.top, 0, "none 変更後もプレビュー外枠の上端が 0 になる")
        assert_eq(after_none.bottom, vim.o.lines - vim.o.cmdheight,
          "none 変更後もプレビュー外枠の下端がコマンドライン直前になる")
        assert_true(after_none.height > before.height,
          "ボーダーなしではボーダーのない分だけ内寸高さが広がる")

        reopened2:close()
        assert_true(not vim.api.nvim_win_is_valid(preview_winid),
          "ピッカーを閉じるとプレビューも閉じる")
      end
    end
  end

  local ok, err = pcall(run_tests)

  -- 後始末: ウィンドウを閉じてからバッファを削除し、設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker の狭い画面でのプレビュー非表示
----------------------------------------------------------------------
suite("picker.lua (狭い画面でのプレビュー)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  local function run_tests()
    -- ピッカーが画面幅いっぱいになるよう最大幅を絞って狭い画面を再現する
    config.setup({ window = { border = 'rounded', max_width = 10 } })
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_help_winid = nil
    vim.g.bufctl_help_bufnr = nil
    vim.g.bufctl_preview_winid = nil
    vim.g.bufctl_preview_bufnr = nil
    vim.g.bufctl_preview_target_bufnr = nil
    vim.g.bufctl_preview_target_tick = nil
    vim.g.bufctl_orig_guicursor = nil
    vim.o.columns = 12
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    local target_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target_buf, "narrow_preview_target_with_long_name.lua")
    vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "narrow_1", "narrow_2" })
    vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    local picker_bufnr = picker.bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "狭い画面でもピッカーが開く")

    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
      end
    end
    if picker_winid and vim.api.nvim_win_is_valid(picker_winid) and target_row then
      vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
      local open_ok, open_err = pcall(function()
        picker:_on_preview()
      end)
      assert_true(open_ok, "狭い画面でも P の処理がエラーにならない"
        .. (open_ok and "" or (": " .. vim.inspect(open_err))))
      assert_eq(picker.preview_winid, nil,
        "残り幅が足りない狭い画面では新しいプレビューウィンドウが開かない")
      assert_eq(vim.g.bufctl_preview_winid, nil,
        "狭い画面ではプレビューの winid グローバルも設定されない")

      -- 画面を広げればプレビューが開く
      vim.o.columns = 80
      picker:_on_preview()
      local wide_preview = picker.preview_winid
      assert_true(wide_preview ~= nil and vim.api.nvim_win_is_valid(wide_preview),
        "画面を広げるとプレビューが開く")

      -- プレビュー表示中に画面が狭くなるとカーソル移動で既存プレビューが閉じる
      vim.o.columns = 12
      vim.api.nvim_exec_autocmds("CursorMoved", { buffer = picker_bufnr })
      assert_true(wide_preview == nil or not vim.api.nvim_win_is_valid(wide_preview),
        "プレビュー表示中に画面が狭くなるとカーソル移動でプレビューが閉じる")
      assert_eq(picker.preview_winid, nil,
        "狭い画面で閉じた後は preview_winid がクリアされる")
      assert_eq(vim.g.bufctl_preview_winid, nil,
        "狭い画面で閉じた後はグローバルの preview winid もクリアされる")
    end
    picker:close()
  end

  local ok, err = pcall(run_tests)

  -- 後始末: ウィンドウを閉じてからバッファを削除し、設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker の右隅配置でのプレビュー
----------------------------------------------------------------------
suite("picker.lua (右隅配置のプレビュー)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  -- 実際のボーダー設定から上下左右の厚みを求める
  local function border_thickness(border)
    local t = { top = 0, right = 0, bottom = 0, left = 0 }
    if type(border) ~= "table" then
      if border == nil or border == "none" or border == "" then
        return t
      elseif border == "shadow" then
        t.right, t.bottom = 1, 1
        return t
      end
      return { top = 1, right = 1, bottom = 1, left = 1 }
    end
    if #border == 0 then
      return t
    end
    -- 実装と同じく 8/4/2/1 要素のテーブルを繰り返し展開して扱う
    local function side_at(index)
      return border[((index - 1) % #border) + 1]
    end
    local function visible(side)
      if type(side) == "table" then
        side = side[1]
      end
      return type(side) == "string" and side ~= ""
    end
    t.top = visible(side_at(2)) and 1 or 0
    t.right = visible(side_at(4)) and 1 or 0
    t.bottom = visible(side_at(6)) and 1 or 0
    t.left = visible(side_at(8)) and 1 or 0
    return t
  end

  -- 実際のウィンドウの外枠を nvim_win_get_position とボーダーから求める
  local function window_outer_box(winid)
    local wcfg = win_config(winid)
    local pos = vim.api.nvim_win_get_position(winid)
    local t = border_thickness(wcfg.border)
    return {
      left = pos[2],
      right = pos[2] + wcfg.width + t.left + t.right,
      top = pos[1],
      bottom = pos[1] + wcfg.height + t.top + t.bottom,
      width = wcfg.width,
      height = wcfg.height,
    }
  end

  -- 右隅配置のピッカーは get_position が anchor 補正前の値を返すため、
  -- 実際の config の anchor/col・幅・ボーダーから外枠を求める
  local function picker_outer_box(winid)
    local pcfg = win_config(winid)
    local t = border_thickness(pcfg.border)
    local outer_width = pcfg.width + t.left + t.right
    local left = pcfg.col
    if pcfg.anchor == "NE" or pcfg.anchor == "SE" then
      left = left - outer_width
    end
    -- Neovim の実際の配置と同じく画面内に収まる左端へクランプする
    left = math.max(0, math.min(vim.o.columns - outer_width, left))
    return {
      left = left,
      right = left + outer_width,
      top = pcfg.row,
      bottom = pcfg.row + pcfg.height + t.top + t.bottom,
      width = pcfg.width,
      height = pcfg.height,
      anchor = pcfg.anchor,
    }
  end

  local function run_tests()
    config.setup({ window = { position = "bottom-right", border = "rounded" } })
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_help_winid = nil
    vim.g.bufctl_help_bufnr = nil
    vim.g.bufctl_preview_winid = nil
    vim.g.bufctl_preview_bufnr = nil
    vim.g.bufctl_preview_target_bufnr = nil
    vim.g.bufctl_preview_target_tick = nil
    vim.g.bufctl_orig_guicursor = nil
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    local target_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target_buf, "corner_preview_target.lua")
    vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "corner_1", "corner_2" })
    vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

    -- 右隅配置で open 直後に同期的に _on_preview() を呼んでも重ならない
    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "右隅配置のピッカーが開く")
    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
      end
    end
    assert_true(target_row ~= nil, "右隅配置の対象バッファが一覧に含まれる")
    vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
    picker:_on_preview()
    local preview_winid = picker.preview_winid
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "open 直後の同期呼び出しでプレビューが開く")
    local pbox = picker_outer_box(picker_winid)
    assert_eq(pbox.anchor, "SE", "bottom-right のピッカーは SE 配置になる")
    local first_box = window_outer_box(preview_winid)
    assert_eq(first_box.right, pbox.left,
      "開いた直後のプレビュー外枠がピッカー外枠に隙間なく隣接する")
    assert_true(first_box.right <= pbox.left,
      "開いた直後のプレビュー外枠がピッカー外枠と重ならない")
    assert_eq(first_box.left, 0, "開いた直後のプレビューが画面左端まで残り幅いっぱいに広がる")
    assert_eq(first_box.top, 0, "開いた直後のプレビュー外枠の上端が 0 になる")
    assert_eq(first_box.bottom, vim.o.lines - vim.o.cmdheight,
      "開いた直後のプレビュー外枠の下端がコマンドライン直前になる")

    -- フォーカスを移し、余白と配置・ボーダーを変えてから再オープンする
    vim.fn.win_gotoid(orig_win)
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    config.setup({ window = { position = "bottom-right", anchor = "NE", border = "double" } })
    local reopened = Picker.new()
    reopened:open()
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "再オープンで既存のピッカーへフォーカスが戻る")
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "再オープン後もプレビューが開いている")
    local reopened_pbox = picker_outer_box(picker_winid)
    assert_eq(reopened_pbox.anchor, "NE", "再オープンでピッカーが NE 配置へ更新される")
    local after_reopen = window_outer_box(preview_winid)
    assert_eq(after_reopen.right, reopened_pbox.left,
      "再オープン後のプレビュー外枠がピッカー外枠に隙間なく隣接する")
    assert_true(after_reopen.right <= reopened_pbox.left,
      "再オープン後のプレビュー外枠がピッカー外枠と重ならない")
    assert_eq(after_reopen.left, 0,
      "再オープン後もプレビューが画面左端まで残り幅いっぱいに広がる")
    assert_eq(after_reopen.top, 1,
      "再オープン後にタブライン分だけプレビュー外枠の上端が下がる")
    assert_eq(after_reopen.bottom, vim.o.lines - vim.o.cmdheight - 1,
      "再オープン後にステータスライン分だけプレビュー外枠の下端が上がる")
    assert_true(after_reopen.height < first_box.height,
      "再オープン後に余白の増加へ追従してプレビュー高さが縮む")
    assert_eq(after_reopen.width, first_box.width,
      "再オープン後もプレビューの幅が残り幅と一致する")

    reopened:close()
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "再オープンしたピッカーを閉じるとプレビューも閉じる")

    -- 右隅配置のピッカーを開いたまま端末幅を縮小しても重ならない
    config.setup({ window = { position = "bottom-right", border = "rounded" } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local narrow_picker = Picker.new()
    narrow_picker:open()
    local narrow_winid = narrow_picker.winid
    local narrow_bufnr = narrow_picker.bufnr
    assert_true(narrow_winid ~= nil and vim.api.nvim_win_is_valid(narrow_winid),
      "縮小テスト用の右隅ピッカーが開く")
    local narrow_row
    for i, item in ipairs(narrow_picker.items) do
      if item.bufnr == target_buf then
        narrow_row = i
      end
    end
    assert_true(narrow_row ~= nil, "縮小テスト用の対象バッファが一覧に含まれる")
    local narrow_cfg = win_config(narrow_winid)
    local narrow_bt = border_thickness(narrow_cfg.border)
    local picker_outer_width = narrow_cfg.width + narrow_bt.left + narrow_bt.right
    vim.api.nvim_win_set_cursor(narrow_winid, { narrow_row, 0 })
    narrow_picker:_on_preview()
    assert_true(narrow_picker.preview_winid ~= nil
      and vim.api.nvim_win_is_valid(narrow_picker.preview_winid),
      "縮小前はプレビューが開く")

    -- 端末幅を縮小し CursorMoved で追従させる
    local shrunk_columns = math.min(80, picker_outer_width + 20)
    vim.o.columns = shrunk_columns
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = narrow_bufnr })
    local shrunk_preview = narrow_picker.preview_winid
    assert_true(shrunk_preview ~= nil and vim.api.nvim_win_is_valid(shrunk_preview),
      "端末幅を縮小しても CursorMoved でプレビューが維持される")
    local shrunk_pbox = picker_outer_box(narrow_winid)
    local shrunk_vbox = window_outer_box(shrunk_preview)
    assert_true(shrunk_vbox.left >= 0 and shrunk_vbox.right <= shrunk_columns,
      "端末幅縮小後のプレビュー外枠が画面内に収まる")
    assert_eq(shrunk_vbox.right, shrunk_pbox.left,
      "端末幅縮小後のプレビュー外枠がピッカー外枠に隙間なく隣接する")
    assert_true(shrunk_vbox.right <= shrunk_pbox.left,
      "端末幅縮小後のプレビュー外枠がピッカー外枠と重ならない")
    assert_eq(shrunk_vbox.left, 0,
      "端末幅縮小後もプレビューが画面左端まで残り幅いっぱいに広がる")

    -- _on_preview で閉じて再度開いても縮小後の配置で重ならない
    narrow_picker:_on_preview()
    assert_eq(narrow_picker.preview_winid, nil, "縮小後に _on_preview でプレビューを閉じられる")
    narrow_picker:_on_preview()
    local toggled_preview = narrow_picker.preview_winid
    assert_true(toggled_preview ~= nil and vim.api.nvim_win_is_valid(toggled_preview),
      "縮小後に _on_preview でプレビューを開き直せる")
    local toggled_vbox = window_outer_box(toggled_preview)
    assert_eq(toggled_vbox.right, shrunk_pbox.left,
      "縮小後の _on_preview で開いたプレビュー外枠がピッカー外枠に隣接する")
    assert_true(toggled_vbox.right <= shrunk_pbox.left,
      "縮小後の _on_preview で開いたプレビュー外枠がピッカー外枠と重ならない")
    assert_true(toggled_vbox.left >= 0 and toggled_vbox.right <= shrunk_columns,
      "縮小後の _on_preview で開いたプレビュー外枠が画面内に収まる")

    -- フォーカスを移して再表示しても縮小後の配置で重ならない
    vim.fn.win_gotoid(orig_win)
    local reopened_narrow = Picker.new()
    reopened_narrow:open()
    assert_eq(vim.api.nvim_get_current_win(), narrow_winid,
      "縮小後の再表示で既存のピッカーへフォーカスが戻る")
    local reopened_narrow_pbox = picker_outer_box(narrow_winid)
    local reopened_narrow_vbox = window_outer_box(toggled_preview)
    assert_eq(reopened_narrow_vbox.right, reopened_narrow_pbox.left,
      "縮小後の再表示でもプレビュー外枠がピッカー外枠に隙間なく隣接する")
    assert_true(reopened_narrow_vbox.right <= reopened_narrow_pbox.left,
      "縮小後の再表示でもプレビュー外枠がピッカー外枠と重ならない")
    assert_true(reopened_narrow_vbox.left >= 0
      and reopened_narrow_vbox.right <= shrunk_columns,
      "縮小後の再表示でもプレビュー外枠が画面内に収まる")

    -- 残り幅がボーダーと1セルの内寸に満たない場合は CursorMoved で閉じる
    local too_narrow_columns = picker_outer_width + 2
    assert_true(too_narrow_columns >= 12,
      "狭い画面のテスト条件を満たせるピッカー幅である")
    vim.o.columns = too_narrow_columns
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = narrow_bufnr })
    assert_true(not vim.api.nvim_win_is_valid(toggled_preview),
      "残り幅が足りないと CursorMoved でプレビューが閉じる")
    assert_eq(reopened_narrow.preview_winid, nil,
      "残り幅が足りないと preview_winid がクリアされる")
    local win_count_before = #vim.api.nvim_list_wins()
    reopened_narrow:_on_preview()
    assert_eq(reopened_narrow.preview_winid, nil,
      "残り幅が足りない画面では _on_preview でプレビューが開かない")
    assert_eq(#vim.api.nvim_list_wins(), win_count_before,
      "残り幅が足りない画面では新しいウィンドウも増えない")

    -- ピッカー幅が画面幅を超えてもプレビューは表示されない
    local wider_than_screen = picker_outer_width - 1
    if wider_than_screen >= 12 then
      vim.o.columns = wider_than_screen
      reopened_narrow:_on_preview()
      assert_eq(reopened_narrow.preview_winid, nil,
        "ピッカー幅が画面幅を超える場合はプレビューが開かない")
      assert_eq(#vim.api.nvim_list_wins(), win_count_before,
        "ピッカー幅が画面幅を超える場合も新しいウィンドウは増えない")
    end

    reopened_narrow:close()
    assert_true(not vim.api.nvim_win_is_valid(toggled_preview),
      "縮小テストのピッカーを閉じるとプレビューも閉じる")
  end

  local ok, err = pcall(run_tests)

  -- 後始末: ウィンドウを閉じてからバッファを削除し、設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker の editor 以外の relative でのプレビュー
----------------------------------------------------------------------
suite("picker.lua (relative=win のプレビュー)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  -- 実際のボーダー設定から上下左右の厚み (0 or 1) を求める
  local function border_thickness(border)
    local t = { top = 0, right = 0, bottom = 0, left = 0 }
    if type(border) ~= "table" then
      if border == nil or border == "none" or border == "" then
        return t
      elseif border == "shadow" then
        t.right, t.bottom = 1, 1
        return t
      end
      return { top = 1, right = 1, bottom = 1, left = 1 }
    end
    if #border == 0 then
      return t
    end
    -- 実装と同じく 8/4/2/1 要素のテーブルを繰り返し展開して扱う
    local function side_at(index)
      return border[((index - 1) % #border) + 1]
    end
    local function visible(side)
      if type(side) == "table" then
        side = side[1]
      end
      return type(side) == "string" and side ~= ""
    end
    t.top = visible(side_at(2)) and 1 or 0
    t.right = visible(side_at(4)) and 1 or 0
    t.bottom = visible(side_at(6)) and 1 or 0
    t.left = visible(side_at(8)) and 1 or 0
    return t
  end

  -- 実際のウィンドウ外枠を nvim_win_get_position (絶対座標) とボーダーから求める
  local function window_outer_box(winid)
    local wcfg = win_config(winid)
    local pos = vim.api.nvim_win_get_position(winid)
    local t = border_thickness(wcfg.border)
    return {
      left = pos[2],
      right = pos[2] + wcfg.width + t.left + t.right,
      top = pos[1],
      bottom = pos[1] + wcfg.height + t.top + t.bottom,
      width = wcfg.width,
      height = wcfg.height,
    }
  end

  local function run_tests()
    config.setup({ window = { relative = "win", position = "top-left", border = "rounded" } })
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_help_winid = nil
    vim.g.bufctl_help_bufnr = nil
    vim.g.bufctl_preview_winid = nil
    vim.g.bufctl_preview_bufnr = nil
    vim.g.bufctl_preview_target_bufnr = nil
    vim.g.bufctl_preview_target_tick = nil
    vim.g.bufctl_orig_guicursor = nil
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    -- 親ウィンドウを画面左端以外へ置くため左右分割して右側へフォーカスする
    vim.cmd("vsplit")
    vim.cmd("wincmd l")
    local parent_win = vim.api.nvim_get_current_win()
    local parent_pos = vim.api.nvim_win_get_position(parent_win)
    assert_true(parent_pos[2] > 0, "相対指定テストの親ウィンドウが画面左端以外にある")

    local target_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target_buf, "relative_win_preview_target.lua")
    vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "relative_1", "relative_2" })
    vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "relative=win のピッカーが開く")
    local pcfg = win_config(picker_winid)
    assert_eq(pcfg.relative, "win", "ピッカーが relative=win で開く")
    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
      end
    end
    assert_true(target_row ~= nil, "relative=win の対象バッファが一覧に含まれる")
    vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
    picker:_on_preview()
    local preview_winid = picker.preview_winid
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "relative=win でもプレビューが開く")

    local pbox = window_outer_box(picker_winid)
    assert_true(pbox.left > 0,
      "relative=win のピッカーは nvim_win_get_position の絶対座標で左端以外に位置する")
    assert_true(pbox.left ~= pcfg.col,
      "relative=win では col が画面の絶対座標と一致しない")
    local vbox = window_outer_box(preview_winid)
    assert_eq(vbox.right, pbox.left,
      "relative=win のプレビュー外枠がピッカー外枠に隙間なく隣接する")
    assert_true(vbox.right <= pbox.left,
      "relative=win のプレビュー外枠がピッカー外枠と重ならない")
    assert_eq(vbox.left, 0,
      "relative=win のプレビューが画面左端まで残り幅いっぱいに広がる")
    assert_true(vbox.left >= 0 and vbox.right <= vim.o.columns,
      "relative=win のプレビュー外枠が画面内に収まる")
    assert_eq(vbox.top, 0, "relative=win のプレビュー外枠の上端が 0 になる")
    assert_eq(vbox.bottom, vim.o.lines - vim.o.cmdheight,
      "relative=win のプレビュー外枠の下端がコマンドライン直前になる")

    picker:close()
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "relative=win のピッカーを閉じるとプレビューも閉じる")
  end

  local ok, err = pcall(run_tests)

  -- 後始末: ウィンドウを閉じてからバッファを削除し、設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- Picker のプレビュー外部クローズと孤立プレビュー掃除
----------------------------------------------------------------------
suite("picker.lua (プレビュー外部クローズ)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil

  local test_buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(test_buf, "preview_external_close.lua")
  vim.api.nvim_buf_set_lines(test_buf, 0, -1, false, { "external_1", "external_2" })
  vim.api.nvim_set_option_value("buflisted", true, { buf = test_buf })

  -- ピッカーを開いてプレビューを表示する
  local picker = Picker.new()
  picker:open()
  local picker_winid = picker.winid
  local picker_bufnr = picker.bufnr
  assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
    "外部クローズテスト用ピッカーが開く")
  picker:_on_preview()
  local preview_winid = picker.preview_winid
  local preview_bufnr = picker.preview_bufnr
  assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
    "外部クローズテスト用プレビューが開く")

  -- ピッカーを外部から閉じると WinClosed autocmd でプレビューも閉じる
  vim.api.nvim_win_close(picker_winid, true)
  assert_true(not vim.api.nvim_win_is_valid(preview_winid),
    "外部からピッカーを閉じるとプレビューも閉じる")
  assert_true(not vim.api.nvim_buf_is_valid(preview_bufnr),
    "外部からピッカーを閉じるとプレビューバッファも破棄される")
  assert_eq(vim.g.bufctl_preview_winid, nil, "外部クローズ後に preview winid がクリアされる")
  assert_eq(vim.g.bufctl_preview_bufnr, nil, "外部クローズ後に preview bufnr がクリアされる")
  if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
    vim.api.nvim_buf_delete(picker_bufnr, { force = true })
  end

  -- プレビューバッファだけが無効になった場合も掃除され、p で作り直せる
  local picker2 = Picker.new()
  picker2:open()
  local picker2_winid = picker2.winid
  local picker2_bufnr = picker2.bufnr
  assert_true(picker2_winid ~= nil and vim.api.nvim_win_is_valid(picker2_winid),
    "バッファ無効テスト用ピッカーが開く")
  picker2:_on_preview()
  local broken_preview_winid = picker2.preview_winid
  local broken_preview_bufnr = picker2.preview_bufnr
  assert_true(broken_preview_winid ~= nil and vim.api.nvim_win_is_valid(broken_preview_winid),
    "バッファ無効テスト用プレビューが開く")
  vim.api.nvim_buf_delete(broken_preview_bufnr, { force = true })
  assert_true(not vim.api.nvim_buf_is_valid(broken_preview_bufnr),
    "プレビューバッファだけを無効にできる")
  picker2:_on_preview()
  assert_true(not vim.api.nvim_win_is_valid(broken_preview_winid),
    "プレビューバッファが無効な場合は古いプレビューウィンドウを閉じる")
  assert_true(picker2.preview_winid ~= nil and vim.api.nvim_win_is_valid(picker2.preview_winid),
    "プレビューバッファ無効後も p で新しいプレビューを開ける")
  assert_true(picker2.preview_winid ~= broken_preview_winid,
    "プレビューが作り直される")
  picker2:close()
  if picker2_bufnr and vim.api.nvim_buf_is_valid(picker2_bufnr) then
    vim.api.nvim_buf_delete(picker2_bufnr, { force = true })
  end

  -- ピッカーウィンドウが無効な状態で Picker.new() を呼ぶと孤立プレビューを破棄する
  local orphan_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(orphan_buf, 0, -1, false, { "orphan_line" })
  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = orphan_buf })
  local orphan_win = vim.api.nvim_open_win(orphan_buf, false, {
    relative = 'editor',
    anchor = 'NW',
    row = 2,
    col = 2,
    width = 12,
    height = 1,
    style = 'minimal',
    border = 'none',
    focusable = false,
  })
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = 999999 -- 無効なピッカーウィンドウを模擬する
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_preview_winid = orphan_win
  vim.g.bufctl_preview_bufnr = orphan_buf
  vim.g.bufctl_preview_target_bufnr = orphan_buf
  vim.g.bufctl_preview_target_tick = 1
  local orphan_picker = Picker.new()
  assert_true(not vim.api.nvim_win_is_valid(orphan_win),
    "ピッカーウィンドウが無効なら Picker.new() で孤立プレビューが閉じられる")
  assert_true(not vim.api.nvim_buf_is_valid(orphan_buf),
    "孤立プレビューのバッファも破棄される")
  assert_eq(orphan_picker.preview_winid, nil, "孤立プレビュー掃除後に preview_winid がクリアされる")
  assert_eq(orphan_picker.preview_bufnr, nil, "孤立プレビュー掃除後に preview_bufnr がクリアされる")
  assert_eq(vim.g.bufctl_preview_winid, nil, "孤立プレビュー掃除後にグローバル winid がクリアされる")
  assert_eq(vim.g.bufctl_preview_bufnr, nil, "孤立プレビュー掃除後にグローバル bufnr がクリアされる")
  assert_eq(vim.g.bufctl_preview_target_bufnr, nil, "孤立プレビュー掃除後に対象バッファのグローバルがクリアされる")
  assert_eq(vim.g.bufctl_preview_target_tick, nil, "孤立プレビュー掃除後に changedtick のグローバルがクリアされる")

  -- 後始末: テスト用バッファ・設定・グローバルを元に戻す
  if vim.api.nvim_buf_is_valid(test_buf) then
    vim.api.nvim_buf_delete(test_buf, { force = true })
  end
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- Picker のプレビューフォーカス
----------------------------------------------------------------------
suite("picker.lua (プレビューフォーカス)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  local bufctl = require("bufctl")
  config.setup({})
  bufctl.setup()

  -- グローバルと既存ウィンドウ・guicursor を保存して後で元に戻す
  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_win_get_buf(orig_win)

  -- 他のバッファの listed 状態を保存して一時的に非表示にする
  local saved_listed = {}
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(bufnr) then
      saved_listed[bufnr] = vim.api.nvim_get_option_value("buflisted", { buf = bufnr })
      vim.api.nvim_set_option_value("buflisted", false, { buf = bufnr })
    end
  end

  -- テスト対象のバッファを用意する
  local target_a = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(target_a, "focus_a.lua")
  vim.api.nvim_buf_set_lines(target_a, 0, -1, false, { "focus_a_1", "focus_a_2" })
  vim.api.nvim_set_option_value("buflisted", true, { buf = target_a })

  local target_b = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(target_b, "focus_b.lua")
  vim.api.nvim_buf_set_lines(target_b, 0, -1, false, { "focus_b_1" })
  vim.api.nvim_set_option_value("buflisted", true, { buf = target_b })

  -- 元のウィンドウに target_a を表示し、カレントバッファ表示の対象にする
  vim.api.nvim_win_set_buf(orig_win, target_a)

  -- ピッカー関連のグローバルと guicursor を初期化する
  local function reset_globals()
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_pre_winid = nil
    vim.g.bufctl_help_winid = nil
    vim.g.bufctl_help_bufnr = nil
    vim.g.bufctl_preview_winid = nil
    vim.g.bufctl_preview_bufnr = nil
    vim.g.bufctl_preview_target_bufnr = nil
    vim.g.bufctl_preview_target_tick = nil
    vim.g.bufctl_orig_guicursor = nil
    vim.opt.guicursor = orig_guicursor
    vim.fn.win_gotoid(orig_win)
  end
  reset_globals()

  -- 指定バッファのローカルキーマップを実行する
  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  -- 指定バッファのノーマルマップを lhs -> map の表にする
  local function buf_normal_maps(bufnr)
    local maps = {}
    if not (bufnr and vim.api.nvim_buf_is_valid(bufnr)) then
      return maps
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      maps[map.lhs] = map
    end
    return maps
  end

  local function has_callback(maps, lhs)
    return type(maps[lhs]) == "table" and type(maps[lhs].callback) == "function"
  end

  local function find_row(picker, bufnr)
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        return i
      end
    end
    return nil
  end

  -- ピッカーの表示内容に指定文字列が含まれるか
  local function picker_content_has(picker, needle)
    if not (picker.bufnr and vim.api.nvim_buf_is_valid(picker.bufnr)) then
      return false
    end
    local lines = vim.api.nvim_buf_get_lines(picker.bufnr, 0, -1, false)
    return table.concat(lines, "\n"):find(needle, 1, true) ~= nil
  end

  -- ピッカー内の指定バッファ行の名前ハイライトグループを取得する
  local function picker_name_hl_for(picker, bufnr)
    if not (picker.bufnr and vim.api.nvim_buf_is_valid(picker.bufnr)) then
      return nil
    end
    local row
    for i, item in ipairs(picker.items) do
      if item.bufnr == bufnr then
        row = i - 1
        break
      end
    end
    if not row then
      return nil
    end
    local ns = vim.api.nvim_get_namespaces()["bufctl_icons"]
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(picker.bufnr, ns, 0, -1, { details = true })) do
      local hl = mark[4].hl_group
      if mark[2] == row and type(hl) == "string" and hl:match("^BufCtlName") then
        return hl
      end
    end
    return nil
  end

  -- 後片付け用にテストを1回分実行する
  local function with_picker(fn)
    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    local picker_bufnr = picker.bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "フォーカステスト用ピッカーが開く")
    fn(picker, picker_winid, picker_bufnr)
    -- 後始末: 残っているウィンドウとバッファを閉じる
    if picker_winid and vim.api.nvim_win_is_valid(picker_winid) then
      vim.api.nvim_win_close(picker_winid, true)
    end
    if picker.preview_winid and vim.api.nvim_win_is_valid(picker.preview_winid) then
      vim.api.nvim_win_close(picker.preview_winid, true)
    end
    if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
      vim.api.nvim_buf_delete(picker_bufnr, { force = true })
    end
    reset_globals()
  end

  -- プレビューにフォーカスがある状態で Picker:close() する
  with_picker(function(picker, picker_winid, picker_bufnr)
    assert_true(run_buf_map(picker_bufnr, "p"), "close テスト用に p でプレビューを開く")
    local preview_winid = picker.preview_winid
    assert_true(run_buf_map(picker_bufnr, "P"), "close テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "close テストではプレビューがカレント")
    picker:close()
    assert_true(not vim.api.nvim_win_is_valid(picker_winid),
      "プレビューフォーカス中の close() でピッカーも閉じる")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューフォーカス中の close() でプレビューも閉じる")
    assert_eq(vim.api.nvim_get_current_win(), orig_win,
      "プレビューフォーカス中の close() 後は元のウィンドウへフォーカスが戻る")
    assert_eq(vim.g.bufctl_preview_winid, nil, "close() 後に preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil, "close() 後に preview bufnr がクリアされる")
    assert_eq(vim.g.bufctl_pre_winid, nil, "close() 後に pre_winid グローバルがクリアされる")
    assert_eq(vim.o.guicursor, orig_guicursor, "プレビューフォーカス中の close() 後も guicursor が元に戻る")
  end)

  -- プレビューにフォーカスがある状態でピッカーを外部クローズする (WinClosed 経路)
  with_picker(function(picker, picker_winid, picker_bufnr)
    assert_true(run_buf_map(picker_bufnr, "p"), "外部クローズテスト用に p でプレビューを開く")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(run_buf_map(picker_bufnr, "P"), "外部クローズテスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "外部クローズテストではプレビューがカレント")
    vim.api.nvim_win_close(picker_winid, true)
    assert_true(not vim.api.nvim_win_is_valid(picker_winid),
      "外部クローズでピッカーが閉じる")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューフォーカス中の外部クローズでプレビューも閉じる")
    assert_true(not vim.api.nvim_buf_is_valid(preview_bufnr),
      "プレビューフォーカス中の外部クローズでプレビューバッファも破棄される")
    assert_eq(vim.api.nvim_get_current_win(), orig_win,
      "プレビューフォーカス中の外部クローズ後は元のウィンドウへフォーカスが戻る")
    assert_eq(vim.g.bufctl_preview_winid, nil,
      "プレビューフォーカス中の外部クローズ後に preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil,
      "プレビューフォーカス中の外部クローズ後に preview bufnr がクリアされる")
    assert_eq(picker.preview_winid, nil, "外部クローズ後に Picker の preview_winid がクリアされる")
    assert_eq(picker.winid, nil, "外部クローズ後に Picker の winid がクリアされる")
    assert_eq(vim.g.bufctl_pre_winid, nil, "プレビューフォーカス中の外部クローズ後に pre_winid グローバルがクリアされる")
  end)

  -- プレビューフォーカスから新しい Picker を作り直すと pre_winid にプレビューを採用しない
  with_picker(function(picker, picker_winid, picker_bufnr)
    assert_true(run_buf_map(picker_bufnr, "p"), "pre_winid テスト用に p でプレビューを開く")
    local preview_winid = picker.preview_winid
    assert_true(run_buf_map(picker_bufnr, "P"), "pre_winid テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "pre_winid テストではプレビューがカレント")
    local next_picker = Picker.new()
    assert_true(next_picker.pre_winid ~= preview_winid,
      "プレビューフォーカスから作成した Picker の pre_winid にプレビューを採用しない")
    assert_eq(next_picker.pre_winid, orig_win,
      "プレビューフォーカスから作成した Picker の pre_winid は元の通常ウィンドウになる")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューフォーカス中の Picker.new() でプレビューが閉じる")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューフォーカス中の Picker.new() でピッカーへフォーカスが戻る")
    -- そのまま open() してもピッカーは閉じず、カレントバッファの下線表示が残る
    next_picker:open()
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "プレビューフォーカスから open() してもピッカーは閉じない")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューフォーカスから open() するとピッカーがカレントになる")
    assert_true(picker_content_has(next_picker, "focus_a.lua"),
      "プレビューフォーカスから open() した後もカレントバッファ行が残る")
    assert_eq(picker_name_hl_for(next_picker, target_a), "BufCtlNameNormalCurrentModified",
      "プレビューフォーカスから open() した後もカレント(変更あり)バッファは下線+黄色グループになる")
  end)

  -- プレビューフォーカス中の M.open() のフォーカス・状態とトグル動作
  with_picker(function(picker, picker_winid, picker_bufnr)
    assert_true(run_buf_map(picker_bufnr, "p"), "M.open テスト用に p でプレビューを開く")
    local preview_winid = picker.preview_winid
    assert_true(run_buf_map(picker_bufnr, "P"), "M.open テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "M.open テストではプレビューがカレント")
    local open_ok, open_err = pcall(bufctl.open)
    assert_true(open_ok, "プレビューフォーカス中の M.open() がエラーにならない"
      .. (open_ok and "" or (": " .. vim.inspect(open_err))))
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "プレビューフォーカス中の M.open() でピッカーは閉じない")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューフォーカス中の M.open() でピッカーへフォーカスが移る")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューフォーカス中の M.open() でプレビューが閉じる")
    assert_eq(vim.g.bufctl_preview_winid, nil,
      "プレビューフォーカス中の M.open() 後にグローバルの preview winid がクリアされる")
    assert_eq(vim.g.bufctl_preview_bufnr, nil,
      "プレビューフォーカス中の M.open() 後にグローバルの preview bufnr がクリアされる")
    assert_true(picker_content_has(picker, "focus_a.lua"),
      "プレビューフォーカス中の M.open() 後もカレントバッファ行が残る")
    assert_eq(picker_name_hl_for(picker, target_a), "BufCtlNameNormalCurrentModified",
      "プレビューフォーカス中の M.open() 後もカレント(変更あり)バッファは下線+黄色グループになる")
    -- ピッカーにフォーカスがある状態で再度 M.open() するとトグルで閉じる
    bufctl.open()
    assert_true(not vim.api.nvim_win_is_valid(picker_winid),
      "ピッカーフォーカス中の M.open() でピッカーが閉じる")
    assert_eq(vim.api.nvim_get_current_win(), orig_win,
      "M.open() でピッカーを閉じると元のウィンドウへフォーカスが戻る")
  end)

  -- 複数の通常ウィンドウがある状態でもプレビューフォーカスから元の pre_winid を引き継ぐ
  do
    vim.fn.win_gotoid(orig_win)
    vim.cmd("split")
    local second_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(second_win, target_b)
    -- second_win を起点に開いたピッカーの pre_winid が保存される
    bufctl.open()
    local picker_winid = vim.g.bufctl_winid
    local picker_bufnr = vim.g.bufctl_bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "複数ウィンドウテスト用ピッカーが開く")
    assert_eq(vim.g.bufctl_pre_winid, second_win,
      "ピッカー表示中は元の pre_winid がグローバルに保存される")
    assert_true(run_buf_map(picker_bufnr, "p"), "複数ウィンドウテスト用に p でプレビューを開く")
    assert_true(run_buf_map(picker_bufnr, "P"), "複数ウィンドウテスト用に P でプレビューへ移る")
    local preview_winid = vim.g.bufctl_preview_winid
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "複数ウィンドウテストではプレビューがカレント")
    local multi_open_ok, multi_open_err = pcall(bufctl.open)
    assert_true(multi_open_ok, "複数ウィンドウでのプレビューフォーカス中の M.open() がエラーにならない"
      .. (multi_open_ok and "" or (": " .. vim.inspect(multi_open_err))))
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "複数ウィンドウでのプレビューフォーカス中の M.open() でピッカーは閉じない")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "複数ウィンドウでのプレビューフォーカス中の M.open() でピッカーへフォーカスが移る")
    assert_eq(vim.g.bufctl_pre_winid, second_win,
      "複数ウィンドウでもプレビューフォーカスからの M.open() で元の pre_winid を引き継ぐ")
    -- Enter で元のウィンドウ (先頭の通常ウィンドウではない second_win) へ戻る
    assert_true(run_buf_map(picker_bufnr, "<CR>"), "<Enter> のキーマップが登録されている")
    assert_eq(vim.api.nvim_get_current_win(), second_win,
      "複数通常ウィンドウでもプレビューフォーカスからの Enter は元のウィンドウへ戻る")
    -- 後始末: 追加したウィンドウとピッカーバッファを片付ける
    if picker_bufnr and vim.api.nvim_buf_is_valid(picker_bufnr) then
      vim.api.nvim_buf_delete(picker_bufnr, { force = true })
    end
    if vim.api.nvim_win_is_valid(second_win) and second_win ~= orig_win then
      vim.api.nvim_win_close(second_win, true)
    end
    reset_globals()
  end

  -- プレビューウィンドウは有効だがバッファだけ無効な状態で M.open() してもピッカーが閉じない
  with_picker(function(picker, picker_winid, picker_bufnr)
    assert_true(run_buf_map(picker_bufnr, "p"), "バッファ無効テスト用に p でプレビューを開く")
    local preview_winid = picker.preview_winid
    local preview_bufnr = picker.preview_bufnr
    assert_true(run_buf_map(picker_bufnr, "P"), "バッファ無効テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "バッファ無効テストではプレビューがカレント")
    -- プレビューウィンドウを残したまま表示バッファを差し替える
    -- (元のプレビューバッファは bufhidden=wipe により無効になる)
    vim.api.nvim_win_set_buf(preview_winid, target_b)
    if vim.api.nvim_buf_is_valid(preview_bufnr) then
      vim.api.nvim_buf_delete(preview_bufnr, { force = true })
    end
    assert_true(vim.api.nvim_win_is_valid(preview_winid),
      "プレビューウィンドウは有効なまま")
    assert_true(not vim.api.nvim_buf_is_valid(preview_bufnr),
      "プレビューバッファだけが無効になる")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "バッファ差し替え後もプレビューがカレント")
    local broken_open_ok, broken_open_err = pcall(bufctl.open)
    assert_true(broken_open_ok, "プレビューバッファ無効中の M.open() がエラーにならない"
      .. (broken_open_ok and "" or (": " .. vim.inspect(broken_open_err))))
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "プレビューバッファ無効中の M.open() でピッカーが閉じない")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューバッファ無効中の M.open() でフォーカスがピッカーへ戻る")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューバッファ無効中の M.open() でプレビューウィンドウが閉じる")
    assert_eq(vim.g.bufctl_pre_winid, orig_win,
      "プレビューバッファ無効中の M.open() 後も元の pre_winid が引き継がれる")
  end)

  -- プレビューフォーカス中の <leader>b トグル動作
  with_picker(function(picker, picker_winid, picker_bufnr)
    local open_map = vim.fn.maparg("<leader>b", "n", false, true)
    assert_true(type(open_map) == "table" and type(open_map.callback) == "function",
      "<leader>b のコールバックが登録されている")
    if not (type(open_map) == "table" and type(open_map.callback) == "function") then
      return
    end
    assert_true(run_buf_map(picker_bufnr, "p"), "<leader>b テスト用に p でプレビューを開く")
    local preview_winid = picker.preview_winid
    assert_true(run_buf_map(picker_bufnr, "P"), "<leader>b テスト用に P でプレビューへ移る")
    assert_eq(vim.api.nvim_get_current_win(), preview_winid,
      "<leader>b テストではプレビューがカレント")
    open_map.callback()
    assert_true(vim.api.nvim_win_is_valid(picker_winid),
      "プレビューフォーカス中の <leader>b でピッカーは閉じない")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "プレビューフォーカス中の <leader>b でピッカーへフォーカスが移る")
    assert_true(not vim.api.nvim_win_is_valid(preview_winid),
      "プレビューフォーカス中の <leader>b でプレビューが閉じる")
    assert_true(picker_content_has(picker, "focus_a.lua"),
      "プレビューフォーカス中の <leader>b 後もカレントバッファ行が残る")
    assert_eq(picker_name_hl_for(picker, target_a), "BufCtlNameNormalCurrentModified",
      "プレビューフォーカス中の <leader>b 後もカレント(変更あり)バッファは下線+黄色グループになる")
    -- ピッカーにフォーカスがある状態で再度 <leader>b するとトグルで閉じる
    open_map.callback()
    assert_true(not vim.api.nvim_win_is_valid(picker_winid),
      "ピッカーフォーカス中の <leader>b でピッカーが閉じる")
    assert_eq(vim.api.nvim_get_current_win(), orig_win,
      "<leader>b でピッカーを閉じると元のウィンドウへフォーカスが戻る")
  end)

  -- filetype 設定後に ftplugin が設定したバッファローカルマップを残す
  local ft_target = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(ft_target, "focus_ft_target.lua")
  vim.api.nvim_buf_set_lines(ft_target, 0, -1, false, { "ft_1", "ft_2" })
  vim.api.nvim_set_option_value("buflisted", true, { buf = ft_target })
  vim.api.nvim_set_option_value("filetype", "bufctlft", { buf = ft_target })

  -- ftplugin を模擬する FileType autocmd を登録する
  local ft_group = vim.api.nvim_create_augroup("bufctl_test_ftplugin", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = ft_group,
    pattern = "bufctlft",
    callback = function(args)
      if not vim.api.nvim_buf_is_valid(args.buf) then
        return
      end
      vim.api.nvim_buf_set_keymap(args.buf, "n", "Z", "", {
        noremap = true,
        callback = function() end,
      })
      vim.api.nvim_buf_set_keymap(args.buf, "n", "X", "", {
        noremap = true,
        callback = function() end,
      })
    end,
  })

  with_picker(function(picker, picker_winid, picker_bufnr)
    local row = find_row(picker, ft_target)
    assert_true(row ~= nil, "filetype テスト用バッファが一覧に含まれる")
    if row then
      vim.api.nvim_win_set_cursor(picker_winid, { row, 0 })
    end
    assert_true(run_buf_map(picker_bufnr, "p"), "filetype テスト用に p でプレビューを開く")
    local preview_bufnr = picker.preview_bufnr
    local maps = buf_normal_maps(preview_bufnr)
    assert_true(has_callback(maps, "Z"), "filetype 設定後に ftplugin が設定したマップ Z がある")
    assert_true(has_callback(maps, "X"), "filetype 設定後に ftplugin が設定したマップ X がある")
    assert_true(has_callback(maps, "p"), "プレビューに定義キー p が登録されている")
    assert_true(has_callback(maps, "P"), "プレビューに定義キー P が登録されている")

    -- キー設定を変更して再設定しても ftplugin マップは残り、古いキーだけが消える
    config.setup({ keymaps = { preview = "K", preview_focus = "L" } })
    picker:_setup_keymaps()
    maps = buf_normal_maps(preview_bufnr)
    assert_true(has_callback(maps, "Z"), "キー再設定後も ftplugin マップ Z が残る")
    assert_true(has_callback(maps, "X"), "キー再設定後も ftplugin マップ X が残る")
    assert_true(has_callback(maps, "K"), "キー再設定でプレビューに新しい preview キー K が登録される")
    assert_true(has_callback(maps, "L"), "キー再設定でプレビューに新しい preview_focus キー L が登録される")
    assert_eq(maps["p"], nil, "キー再設定でプレビューの古いキー p が残らない")
    assert_eq(maps["P"], nil, "キー再設定でプレビューの古いキー P が残らない")

    -- _render_preview による再描画後も ftplugin マップが残る
    if row then
      picker:_render_preview(picker.items[row])
    end
    maps = buf_normal_maps(preview_bufnr)
    assert_true(has_callback(maps, "Z"), "_render_preview 後も ftplugin マップ Z が残る")
    assert_true(has_callback(maps, "X"), "_render_preview 後も ftplugin マップ X が残る")
    assert_true(has_callback(maps, "K"), "_render_preview 後も新しい preview キー K が登録されている")
    assert_true(has_callback(maps, "L"), "_render_preview 後も新しい preview_focus キー L が登録されている")
    assert_eq(maps["p"], nil, "_render_preview 後にプレビューの古いキー p が残らない")
    assert_eq(maps["P"], nil, "_render_preview 後にプレビューの古いキー P が残らない")

    pcall(vim.api.nvim_del_augroup_by_id, ft_group)
    if vim.api.nvim_buf_is_valid(ft_target) then
      vim.api.nvim_buf_delete(ft_target, { force = true })
    end
    config.setup({})
    bufctl.setup()
  end)

  -- 後始末: テスト用バッファ・元の listed 状態・設定・グローバルを元に戻す
  reset_globals()
  if vim.api.nvim_buf_is_valid(orig_buf) then
    vim.api.nvim_win_set_buf(orig_win, orig_buf)
  end
  for _, bufnr in ipairs({ target_b, target_a }) do
    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end
  end
  for bufnr, listed in pairs(saved_listed) do
    if vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_set_option_value("buflisted", listed, { buf = bufnr })
    end
  end
  config.setup({})
  bufctl.setup()
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  vim.fn.win_gotoid(orig_win)
end)

----------------------------------------------------------------------
-- :BufCtl コマンドと <leader>b キーマップ
----------------------------------------------------------------------
suite("コマンド・キーマップ", function()
  -- <leader>b キーマップは setup() で登録されるため事前に呼ぶ
  require("bufctl").setup()

  local commands = vim.api.nvim_get_commands({})
  assert_eq(type(commands.BufCtl), "table", ":BufCtl コマンドが登録されている")

  local map = vim.fn.maparg("<leader>b", "n")
  assert_true(map ~= "", "<leader>b キーマップが登録されている")

  -- keymaps.open を変更して再 setup すると前回のマップが削除される
  require("bufctl").setup({ keymaps = { open = "<leader>p" } })
  assert_eq(vim.fn.maparg("<leader>b", "n"), "", "再 setup で前回の <leader>b マップが削除される")
  assert_true(vim.fn.maparg("<leader>p", "n") ~= "", "新しい <leader>p マップが登録される")

  -- 後始末: デフォルトに戻すと古いマップが消えてデフォルトが復活する
  require("bufctl").setup()
  assert_eq(vim.fn.maparg("<leader>p", "n"), "", "デフォルトに戻すと <leader>p マップが削除される")
  assert_true(vim.fn.maparg("<leader>b", "n") ~= "", "デフォルトに戻すと <leader>b マップが再登録される")
end)

----------------------------------------------------------------------
-- ヘルスチェック (health.lua)
----------------------------------------------------------------------
suite("health.lua", function()
  local ok, health = pcall(require, "bufctl.health")
  assert_true(ok, "require('bufctl.health') がエラーなく完了する")
  if ok then
    assert_eq(type(health.check), "function", "health.check が存在する")
    -- ヘッドレス環境でも check() がエラーで落ちないことを確認する
    -- Neovim 0.9.5 の vim.health.start() は :checkhealth の実行コンテキスト外では
    -- Vimscript の s:output が未定義になりエラーになるため、0.10 以降でのみ実 API を直接呼ぶ
    if vim.fn.has("nvim-0.10") == 1 then
      local check_ok, check_err = pcall(health.check)
      assert_true(check_ok, "check() がエラーなく実行できる" .. (check_ok and "" or (": " .. vim.inspect(check_err))))
    end

    -- 呼び出し内容を記録する vim.health のモックを作る
    local function make_mock()
      local calls = { start = {}, ok = {}, info = {}, error = {} }
      local mock = {}
      for _, name in ipairs({ "start", "ok", "info", "error" }) do
        mock[name] = function(msg)
          table.insert(calls[name], msg)
        end
      end
      return mock, calls
    end

    -- 呼び出し一覧の中に指定文字列を含むメッセージがあるか探す
    local function has_message(messages, needle)
      for _, msg in ipairs(messages) do
        if type(msg) == "string" and msg:find(needle, 1, true) then
          return true
        end
      end
      return false
    end

    -- 元の状態を保存してテスト後に戻せるようにする
    local orig_health = vim.health
    local orig_version = vim.version
    local orig_config = package.loaded["bufctl.config"]
    if orig_config == nil then
      orig_config = require("bufctl.config")
    end

    -- 正常時: ok が呼ばれ error は呼ばれない
    local mock, calls = make_mock()
    vim.health = mock
    local normal_ok, normal_err = pcall(health.check)
    assert_true(normal_ok, "モック環境で check() がエラーなく実行できる" .. (normal_ok and "" or (": " .. vim.inspect(normal_err))))
    assert_eq(#calls.start, 1, "正常時に start が1回呼ばれる")
    assert_true(#calls.ok > 0, "正常時は ok が呼ばれる")
    assert_eq(#calls.error, 0, "正常時は error が呼ばれない")

    -- バージョン不足時: error が呼ばれる
    mock, calls = make_mock()
    vim.health = mock
    vim.version = function()
      return { major = 0, minor = 9, patch = 4 }
    end
    local old_ok, old_err = pcall(health.check)
    assert_true(old_ok, "バージョン不足時も check() がエラーで落ちない" .. (old_ok and "" or (": " .. vim.inspect(old_err))))
    assert_true(has_message(calls.error, "too old"), "バージョン不足時は error が呼ばれる")
    vim.version = orig_version

    -- 設定欠損時: error が呼ばれる
    mock, calls = make_mock()
    vim.health = mock
    package.loaded["bufctl.config"] = {
      get = function()
        return { icons = {}, window = {} }
      end,
    }
    local missing_ok, missing_err = pcall(health.check)
    assert_true(missing_ok, "設定欠損時も check() がエラーで落ちない" .. (missing_ok and "" or (": " .. vim.inspect(missing_err))))
    assert_true(has_message(calls.error, "configuration is incomplete"), "設定欠損時は error が呼ばれる")
    package.loaded["bufctl.config"] = orig_config

    -- vim.health の API が欠けている場合は安全に return する
    vim.health = { start = function() end }
    local partial_ok, partial_err = pcall(health.check)
    assert_true(partial_ok, "health API 欠損時も check() がエラーで落ちない" .. (partial_ok and "" or (": " .. vim.inspect(partial_err))))

    -- 後始末: 元の状態に戻す
    vim.health = orig_health
    vim.version = orig_version
    package.loaded["bufctl.config"] = orig_config
  end
end)

----------------------------------------------------------------------
-- vimdoc ヘルプ (doc/bufctl.txt)
----------------------------------------------------------------------
----------------------------------------------------------------------
-- 各フロートウィンドウのタイトル
----------------------------------------------------------------------
suite("picker.lua (ウィンドウタイトル)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")
  config.setup({})

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  vim.g.bufctl_bufnr = nil
  vim.g.bufctl_winid = nil
  vim.g.bufctl_pre_winid = nil
  vim.g.bufctl_help_winid = nil
  vim.g.bufctl_help_bufnr = nil
  vim.g.bufctl_preview_winid = nil
  vim.g.bufctl_preview_bufnr = nil
  vim.g.bufctl_preview_target_bufnr = nil
  vim.g.bufctl_preview_target_tick = nil
  vim.g.bufctl_orig_guicursor = nil
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  -- nvim_win_get_config の title はチャンク配列なので文字列に結合する
  local function title_text(winid)
    local title = win_config(winid).title
    if type(title) == "string" then
      return title
    end
    if type(title) ~= "table" then
      return ""
    end
    local parts = {}
    for _, chunk in ipairs(title) do
      if type(chunk) == "string" then
        parts[#parts + 1] = chunk
      elseif type(chunk) == "table" and type(chunk[1]) == "string" then
        parts[#parts + 1] = chunk[1]
      end
    end
    return table.concat(parts)
  end

  local function assert_title(winid, expected, label)
    assert_eq(title_text(winid), expected, label .. " のタイトルが " .. expected)
    assert_eq(win_config(winid).title_pos, "left",
      label .. " の title_pos が left")
  end

  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  local function run_tests()
    config.setup({ window = { border = "rounded" } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    local target_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target_buf, "title_target.lua")
    vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "title_1", "title_2" })
    vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

    local picker = Picker.new()
    picker:open()
    local picker_winid = picker.winid
    local picker_bufnr = picker.bufnr
    assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
      "タイトルテスト用ピッカーが開く")
    assert_title(picker_winid, " BufCtl ", "ピッカー")

    -- ヘルプを開くとタイトルが設定される
    assert_true(run_buf_map(picker_bufnr, "g?"), "タイトルテスト用に g? でヘルプが開く")
    local help_winid = picker.help_winid
    local help_bufnr = picker.help_bufnr
    assert_true(help_winid ~= nil and vim.api.nvim_win_is_valid(help_winid),
      "タイトルテスト用ヘルプウィンドウが開く")
    assert_title(help_winid, " BufCtl Help ", "ヘルプ")
    assert_true(run_buf_map(help_bufnr, "q"), "ヘルプを q で閉じられる")
    assert_eq(vim.api.nvim_get_current_win(), picker_winid, "ヘルプを閉じるとピッカーへ戻る")

    -- ヘルプを閉じて再度開く (作り直す) 経路でもタイトルが付く
    assert_true(run_buf_map(picker_bufnr, "g?"), "再作成テスト用に g? でヘルプが再度開く")
    local help_winid2 = picker.help_winid
    assert_true(help_winid2 ~= nil and vim.api.nvim_win_is_valid(help_winid2),
      "再作成後のヘルプウィンドウが開く")
    assert_true(help_winid2 ~= help_winid, "ヘルプウィンドウが作り直される")
    assert_title(help_winid2, " BufCtl Help ", "再作成後のヘルプ")
    assert_true(run_buf_map(picker.help_bufnr, "q"), "再作成後のヘルプを q で閉じられる")

    -- プレビューを開くとタイトルが設定される
    local target_row
    for i, item in ipairs(picker.items) do
      if item.bufnr == target_buf then
        target_row = i
      end
    end
    assert_true(target_row ~= nil, "タイトルテストの対象バッファが一覧に含まれる")
    if target_row then
      vim.api.nvim_win_set_cursor(picker_winid, { target_row, 0 })
    end
    picker:_on_preview()
    local preview_winid = picker.preview_winid
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "タイトルテスト用プレビューが開く")
    assert_title(preview_winid, " BufCtl Preview ", "プレビュー")

    -- プレビューの再描画 (nvim_win_set_config) 後もタイトルが維持される
    picker:_update_preview()
    assert_title(preview_winid, " BufCtl Preview ", "再描画後のプレビュー")

    -- ピッカーを再表示 (nvim_win_set_config) してもタイトルが維持される
    vim.fn.win_gotoid(orig_win)
    local reopened = Picker.new()
    reopened:open()
    assert_eq(vim.api.nvim_get_current_win(), picker_winid,
      "再表示で既存ピッカーにフォーカスが戻る")
    assert_title(picker_winid, " BufCtl ", "再表示後のピッカー")
    assert_true(preview_winid ~= nil and vim.api.nvim_win_is_valid(preview_winid),
      "再表示後もプレビューが開いている")
    assert_title(preview_winid, " BufCtl Preview ", "再表示後のプレビュー")
    reopened:close()
  end

  local ok, err = pcall(run_tests)

  -- 後始末: 追加されたウィンドウ・バッファを閉じて設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- ヘルプウィンドウの配置計算
----------------------------------------------------------------------
suite("picker.lua (ヘルプ配置計算)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local created_wins = {}
  local created_bufs = {}

  local function make_picker_window(row, col, width, height, border, anchor)
    local bufnr = vim.api.nvim_create_buf(false, true)
    table.insert(created_bufs, bufnr)
    local winid = vim.api.nvim_open_win(bufnr, false, {
      relative = "editor",
      anchor = anchor or "NW",
      row = row,
      col = col,
      width = width,
      height = height,
      style = "minimal",
      border = border or "none",
      focusable = false,
    })
    table.insert(created_wins, winid)
    return winid, bufnr
  end

  local function open_help_window(geo, border)
    local bufnr = vim.api.nvim_create_buf(false, true)
    table.insert(created_bufs, bufnr)
    local winid = vim.api.nvim_open_win(bufnr, false, {
      relative = "editor",
      anchor = "NW",
      row = geo.row,
      col = geo.col,
      width = geo.width,
      height = geo.height,
      style = "minimal",
      border = border,
      focusable = false,
    })
    table.insert(created_wins, winid)
    return winid, bufnr
  end

  local function close_pair(winid, bufnr)
    if winid and vim.api.nvim_win_is_valid(winid) then
      vim.api.nvim_win_close(winid, true)
    end
    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end
  end

  local function border_thickness(border)
    local t = { top = 0, right = 0, bottom = 0, left = 0 }
    if type(border) ~= "table" then
      if border == nil or border == "none" or border == "" then
        return t
      elseif border == "shadow" then
        t.right, t.bottom = 1, 1
        return t
      end
      return { top = 1, right = 1, bottom = 1, left = 1 }
    end
    if #border == 0 then
      return t
    end
    -- 実装と同じく 8/4/2/1 要素のテーブルを繰り返し展開して扱う
    local function side_at(index)
      return border[((index - 1) % #border) + 1]
    end
    local function visible(side)
      if type(side) == "table" then
        side = side[1]
      end
      return type(side) == "string" and side ~= ""
    end
    t.top = visible(side_at(2)) and 1 or 0
    t.right = visible(side_at(4)) and 1 or 0
    t.bottom = visible(side_at(6)) and 1 or 0
    t.left = visible(side_at(8)) and 1 or 0
    return t
  end

  local function window_outer_box(winid)
    local wcfg = win_config(winid)
    local pos = vim.api.nvim_win_get_position(winid)
    local t = border_thickness(wcfg.border)
    return {
      left = pos[2],
      right = pos[2] + wcfg.width + t.left + t.right,
      top = pos[1],
      bottom = pos[1] + wcfg.height + t.top + t.bottom,
      width = wcfg.width,
      height = wcfg.height,
    }
  end

  -- 下寄り anchor のピッカーは位置を設定値と anchor から求める
  local function picker_outer_box(winid)
    local pcfg = win_config(winid)
    local t = border_thickness(pcfg.border)
    local outer_width = pcfg.width + t.left + t.right
    local outer_height = pcfg.height + t.top + t.bottom
    local left = pcfg.col
    if pcfg.anchor == "NE" or pcfg.anchor == "SE" then
      left = left - outer_width
    end
    left = math.max(0, math.min(vim.o.columns - outer_width, left))
    local top, bottom
    if pcfg.anchor == "SW" or pcfg.anchor == "SE" then
      bottom = pcfg.row
      top = bottom - outer_height
    else
      top = pcfg.row
      bottom = top + outer_height
    end
    return {
      left = left,
      right = left + outer_width,
      top = top,
      bottom = bottom,
    }
  end

  local function run_tests()
    config.setup({ window = { border = "rounded" } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    -- ピッカーが左側なら右隣に隙間なく配置され、上端が揃う (NW)
    local right_win, right_buf = make_picker_window(3, 2, 12, 4, "rounded", "NW")
    local right_pbox = window_outer_box(right_win)
    local right_geo = Picker._help_geometry(right_win, 15, 5)
    assert_true(right_geo ~= nil, "収まる画面ではヘルプ配置が計算できる")
    if right_geo then
      local hwin, hbuf = open_help_window(right_geo, "rounded")
      local hbox = window_outer_box(hwin)
      assert_eq(hbox.left, right_pbox.right,
        "ピッカーが左側ならヘルプ外枠が隙間なく右隣に隣接する")
      assert_true(hbox.left >= right_pbox.right, "右隣配置でピッカー外枠と重ならない")
      assert_eq(hbox.top, right_pbox.top, "NW ピッカーではヘルプ外枠の上端が揃う")
      assert_eq(hbox.height, right_geo.height, "ヘルプの内寸高さが geometry と一致する")
      close_pair(hwin, hbuf)
    end
    close_pair(right_win, right_buf)

    -- ピッカーが右側なら左隣に隙間なく配置される
    local left_win, left_buf = make_picker_window(3, 64, 12, 4, "rounded", "NW")
    local left_pbox = window_outer_box(left_win)
    local left_geo = Picker._help_geometry(left_win, 15, 5)
    assert_true(left_geo ~= nil, "ピッカーが右側でもヘルプ配置が計算できる")
    if left_geo then
      local hwin, hbuf = open_help_window(left_geo, "rounded")
      local hbox = window_outer_box(hwin)
      assert_eq(hbox.right, left_pbox.left,
        "ピッカーが右側ならヘルプ外枠が隙間なく左隣に隣接する")
      assert_true(hbox.right <= left_pbox.left, "左隣配置でピッカー外枠と重ならない")
      close_pair(hwin, hbuf)
    end
    close_pair(left_win, left_buf)

    -- 左右の残り幅が同数なら右側に配置される
    local tie_win, tie_buf = make_picker_window(3, 33, 12, 4, "rounded", "NW")
    local tie_pbox = window_outer_box(tie_win)
    local tie_geo = Picker._help_geometry(tie_win, 15, 5)
    assert_true(tie_geo ~= nil, "左右同数の画面でもヘルプ配置が計算できる")
    if tie_geo then
      local hwin, hbuf = open_help_window(tie_geo, "rounded")
      local hbox = window_outer_box(hwin)
      assert_eq(hbox.left, tie_pbox.right, "左右の残り幅が同数なら右隣に配置される")
      close_pair(hwin, hbuf)
    end
    close_pair(tie_win, tie_buf)

    -- 下寄り anchor ではヘルプ外枠の下端がピッカー外枠の下端に揃う
    local bottom_win, bottom_buf = make_picker_window(23, 2, 12, 4, "rounded", "SW")
    local bottom_pbox = picker_outer_box(bottom_win)
    local bottom_geo = Picker._help_geometry(bottom_win, 15, 5)
    assert_true(bottom_geo ~= nil, "SW ピッカーでもヘルプ配置が計算できる")
    if bottom_geo then
      local hwin, hbuf = open_help_window(bottom_geo, "rounded")
      local hbox = window_outer_box(hwin)
      assert_eq(hbox.bottom, bottom_pbox.bottom,
        "SW ピッカーではヘルプ外枠の下端が揃う")
      assert_eq(hbox.left, bottom_pbox.right, "SW ピッカーでも右隣に隣接する")
      close_pair(hwin, hbuf)
    end
    close_pair(bottom_win, bottom_buf)

    -- タブライン・ステータスライン表示時は利用可能領域へクランプされる
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    local clamp_win, clamp_buf = make_picker_window(23, 2, 12, 4, "rounded", "SW")
    local clamp_geo = Picker._help_geometry(clamp_win, 15, 5)
    assert_true(clamp_geo ~= nil, "余白表示時もヘルプ配置が計算できる")
    if clamp_geo then
      local hwin, hbuf = open_help_window(clamp_geo, "rounded")
      local hbox = window_outer_box(hwin)
      assert_true(hbox.top >= 1, "ヘルプ外枠がタブライン行に重ならない")
      assert_eq(hbox.bottom, 24 - vim.o.cmdheight - 1,
        "下寄りピッカーでもヘルプ外枠がステータスライン直前にクランプされる")
      close_pair(hwin, hbuf)
    end
    close_pair(clamp_win, clamp_buf)

    -- ボーダーの太さに追従する (double は上下左右1セル)
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    config.setup({ window = { border = "double" } })
    local double_win, double_buf = make_picker_window(3, 2, 12, 4, "rounded", "NW")
    local double_pbox = window_outer_box(double_win)
    local double_geo = Picker._help_geometry(double_win, 15, 5)
    assert_true(double_geo ~= nil, "double ボーダーでもヘルプ配置が計算できる")
    if double_geo then
      local hwin, hbuf = open_help_window(double_geo, "double")
      local hbox = window_outer_box(hwin)
      assert_eq(hbox.left, double_pbox.right,
        "double ボーダーでもヘルプ外枠が隙間なく隣接する")
      assert_true(hbox.left >= double_pbox.right,
        "double ボーダーでもピッカー外枠と重ならない")
      close_pair(hwin, hbuf)
    end
    close_pair(double_win, double_buf)

    -- 左右非対称な shadow ボーダーでも外枠が重ならない
    config.setup({ window = { border = "shadow" } })
    local shadow_win, shadow_buf = make_picker_window(3, 2, 12, 4, "rounded", "NW")
    local shadow_pbox = window_outer_box(shadow_win)
    local shadow_geo = Picker._help_geometry(shadow_win, 15, 5)
    assert_true(shadow_geo ~= nil, "shadow ボーダーでもヘルプ配置が計算できる")
    if shadow_geo then
      local hwin, hbuf = open_help_window(shadow_geo, "shadow")
      local hbox = window_outer_box(hwin)
      assert_eq(hbox.left, shadow_pbox.right,
        "shadow ボーダーでもヘルプ外枠が隙間なく隣接する")
      assert_true(hbox.left >= shadow_pbox.right,
        "shadow ボーダーでもピッカー外枠と重ならない")
      close_pair(hwin, hbuf)
    end
    close_pair(shadow_win, shadow_buf)

    -- 極端に狭い画面では画面内に収まるようクランプされる
    config.setup({ window = { border = "rounded" } })
    vim.o.columns = 20
    vim.o.lines = 24
    local narrow_win, narrow_buf = make_picker_window(3, 0, 15, 4, "rounded", "NW")
    local narrow_geo = Picker._help_geometry(narrow_win, 8, 5)
    assert_true(narrow_geo ~= nil, "狭い画面でもヘルプ配置が計算できる")
    if narrow_geo then
      local hwin, hbuf = open_help_window(narrow_geo, "rounded")
      local hbox = window_outer_box(hwin)
      assert_true(hbox.left >= 0 and hbox.right <= 20,
        "狭い画面でもヘルプ外枠が画面内に収まる")
      assert_eq(hbox.right, 20, "狭い画面では右端にクランプされる")
      close_pair(hwin, hbuf)
    end
    close_pair(narrow_win, narrow_buf)

    -- ヘルプ幅が画面幅を超える場合は左端が 0 にクランプされる
    vim.o.columns = 12
    vim.o.lines = 24
    local too_wide_win, too_wide_buf = make_picker_window(3, 0, 4, 4, "rounded", "NW")
    local too_wide_geo = Picker._help_geometry(too_wide_win, 15, 5)
    assert_true(too_wide_geo ~= nil, "画面幅より広いヘルプでも配置が計算できる")
    if too_wide_geo then
      assert_eq(too_wide_geo.col, 0, "画面幅より広いヘルプは左端が 0 にクランプされる")
    end
    close_pair(too_wide_win, too_wide_buf)

    -- row 上書きでピッカーが縦クランプされる場合も実位置に合わせる
    vim.o.columns = 80
    vim.o.lines = 24
    local vclamp_win, vclamp_buf = make_picker_window(20, 2, 12, 15, "rounded", "NW")
    local vclamp_geo = Picker._help_geometry(vclamp_win, 15, 5)
    assert_true(vclamp_geo ~= nil, "縦クランプされるピッカーでもヘルプ配置が計算できる")
    if vclamp_geo then
      -- avail_bottom=23、ピッカー外枠高さ17なのでピッカー上端は6へクランプされる
      assert_eq(vclamp_geo.row, 6,
        "縦クランプされたピッカーの上端に合わせてヘルプが配置される")
    end
    close_pair(vclamp_win, vclamp_buf)

    -- 縦に狭い画面で収まる場合と、利用可能な高さより高い場合
    vim.o.lines = 8
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local short_win, short_buf = make_picker_window(3, 2, 12, 4, "rounded", "NW")
    local short_geo = Picker._help_geometry(short_win, 15, 5)
    assert_true(short_geo ~= nil, "縦に狭い画面でもヘルプ配置が計算できる")
    if short_geo then
      assert_eq(short_geo.row, 0, "縦に狭い画面でもヘルプが利用可能領域に収まる")
    end
    local tall_geo = Picker._help_geometry(short_win, 15, 8)
    assert_true(tall_geo ~= nil, "利用可能な高さより高いヘルプでも配置が計算できる")
    if tall_geo then
      assert_eq(tall_geo.row, 0,
        "利用可能な高さより高いヘルプは上端を利用可能領域の上端に揃える")
    end
    vim.o.lines = 6
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    local tiny_geo = Picker._help_geometry(short_win, 15, 5)
    assert_true(tiny_geo ~= nil, "さらに狭い画面でもヘルプ配置が計算できる")
    if tiny_geo then
      assert_eq(tiny_geo.row, 1,
        "余白を除いた利用可能領域より高いヘルプは上端を領域の上端に揃える")
    end
    close_pair(short_win, short_buf)
  end

  local ok, err = pcall(run_tests)

  for _, w in ipairs(created_wins) do
    if vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(created_bufs) do
    if vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- ヘルプウィンドウの実際の隣接配置
----------------------------------------------------------------------
suite("picker.lua (ヘルプの隣接配置)", function()
  local Picker = require("bufctl.picker")
  local config = require("bufctl.config")

  local orig_bufnr = vim.g.bufctl_bufnr
  local orig_winid = vim.g.bufctl_winid
  local orig_pre_winid = vim.g.bufctl_pre_winid
  local orig_help_winid = vim.g.bufctl_help_winid
  local orig_help_bufnr = vim.g.bufctl_help_bufnr
  local orig_preview_winid = vim.g.bufctl_preview_winid
  local orig_preview_bufnr = vim.g.bufctl_preview_bufnr
  local orig_preview_target_bufnr = vim.g.bufctl_preview_target_bufnr
  local orig_preview_target_tick = vim.g.bufctl_preview_target_tick
  local orig_guicursor_saved = vim.g.bufctl_orig_guicursor
  local orig_guicursor = vim.o.guicursor
  local orig_columns = vim.o.columns
  local orig_lines = vim.o.lines
  local orig_showtabline = vim.o.showtabline
  local orig_laststatus = vim.o.laststatus
  local orig_win = vim.api.nvim_get_current_win()
  local orig_wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    orig_wins[w] = true
  end
  local orig_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    orig_bufs[b] = true
  end

  local function reset_globals()
    vim.g.bufctl_bufnr = nil
    vim.g.bufctl_winid = nil
    vim.g.bufctl_pre_winid = nil
    vim.g.bufctl_help_winid = nil
    vim.g.bufctl_help_bufnr = nil
    vim.g.bufctl_preview_winid = nil
    vim.g.bufctl_preview_bufnr = nil
    vim.g.bufctl_preview_target_bufnr = nil
    vim.g.bufctl_preview_target_tick = nil
    vim.g.bufctl_orig_guicursor = nil
  end

  local function run_buf_map(bufnr, lhs)
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
      return false
    end
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
      if map.lhs == lhs and type(map.callback) == "function" then
        map.callback()
        return true
      end
    end
    return false
  end

  -- nvim_win_get_config の title はチャンク配列なので文字列に結合する
  local function title_text(winid)
    local title = win_config(winid).title
    if type(title) == "string" then
      return title
    end
    if type(title) ~= "table" then
      return ""
    end
    local parts = {}
    for _, chunk in ipairs(title) do
      if type(chunk) == "string" then
        parts[#parts + 1] = chunk
      elseif type(chunk) == "table" and type(chunk[1]) == "string" then
        parts[#parts + 1] = chunk[1]
      end
    end
    return table.concat(parts)
  end

  local function border_thickness(border)
    local t = { top = 0, right = 0, bottom = 0, left = 0 }
    if type(border) ~= "table" then
      if border == nil or border == "none" or border == "" then
        return t
      elseif border == "shadow" then
        t.right, t.bottom = 1, 1
        return t
      end
      return { top = 1, right = 1, bottom = 1, left = 1 }
    end
    if #border == 0 then
      return t
    end
    -- 実装と同じく 8/4/2/1 要素のテーブルを繰り返し展開して扱う
    local function side_at(index)
      return border[((index - 1) % #border) + 1]
    end
    local function visible(side)
      if type(side) == "table" then
        side = side[1]
      end
      return type(side) == "string" and side ~= ""
    end
    t.top = visible(side_at(2)) and 1 or 0
    t.right = visible(side_at(4)) and 1 or 0
    t.bottom = visible(side_at(6)) and 1 or 0
    t.left = visible(side_at(8)) and 1 or 0
    return t
  end

  -- ピッカーの実際の設定と anchor から外枠 (ボーダー含む) を求める
  local function picker_outer_box(winid)
    local pcfg = win_config(winid)
    local t = border_thickness(pcfg.border)
    local outer_width = pcfg.width + t.left + t.right
    local outer_height = pcfg.height + t.top + t.bottom
    local left, top, bottom
    if pcfg.relative == "editor" then
      left = pcfg.col
      if pcfg.anchor == "NE" or pcfg.anchor == "SE" then
        left = left - outer_width
      end
      left = math.max(0, math.min(vim.o.columns - outer_width, left))
      if pcfg.anchor == "SW" or pcfg.anchor == "SE" then
        bottom = pcfg.row
        top = bottom - outer_height
      else
        top = pcfg.row
        bottom = top + outer_height
      end
    else
      local pos = vim.api.nvim_win_get_position(winid)
      left = pos[2]
      top = pos[1]
      bottom = top + outer_height
    end
    return {
      left = left,
      right = left + outer_width,
      top = top,
      bottom = bottom,
      width = pcfg.width,
      height = pcfg.height,
    }
  end

  -- ヘルプの実際の位置とボーダーから外枠を求める
  local function window_outer_box(winid)
    local wcfg = win_config(winid)
    local pos = vim.api.nvim_win_get_position(winid)
    local t = border_thickness(wcfg.border)
    return {
      left = pos[2],
      right = pos[2] + wcfg.width + t.left + t.right,
      top = pos[1],
      bottom = pos[1] + wcfg.height + t.top + t.bottom,
      width = wcfg.width,
      height = wcfg.height,
    }
  end

  local function expected_side(pbox)
    local left_outer = math.max(0, pbox.left)
    local right_outer = math.max(0, vim.o.columns - pbox.right)
    if right_outer >= left_outer then
      return "right"
    end
    return "left"
  end

  local function check_help_placement(label, picker, picker_winid, anchor)
    local picker_bufnr = picker.bufnr
    assert_true(run_buf_map(picker_bufnr, "g?"), label .. " で g? でヘルプが開く")
    local help_winid = picker.help_winid
    local help_bufnr = picker.help_bufnr
    assert_true(help_winid ~= nil and vim.api.nvim_win_is_valid(help_winid),
      label .. " のヘルプウィンドウが開く")
    local pbox = picker_outer_box(picker_winid)
    local hbox = window_outer_box(help_winid)
    local side = expected_side(pbox)
    if side == "right" then
      assert_eq(hbox.left, pbox.right,
        label .. " でヘルプ外枠がピッカー外枠に隙間なく右隣接する")
      assert_true(hbox.left >= pbox.right, label .. " でピッカー外枠と重ならない")
    else
      assert_eq(hbox.right, pbox.left,
        label .. " でヘルプ外枠がピッカー外枠に隙間なく左隣接する")
      assert_true(hbox.right <= pbox.left, label .. " でピッカー外枠と重ならない")
    end
    if anchor == "SW" or anchor == "SE" then
      assert_eq(hbox.bottom, pbox.bottom,
        label .. " でヘルプ外枠の下端がピッカー外枠の下端に揃う")
    else
      assert_eq(hbox.top, pbox.top,
        label .. " でヘルプ外枠の上端がピッカー外枠の上端に揃う")
    end
    local avail_top = 0
    if vim.o.showtabline == 2 then
      avail_top = 1
    end
    local avail_bottom = vim.o.lines - vim.o.cmdheight
    if vim.o.laststatus ~= 0 then
      avail_bottom = avail_bottom - 1
    end
    assert_true(hbox.top >= avail_top, label .. " でヘルプ外枠が上にはみ出さない")
    assert_true(hbox.bottom <= avail_bottom, label .. " でヘルプ外枠が下にはみ出さない")
    -- ヘルプの内容サイズが従来どおり最長行幅・行数に一致する
    local help_lines = vim.api.nvim_buf_get_lines(help_bufnr, 0, -1, false)
    local current_win = vim.api.nvim_get_current_win()
    vim.api.nvim_set_current_win(picker_winid)
    local help_max = 0
    for _, line in ipairs(help_lines) do
      help_max = math.max(help_max, vim.fn.strdisplaywidth(line))
    end
    vim.api.nvim_set_current_win(current_win)
    local hcfg = win_config(help_winid)
    assert_eq(hcfg.width, math.max(1, help_max), label .. " のヘルプ幅が最長行に一致する")
    assert_eq(hcfg.height, #help_lines, label .. " のヘルプ高さが行数に一致する")
  end

  local function run_tests()
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    local target_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target_buf, "help_placement_target.lua")
    vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, { "help_1", "help_2" })
    vim.api.nvim_set_option_value("buflisted", true, { buf = target_buf })

    -- 4隅それぞれでピッカーとヘルプが隣接し、縦位置が anchor に合う
    local cases = {
      { pos = "bottom-left", anchor = "SW" },
      { pos = "top-left", anchor = "NW" },
      { pos = "top-right", anchor = "NE" },
      { pos = "bottom-right", anchor = "SE" },
    }
    for _, case in ipairs(cases) do
      reset_globals()
      config.setup({ window = { position = case.pos, border = "rounded" } })
      local picker = Picker.new()
      picker:open()
      local picker_winid = picker.winid
      assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
        case.pos .. " のピッカーが開く")
      local pcfg = win_config(picker_winid)
      assert_eq(pcfg.anchor, case.anchor, case.pos .. " のピッカーの anchor が " .. case.anchor)
      check_help_placement(case.pos, picker, picker_winid, case.anchor)
      picker:close()
    end

    -- 余白表示時 (タブライン・ステータスライン) でも画面内に収まる
    reset_globals()
    config.setup({ window = { position = "bottom-left", border = "rounded" } })
    vim.o.showtabline = 2
    vim.o.laststatus = 2
    local margin_picker = Picker.new()
    margin_picker:open()
    local margin_winid = margin_picker.winid
    assert_true(margin_winid ~= nil and vim.api.nvim_win_is_valid(margin_winid),
      "余白表示時のピッカーが開く")
    check_help_placement("余白表示時", margin_picker, margin_winid, "SW")
    margin_picker:close()
    vim.o.showtabline = 0
    vim.o.laststatus = 0

    -- ボーダー種別 (double / 非対称 shadow) でも枠が干渉しない
    for _, border in ipairs({ "double", "shadow" }) do
      reset_globals()
      config.setup({ window = { position = "bottom-left", border = border } })
      local picker = Picker.new()
      picker:open()
      local picker_winid = picker.winid
      assert_true(picker_winid ~= nil and vim.api.nvim_win_is_valid(picker_winid),
        border .. " ボーダーのピッカーが開く")
      check_help_placement(border .. " ボーダー", picker, picker_winid, "SW")
      picker:close()
    end

    -- ヘルプとプレビューを同時に表示してもタイトルを維持し枠が干渉しない
    reset_globals()
    config.setup({ window = { position = "bottom-left", border = "rounded" } })
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local both_picker = Picker.new()
    both_picker:open()
    local both_winid = both_picker.winid
    assert_true(both_winid ~= nil and vim.api.nvim_win_is_valid(both_winid),
      "同時表示テスト用ピッカーが開く")
    local both_target_row
    for i, item in ipairs(both_picker.items) do
      if item.bufnr == target_buf then
        both_target_row = i
      end
    end
    assert_true(both_target_row ~= nil, "同時表示テストの対象バッファが一覧に含まれる")
    if both_target_row then
      vim.api.nvim_win_set_cursor(both_winid, { both_target_row, 0 })
    end
    both_picker:_on_preview()
    local both_preview_winid = both_picker.preview_winid
    assert_true(both_preview_winid ~= nil and vim.api.nvim_win_is_valid(both_preview_winid),
      "同時表示テスト用プレビューが開く")
    assert_true(run_buf_map(both_picker.bufnr, "g?"), "プレビュー表示中に g? でヘルプが開く")
    local both_help_winid = both_picker.help_winid
    assert_true(both_help_winid ~= nil and vim.api.nvim_win_is_valid(both_help_winid),
      "プレビューと同時にヘルプウィンドウが開く")
    assert_eq(title_text(both_help_winid), " BufCtl Help ", "同時表示時のヘルプのタイトル")
    assert_eq(title_text(both_preview_winid), " BufCtl Preview ", "同時表示時のプレビューのタイトル")
    -- プレビュー再描画後もタイトルを維持し、ピッカー外枠と干渉しない
    vim.fn.win_gotoid(both_winid)
    both_picker:_update_preview()
    assert_eq(title_text(both_help_winid), " BufCtl Help ", "再描画後のヘルプのタイトル")
    assert_eq(title_text(both_preview_winid), " BufCtl Preview ", "再描画後のプレビューのタイトル")
    local both_pbox = picker_outer_box(both_winid)
    local both_hbox = window_outer_box(both_help_winid)
    local both_vbox = window_outer_box(both_preview_winid)
    local both_side = expected_side(both_pbox)
    if both_side == "right" then
      assert_eq(both_hbox.left, both_pbox.right,
        "同時表示でもヘルプ外枠がピッカー外枠に隙間なく右隣接する")
      assert_true(both_hbox.left >= both_pbox.right,
        "同時表示でもヘルプ外枠がピッカー外枠と重ならない")
      assert_eq(both_vbox.left, both_pbox.right,
        "同時表示でもプレビュー外枠がピッカー外枠に隙間なく右隣接する")
      assert_true(both_vbox.left >= both_pbox.right,
        "同時表示でもプレビュー外枠がピッカー外枠と重ならない")
    else
      assert_eq(both_hbox.right, both_pbox.left,
        "同時表示でもヘルプ外枠がピッカー外枠に隙間なく左隣接する")
      assert_true(both_hbox.right <= both_pbox.left,
        "同時表示でもヘルプ外枠がピッカー外枠と重ならない")
      assert_eq(both_vbox.right, both_pbox.left,
        "同時表示でもプレビュー外枠がピッカー外枠に隙間なく左隣接する")
      assert_true(both_vbox.right <= both_pbox.left,
        "同時表示でもプレビュー外枠がピッカー外枠と重ならない")
    end
    both_picker:close()

    -- バッファ削除でピッカー幅が変わるとヘルプも再配置されタイトルを維持する
    reset_globals()
    config.setup({ window = { position = "bottom-left", border = "rounded" } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local long_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(long_buf,
      "help_refresh_delete_very_long_buffer_name_for_width_test.lua")
    vim.api.nvim_set_option_value("buflisted", true, { buf = long_buf })
    local delete_picker = Picker.new()
    delete_picker:open()
    local delete_winid = delete_picker.winid
    assert_true(delete_winid ~= nil and vim.api.nvim_win_is_valid(delete_winid),
      "削除テスト用ピッカーが開く")
    assert_true(run_buf_map(delete_picker.bufnr, "g?"), "削除テスト用にヘルプが開く")
    local delete_help_winid = delete_picker.help_winid
    assert_true(delete_help_winid ~= nil and vim.api.nvim_win_is_valid(delete_help_winid),
      "削除テスト用ヘルプが開く")
    local delete_before_pbox = picker_outer_box(delete_winid)
    local delete_before_hbox = window_outer_box(delete_help_winid)
    local long_row
    for i, item in ipairs(delete_picker.items) do
      if item.bufnr == long_buf then
        long_row = i
      end
    end
    assert_true(long_row ~= nil, "削除対象の長い名前バッファが一覧に含まれる")
    if long_row then
      -- D はピッカー上で押される想定なので、ヘルプからピッカーへフォーカスを戻す
      vim.fn.win_gotoid(delete_winid)
      vim.api.nvim_win_set_cursor(delete_winid, { long_row, 0 })
      delete_picker:_on_delete()
      local delete_after_pbox = picker_outer_box(delete_winid)
      local delete_after_help_winid = delete_picker.help_winid
      assert_true(delete_after_help_winid ~= nil
        and vim.api.nvim_win_is_valid(delete_after_help_winid),
        "削除後もヘルプウィンドウが開いている")
      local delete_after_hbox = window_outer_box(delete_after_help_winid)
      assert_true(delete_after_pbox.right < delete_before_pbox.right,
        "最長行バッファの削除でピッカー幅が縮む")
      assert_eq(delete_after_hbox.left, delete_after_pbox.right,
        "削除後もヘルプ外枠が新しいピッカー外枠に隙間なく隣接する")
      assert_true(delete_after_hbox.left >= delete_after_pbox.right,
        "削除後もヘルプ外枠がピッカー外枠と重ならない")
      assert_true(delete_after_hbox.left < delete_before_hbox.left,
        "ピッカー幅の縮小に合わせてヘルプが再配置される")
      assert_eq(title_text(delete_after_help_winid), " BufCtl Help ",
        "削除後の再配置でもヘルプのタイトルが維持される")
      assert_eq(win_config(delete_after_help_winid).title_pos, "left",
        "削除後の再配置でもヘルプの title_pos が left")
    end
    delete_picker:close()

    -- ピッカー再表示で位置が変わってもヘルプが追従しタイトルを維持する
    reset_globals()
    config.setup({ window = { position = "bottom-left", border = "rounded" } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    local move_picker = Picker.new()
    move_picker:open()
    local move_winid = move_picker.winid
    assert_true(move_winid ~= nil and vim.api.nvim_win_is_valid(move_winid),
      "再配置テスト用ピッカーが開く")
    assert_true(run_buf_map(move_picker.bufnr, "g?"), "再配置テスト用にヘルプが開く")
    local move_help_winid = move_picker.help_winid
    assert_true(move_help_winid ~= nil and vim.api.nvim_win_is_valid(move_help_winid),
      "再配置テスト用ヘルプが開く")
    local move_before_hbox = window_outer_box(move_help_winid)
    -- ヘルプを開いたまま通常ウィンドウへフォーカスを移し、設定を変えて再表示する
    vim.fn.win_gotoid(orig_win)
    config.setup({ window = { position = "top-right", border = "rounded" } })
    local moved = Picker.new()
    moved:open()
    assert_eq(vim.api.nvim_get_current_win(), move_winid,
      "再表示で既存ピッカーへフォーカスが戻る")
    assert_true(move_help_winid ~= nil and vim.api.nvim_win_is_valid(move_help_winid),
      "ピッカー再表示後もヘルプが開いている")
    local move_pcfg = win_config(move_winid)
    assert_eq(move_pcfg.anchor, "NE", "再表示でピッカーが NE 配置へ更新される")
    local move_after_pbox = picker_outer_box(move_winid)
    local move_after_hbox = window_outer_box(move_help_winid)
    local move_side = expected_side(move_after_pbox)
    if move_side == "right" then
      assert_eq(move_after_hbox.left, move_after_pbox.right,
        "再表示後もヘルプ外枠が新しいピッカー外枠に隙間なく隣接する")
    else
      assert_eq(move_after_hbox.right, move_after_pbox.left,
        "再表示後もヘルプ外枠が新しいピッカー外枠に隙間なく隣接する")
    end
    assert_eq(move_after_hbox.top, move_after_pbox.top,
      "再表示後のヘルプ外枠の上端がピッカー外枠の上端に揃う")
    assert_true(move_after_hbox.left ~= move_before_hbox.left
      or move_after_hbox.top ~= move_before_hbox.top,
      "再表示でヘルプが新しいピッカー位置へ再配置される")
    assert_eq(title_text(move_help_winid), " BufCtl Help ",
      "再表示後もヘルプのタイトルが維持される")
    moved:close()

    -- relative=win でも実際の位置から計算され枠が干渉しない
    reset_globals()
    config.setup({ window = { relative = "win", position = "top-left", border = "rounded" } })
    vim.cmd("vsplit")
    vim.cmd("wincmd l")
    local parent_win = vim.api.nvim_get_current_win()
    local parent_pos = vim.api.nvim_win_get_position(parent_win)
    assert_true(parent_pos[2] > 0, "相対指定テストの親ウィンドウが画面左端以外にある")
    local rel_picker = Picker.new()
    rel_picker:open()
    local rel_winid = rel_picker.winid
    assert_true(rel_winid ~= nil and vim.api.nvim_win_is_valid(rel_winid),
      "relative=win のピッカーが開く")
    local rel_pcfg = win_config(rel_winid)
    assert_eq(rel_pcfg.relative, "win", "ピッカーが relative=win で開く")
    local rel_pbox = picker_outer_box(rel_winid)
    assert_true(rel_pbox.left > 0, "relative=win のピッカーが左端以外に位置する")
    check_help_placement("relative=win", rel_picker, rel_winid, "NW")
    rel_picker:close()

    -- laststatus=1 で通常ウィンドウが複数ある場合もステータスライン分を考慮する
    reset_globals()
    config.setup({ window = { position = "bottom-left", border = "rounded" } })
    vim.o.columns = 80
    vim.o.lines = 24
    vim.o.showtabline = 0
    vim.o.laststatus = 1
    if #vim.api.nvim_tabpage_list_wins(0) < 2 then
      vim.cmd("vsplit")
    end
    local ls_picker = Picker.new()
    ls_picker:open()
    local ls_winid = ls_picker.winid
    assert_true(ls_winid ~= nil and vim.api.nvim_win_is_valid(ls_winid),
      "laststatus=1 テスト用ピッカーが開く")
    check_help_placement("laststatus=1 複数ウィンドウ", ls_picker, ls_winid, "SW")
    ls_picker:close()
  end

  local ok, err = pcall(run_tests)

  -- 後始末: 追加されたウィンドウ・バッファを閉じて設定・グローバルを戻す
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if not orig_wins[w] and vim.api.nvim_win_is_valid(w) then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if not orig_bufs[b] and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  vim.o.columns = orig_columns
  vim.o.lines = orig_lines
  vim.o.showtabline = orig_showtabline
  vim.o.laststatus = orig_laststatus
  config.setup({})
  vim.g.bufctl_bufnr = orig_bufnr
  vim.g.bufctl_winid = orig_winid
  vim.g.bufctl_pre_winid = orig_pre_winid
  vim.g.bufctl_help_winid = orig_help_winid
  vim.g.bufctl_help_bufnr = orig_help_bufnr
  vim.g.bufctl_preview_winid = orig_preview_winid
  vim.g.bufctl_preview_bufnr = orig_preview_bufnr
  vim.g.bufctl_preview_target_bufnr = orig_preview_target_bufnr
  vim.g.bufctl_preview_target_tick = orig_preview_target_tick
  vim.g.bufctl_orig_guicursor = orig_guicursor_saved
  vim.opt.guicursor = orig_guicursor
  if vim.api.nvim_win_is_valid(orig_win) then
    vim.fn.win_gotoid(orig_win)
  end
  if not ok then
    error(err, 0)
  end
end)

----------------------------------------------------------------------
-- ドキュメント
----------------------------------------------------------------------
suite("doc/bufctl.txt", function()
  local doc_path = repo_root .. "/doc/bufctl.txt"
  assert_eq(vim.fn.filereadable(doc_path), 1, "doc/bufctl.txt が存在する")
  local content = table.concat(vim.fn.readfile(doc_path), "\n")
  assert_true(content:find("*bufctl.txt*", 1, true) ~= nil, "*bufctl.txt* タグが含まれる")
  assert_true(content:find("*bufctl*", 1, true) ~= nil, "*bufctl* タグが含まれる")
  -- 主要タグがすべて記載されているか確認する
  local tags = {
    "*bufctl-contents*",
    "*bufctl-introduction*",
    "*bufctl-requirements*",
    "*bufctl-installation*",
    "*bufctl-setup*",
    "*bufctl-keymaps*",
    "*bufctl-commands*",
    "*bufctl-config*",
    "*bufctl-health*",
  }
  for _, tag in ipairs(tags) do
    assert_true(content:find(tag, 1, true) ~= nil, tag .. " タグが含まれる")
  end
  -- デフォルト設定の一部が記載されているか確認する
  assert_true(content:find("max_width = 80", 1, true) ~= nil, "デフォルトの window.max_width が記載されている")
  assert_true(content:find("<leader>b", 1, true) ~= nil, "デフォルトの keymaps.open が記載されている")
  assert_true(content:find("preview = 'p'", 1, true) ~= nil, "デフォルトの keymaps.preview が記載されている")
  assert_true(content:find("preview_focus = 'P'", 1, true) ~= nil, "デフォルトの keymaps.preview_focus が記載されている")
  -- window.anchor / row / col の上書き仕様がコメントで分かるか確認する
  assert_true(content:find("Override anchor ('NW'/'NE'/'SW'/'SE'); other values keep position.", 1, true) ~= nil,
    "window.anchor の上書き値の注記が記載されている")
  assert_true(content:find("Override row with a number; false uses position.", 1, true) ~= nil,
    "window.row の数値上書きと false の注記が記載されている")
  assert_true(content:find("Override column with a number; false uses position.", 1, true) ~= nil,
    "window.col の数値上書きと false の注記が記載されている")
  -- 英語の見出しと構成が維持されているか確認する
  local headings = {
    "1. INTRODUCTION",
    "2. REQUIREMENTS",
    "3. INSTALLATION",
    "4. SETUP",
    "5. KEYMAPS",
    "6. COMMANDS AND API",
    "7. CONFIGURATION NOTES",
    "8. HEALTH CHECK",
  }
  for _, heading in ipairs(headings) do
    assert_true(content:find(heading, 1, true) ~= nil,
      heading .. " の見出しが記載されている")
  end
  -- アイコン設定例を除いた本文に日本語が残っていないか確認する
  -- (アイコン例には絵文字・記号が含まれるため切り出す)
  local body_lines = {}
  local in_icons = false
  for _, line in ipairs(vim.fn.readfile(doc_path)) do
    if in_icons then
      if line:match("^%s*},%s*$") then
        in_icons = false
      end
    else
      local _, close_pos = line:find("icons = {", 1, true)
      if close_pos then
        -- 1 行で完結する icons 指定はその行だけを除外する
        if not line:find("}", close_pos + 1, true) then
          in_icons = true
        end
      else
        body_lines[#body_lines + 1] = line
      end
    end
  end
  local body = table.concat(body_lines, "\n")
  -- ひらがな・カタカナ・漢字など UTF-8 の日本語範囲 (U+3000〜U+9FFF) を検出する
  assert_true(body:find("[\227-\233][\128-\191][\128-\191]") == nil,
    "本文に日本語が残っていない")
  assert_true(content:find("focusable floating window", 1, true) ~= nil,
    "プレビューがフォーカス可能なフロートであることが記載されている")
  assert_true(content:find("The keymap help (default `g?`) shows the currently configured keymaps in a\nfloating window next to the picker", 1, true) ~= nil,
    "ヘルプがピッカーの隣に表示されることが記載されている")
  -- プレビュー節だけを抜き出し、ピッカーのキーマップ表ではなく説明文を検証する
  local preview_start = content:find("The preview (default `p`)", 1, true)
  -- 目次にも似た項目があるため、プレビュー節より後ろの見出しを探す
  local preview_end = preview_start and content:find("6. COMMANDS AND API", preview_start, true) or nil
  assert_true(preview_start ~= nil and preview_end ~= nil and preview_start < preview_end,
    "プレビュー節を切り出せる")
  local preview_section = content:sub(preview_start or 1, (preview_end or #content) - 1)
  assert_true(preview_section:find("`keymaps.close`", 1, true) ~= nil,
    "プレビュー節に keymaps.close の説明が記載されている")
  assert_true(preview_section:find("`q` / `<Esc>`", 1, true) ~= nil,
    "プレビュー節に閉じるキーのデフォルトが記載されている")
  assert_true(preview_section:find("close only the preview and\nreturn focus to the picker", 1, true) ~= nil,
    "プレビューで閉じるキーを押すとプレビューだけ閉じることが記載されている")
  assert_true(content:find("checkhealth bufctl", 1, true) ~= nil, ":checkhealth bufctl の案内が記載されている")

  -- vim.pack.add がテーブル引数形式で記載されているか確認する
  assert_true(content:find("vim.pack.add({", 1, true) ~= nil,
    "vim.pack.add がテーブル引数形式で記載されている")
  assert_true(content:find("Neovim 0.12+", 1, true) ~= nil,
    "vim.pack.add が Neovim 0.12+ でのみ利用可能であることが記載されている")
  -- vim-plug でインストール後に :PlugInstall の実行と再起動が必要と記載されているか確認する
  assert_true(content:find(":PlugInstall", 1, true) ~= nil,
    "vim-plug で :PlugInstall の実行が案内されている")
  assert_true(content:find(":PlugInstall` and restart Neovim.", 1, true) ~= nil,
    "vim-plug で :PlugInstall 後の再起動が案内されている")

  -- Vim ヘルプのコードブロックが列0開始の ": >lua" / ": >vim" で開き、行頭 < で閉じられているか確認する
  local doc_lines = vim.fn.readfile(doc_path)
  local open_count = 0
  local close_count = 0
  local lua_open_count = 0
  local vim_open_count = 0
  local bare_open_count = 0
  local in_block = false
  local blocks_well_formed = true
  -- ヘルプの開始行は列0から始まる説明文 (英字始まり) が ": >lua" または ": >vim" で終わる行に限定する
  -- （インデントされたコード行や記号始まりの行末尾の > を開始行と誤検知しないため）
  local function is_open_line(line)
    return line:match("^%a[%w%s%(%)%+%.,%-]*: >lua$") ~= nil
      or line:match("^%a[%w%s%(%)%+%.,%-]*: >vim$") ~= nil
  end
  for _, line in ipairs(doc_lines) do
    -- 言語指定のない裸の > 開始行を数える
    if line:match("^%a[%w%s%(%)%+%.,%-]*: >$") then
      bare_open_count = bare_open_count + 1
    end
  end
  for i, line in ipairs(doc_lines) do
    if in_block then
      if line == "<" then
        -- ブロックの終了
        in_block = false
        close_count = close_count + 1
      elseif is_open_line(line) then
        -- ブロック内に次の開始行が現れるのは閉じ忘れ
        blocks_well_formed = false
      end
    elseif is_open_line(line) then
      open_count = open_count + 1
      if line:match(">lua$") then
        lua_open_count = lua_open_count + 1
      else
        vim_open_count = vim_open_count + 1
      end
      in_block = true
      -- 開始行の直後は空行でも閉じ行でもなくコード本体であること
      local next_line = doc_lines[i + 1]
      if next_line == nil or next_line == "<" or next_line:match("^%s*$") then
        blocks_well_formed = false
      end
    elseif line == "<" then
      -- ブロック外の閉じ行は不整合
      blocks_well_formed = false
    end
  end
  assert_eq(open_count, close_count, "コードブロックの開始 (>lua / >vim 行) と終了 (< 行) の数が一致する")
  assert_true(open_count > 0, "コードブロックが少なくとも1つある")
  assert_true(lua_open_count > 0, "Lua のコードブロック (>lua) が少なくとも1つある")
  assert_true(vim_open_count > 0, "Vim コマンドのコードブロック (>vim) が少なくとも1つある")
  assert_eq(bare_open_count, 0, "言語指定のない裸の > 開始行が無い")
  assert_true(not in_block, "すべてのコードブロックが行頭 < で閉じられている")
  assert_true(blocks_well_formed, "各コードブロックが >lua / >vim の直後にコード本体を持ち正しく開閉されている")
end)

----------------------------------------------------------------------
-- 結果
----------------------------------------------------------------------
io.write(string.format("\n=== %d passed, %d failed ===\n", passed, failed))
if failed > 0 then
  io.stderr:write(string.format("!!! %d 個のテストが失敗しました !!!\n", failed))
end

-- qa! を先に実行すると os.exit に到達せず終了コードが 0 になるため、os.exit のみで終了する
io.stdout:flush()
io.stderr:flush()
os.exit(failed > 0 and 1 or 0)
