-- フロートウィンドウピッカー
-- バッファ一覧を表示し、選択・削除・終了の操作を受け付ける

local config = require('bufctl.config')
local bufinfo = require('bufctl.bufinfo')

local Picker = {}
Picker.__index = Picker

-- extmark 用の名前空間 (devicon の色付けに使う)
local ICON_NS = vim.api.nvim_create_namespace("bufctl_icons")
local augroup = vim.api.nvim_create_augroup('bufctl', {})

function Picker.new()
    local self = setmetatable({}, Picker)
    -- 前回のピッカー情報をグローバルから引き継ぐ (再表示時に再利用)
    self.bufnr = vim.g.bufctl_bufnr
    self.winid = vim.g.bufctl_winid
    -- ピッカーを開く直前のウィンドウ (Enter で戻る先)
    self.pre_winid = vim.fn.win_getid()
    self.items = {}
    self.longest = 0
    return self
end

-- ピッカーを開く。既にアクティブなら閉じて開き直す
function Picker:open()
    self.items, self.longest = bufinfo.collect(self.pre_winid)

    if #self.items < 1 then
        vim.notify("No buffers to show", vim.log.levels.WARN, { title = "BufCtl" })
        return
    end

    self:_ensure_window()
    self:_render()
    self:_apply_highlights()
    self:_setup_keymaps()
    self:_setup_cursor()
end

-- ピッカーを閉じ、カーソル表示を元に戻す
function Picker:close()
    if self.orig_guicursor then
        vim.opt.guicursor = self.orig_guicursor
    end
    if self.winid and vim.api.nvim_win_is_valid(self.winid) then
        vim.api.nvim_win_close(self.winid, true)
    end
    self.bufnr = nil
    self.winid = nil
end

-- バッファとウィンドウが共に有効か
function Picker:_is_valid()
    return self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr)
        and self.winid and vim.api.nvim_win_is_valid(self.winid)
end

-- ウィンドウ状態に応じて: アクティブ→閉じる / 表示中→移動 / 未表示→作成
function Picker:_ensure_window()
    local is_shown = self:_is_valid()
    local is_active = is_shown and vim.api.nvim_get_current_win() == self.winid

    if is_active then
        -- 再度 <leader>b されたら閉じて開き直し
        self:close()
        return
    end

    if is_shown then
        vim.fn.win_gotoid(self.winid)
        return
    end

    local cfg = config.get()
    local width = self.longest + 2
    local height = #self.items

    local bufnr = self.bufnr
    if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
        bufnr = vim.api.nvim_create_buf(false, true)
    end

    -- エディタ最下行に SW アンカーで配置 (リストは上に伸びる)
    local winid = vim.api.nvim_open_win(bufnr, true, {
        width = width,
        height = height,
        col = 0,
        row = vim.opt.lines:get() - 2,
        focusable = true,
        border = cfg.window.border,
        style = cfg.window.style,
        relative = cfg.window.relative,
        anchor = cfg.window.anchor,
    })

    self.bufnr = bufnr
    self.winid = winid
    -- グローバルに保存して再表示時に再利用できるようにする
    vim.g.bufctl_bufnr = bufnr
    vim.g.bufctl_winid = winid
end

-- バッファに行を書き込み、devicon の色を extmark で設定する
function Picker:_render()
    local lines = {}
    for _, item in ipairs(self.items) do
        table.insert(lines, item.text)
    end

    vim.api.nvim_set_option_value('modifiable', true, { buf = self.bufnr })
    vim.api.nvim_set_option_value('readonly', false, { buf = self.bufnr })
    vim.api.nvim_buf_set_lines(self.bufnr, 0, -1, false, lines)
    vim.api.nvim_set_option_value('modifiable', false, { buf = self.bufnr })
    vim.api.nvim_set_option_value('readonly', true, { buf = self.bufnr })

    vim.api.nvim_buf_clear_namespace(self.bufnr, ICON_NS, 0, -1)

    for i, item in ipairs(self.items) do
        local ico = config.get().icons
        -- prefix のバイト長 (▶+空白 or "  ") + アイコンバイト長 + 空白1 = ファイル名開始位置
        local prefix_byte = #(item.is_current and (ico.current .. " ") or "  ")
        local icon_byte = #item.icon
        local name_start = prefix_byte + icon_byte + 1
        local name_end = name_start + #item.name
        local name_hl = item.is_term and 'BufCtlTermName' or 'Normal'

        -- ファイル名部分のハイライト (端末は緑色)
        vim.api.nvim_buf_set_extmark(self.bufnr, ICON_NS, i - 1, name_start, {
            end_col = name_end,
            hl_group = name_hl,
            priority = 100,
        })
        -- devicon 由来のハイライト (アイコンの色をファイル種別で変える)
        if item.icon_hl then
            vim.api.nvim_buf_set_extmark(self.bufnr, ICON_NS, i - 1, prefix_byte, {
                end_col = prefix_byte + icon_byte,
                hl_group = item.icon_hl,
                priority = 200,
            })
        end
    end
