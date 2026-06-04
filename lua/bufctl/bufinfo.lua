-- バッファ情報収集モジュール
-- 純粋なデータ収集のみ。UI・ウィンドウ操作は行わない

local config = require('bufctl.config')

local M = {}

-- リスト対象の全バッファを取得し、表示用データに整形する
-- @param pre_winid number: ピッカーを開く直前のウィンドウID (カレント判定に使う)
-- @return items table[], longest number: 表示アイテム一覧と最長行幅
function M.collect(pre_winid)
  local buf_infos = vim.fn.getbufinfo({ buflisted = 1 })
  local items = {}
  local longest = 0
  local ico = config.get().icons

  for _, info in ipairs(buf_infos) do
    local raw_name = vim.fs.basename(info.name)
    if raw_name == "" then
      raw_name = "No Name"
    end

    local is_term = info.name:match('^term://') ~= nil
    local is_modified = info.changed == 1
    local is_current = info.windows and info.windows[1] == pre_winid

    -- アイコン決定: 端末 > 無名 > devicons > フォールバック
    local icon, icon_hl
    if is_term then
      icon = ico.term
    elseif raw_name == "No Name" then
      icon = ico.dir
    else
      local ext = vim.fn.fnamemodify(raw_name, ":e")
      local ok, devicons = pcall(require, "nvim-web-devicons")
      if ok then
        icon, icon_hl = devicons.get_icon(raw_name, ext)
      end
      icon = icon or ico.file
    end

    local prefix = is_current and (ico.current .. " ") or "  "
    local suffix = is_modified and ico.modified or ""

    -- 表示行を構築 (extmark 計算のためバイト単位で揃える必要あり)
    local text = prefix .. icon .. " " .. raw_name .. suffix
    longest = math.max(longest, #text)

    table.insert(items, {
      bufnr = info.bufnr,
      name = raw_name,
      text = text,
      is_current = is_current,
      is_modified = is_modified,
      is_term = is_term,
      icon = icon,
      icon_hl = icon_hl,
    })
  end

  return items, longest
end

return M
