# BufCtl

A minimal Neovim plugin to list and switch between open buffers via a floating window picker.

Open the picker with `<leader>b` (configurable), then press `<Enter>` to jump, `s` to open in a horizontal split, `v` to open in a vertical split, `t` to open in a new tab, `D` to delete, `P` to toggle a preview of the selected buffer, `g?` to show the keymap help (close the help with `q` / `<Esc>` / `g?`), or `q` / `<Esc>` to close.

## Requirements

- Neovim **0.9.5+** (uses `vim.fn.getbufinfo`, `vim.api.nvim_open_win`, `vim.fs.basename`)

## Installation

**lazy.nvim**

```lua
{
  'ogawadeniro/nvim-bufctl',
  keys = { '<leader>b' },
  config = true,
}
```

**packer.nvim**

```lua
use {
  'ogawadeniro/nvim-bufctl',
  config = function()
    require('bufctl').setup()
  end,
}
```

**vim-plug**

```vim
Plug 'ogawadeniro/nvim-bufctl'
" Restart Neovim or run:
" :luafile %
```

**vim.pack.add** (Neovim built-in)

```lua
vim.pack.add('https://github.com/ogawadeniro/nvim-bufctl')
```


## Setup

explicit `setup()` call is required.  

defaults:

```lua
require('bufctl').setup({
  notifications = true, -- Set to false to suppress vim.notify notifications.
  icons = {
    dir     = "󰉋",
    term    = "",
    file    = "",
    current = "▶",
    modified = "",
  },
  keymaps = {
    open   = '<leader>b',
    select = '<Enter>',
    split  = 's', -- Open the selected buffer in a horizontal split.
    vsplit = 'v', -- Open the selected buffer in a vertical split.
    tab    = 't', -- Open the selected buffer in a new tab.
    delete = 'D',
    preview = 'P', -- Toggle a preview of the selected buffer.
    help   = 'g?', -- Show the keymap help in a floating window.
    close  = {"q", "<Esc>"}, -- Must be a table.
  },
  window = {
    border    = 'rounded',
    style     = 'minimal',
    relative  = 'editor',
    anchor    = 'SW',
    max_width = 80, -- Max display width in cells; longer rows end with '…'.
    row       = false, -- Window row; false uses the automatic placement.
    col       = false, -- Window column; false uses the automatic placement.
  },
  highlights = {
    indicator = { fg = '#89b4fa', bold = true },
    modified  = { fg = '#f9e2af' },
    term      = { fg = '#a6e3a1' },
    nofile    = { link = 'Statement' },
  },
})
```

`row` / `col` are relative to `anchor` (default `'SW'`): with `SW`, `row` is the window's bottom edge and `col` its left edge. To place the picker at the top-left instead, set `anchor = 'NW'` with e.g. `row = 1, col = 1`. Passing `row = false` / `col = false` returns to the automatic placement (`row = lines - 2`, `col = 0`).

All fields shown above are the defaults — omit any key to keep the default.

`notifications` controls `vim.notify` messages from the picker; setting `notifications = false` suppresses them. The default is `true`.

Calling `setup()` again rebuilds the configuration from the defaults merged with the options of that call, so overrides from a previous `setup()` are not carried over. Calling `setup({})` resets everything to the defaults.

When multiple open buffers share the same file name, the picker shows them with their parent directory (e.g. `a/init.lua`, `b/init.lua`) to tell them apart.

Icon strings should not contain leading or trailing spaces; the plugin adds the spacing when rendering rows. `dir`, `term`, `file`, and `current` are followed by a space, while `modified` is preceded by a space, so trailing spaces on the former or a leading space on `modified` in custom icons would double the spacing.

You can also open the picker programmatically or via a command:

```vim
:BufCtl
```

```lua
require('bufctl').open()
```

## Dependencies

- `nvim-web-devicons` (optional) — file-type icons in the picker. Gracefully skipped if absent.

## Help

See `:help bufctl` for the full documentation (setup, defaults, keymaps, commands).

To verify your environment (Neovim version, optional dependencies, module loading, and configuration), run:

```vim
:checkhealth bufctl
```