end

-- matchadd とハイライトグループの定義 (pattern ベースの簡易着色)
function Picker:_apply_highlights()
    vim.fn.clearmatches(self.winid)
    vim.fn.matchadd('BufCtlNoFile', '\\v(No Name|Term: .+)$', 11, 5)
    vim.fn.matchadd('BufCtlIndicator', '\\v^▶', 10, 7)
    vim.fn.matchadd('BufCtlModified', '\\v', 10, 8)

    local hl = config.get().highlights
    vim.cmd("hi! def link BufCtlNoFile " .. hl.nofile.link)
    vim.cmd(string.format("hi BufCtlIndicator guifg=%s gui=%s", hl.indicator.fg, hl.indicator.bold and 'bold' or 'NONE'))
    vim.cmd(string.format("hi BufCtlModified guifg=%s", hl.modified.fg))
    vim.cmd(string.format("hi BufCtlTermName guifg=%s", hl.term.fg))
end

-- カーソル非表示 / cursorline / 行頭固定
function Picker:_setup_cursor()
    self.orig_guicursor = vim.opt.guicursor:get()
    self.orig_winhighlight = vim.wo[self.winid].winhighlight

    vim.opt.guicursor = "a:ver1"
    vim.wo[self.winid].winhighlight = "Cursor:NormalFloat"
    vim.wo[self.winid].cursorline = true

    -- カーソルを行頭に固定 (選択行がわかりやすくなる)
    vim.api.nvim_create_autocmd('CursorMoved', {
        group = augroup,
        callback = function()
            vim.cmd("noautocmd normal! 0")
        end,
        buffer = self.bufnr,
    })
end

-- ピッカー内のキーマップ設定
function Picker:_setup_keymaps()
    local cfg = config.get()
    local buf = self.bufnr
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.select, "", {
        noremap = true,
        callback = function() self:_on_enter() end,
    })
    vim.api.nvim_buf_set_keymap(buf, "n", cfg.keymaps.delete, "", {
        noremap = true,
        callback = function() self:_on_delete() end,
    })
    for _, lhs in ipairs(cfg.keymaps.close) do
        vim.api.nvim_buf_set_keymap(buf, 'n', lhs, '', {
            callback = function() self:close() end,
        })
    end
end

-- Enter: 選択行のバッファに移動
function Picker:_on_enter()
    local linenr = vim.fn.line(".")
    local item = self.items[linenr]

    if not item then
        vim.notify("Buffer info not found", vim.log.levels.WARN, { title = "BufCtl" })
        return
    end

    self:close()
    vim.fn.win_gotoid(self.pre_winid)
    vim.cmd("b " .. item.bufnr)
    vim.notify("Switched to " .. item.name, vim.log.levels.INFO, { title = "BufCtl" })
end

-- D: 選択行のバッファを削除 (条件付き)
function Picker:_on_delete()
    local linenr = vim.fn.line(".")
    local item = self.items[linenr]

    if not item then
        vim.notify("Buffer info not found", vim.log.levels.WARN, { title = "BufCtl" })
        return
    end
    -- カレントバッファと端末バッファは削除不可
    if item.is_current then
        vim.notify("Cannot delete the current buffer", vim.log.levels.ERROR, { title = "BufCtl" })
        return
    end
    if item.is_term then
        vim.notify("Cannot delete a terminal buffer", vim.log.levels.ERROR, { title = "BufCtl" })
        return
    end
    -- 変更ありバッファは確認を取る
    if item.is_modified then
        local ok = vim.fn.input("[BufCtl] " .. item.name .. " has unsaved changes. Press y to delete > ") == 'y'
        if not ok then
            vim.notify("Deletion cancelled", vim.log.levels.INFO, { title = "BufCtl" })
            return
        end
    end

    vim.cmd("bd! " .. item.bufnr)
    self.items, self.longest = bufinfo.collect(self.pre_winid)

    -- 全削除したらピッカーを閉じる
    if #self.items < 1 then
        self:close()
        return
    end

    -- 再描画してウィンドウサイズを更新
    self:_render()
    local cfg = config.get()
    local win_config = {
        height = #self.items,
        width = self.longest + 2,
    }
    vim.api.nvim_win_set_config(self.winid, win_config)
    vim.api.nvim_set_option_value('signcolumn', 'no', { win = self.winid })
end

return Picker
