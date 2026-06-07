# BufCtl

A minimal Neovim plugin to list and switch between open buffers via a floating window picker.

Open the picker with `<leader>b` (configurable), then press `<Enter>` to jump, `D` to delete, or `q` to close.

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

Then ensure `<leader>b` is available after startup. No explicit `setup()` call is required.

The plugin works out of the box — just install it and `<leader>b>` will be ready.

## Setup

`setup()` is optional. Call it only if you want to customize defaults:

```lua
require('bufctl').setup({
  icons = {
    dir     = " 󰉋 ",
    term    = "  ",
    file    = "  ",
    current = "▶",
    modified = " ",
  },
  keymaps = {
    open   = '<leader>b',
    select = '<Enter>',
    delete = 'D',
    close  = {"q", "<Esc>"}, -- Must be a table.
  },
  window = {
    border  = 'rounded',
    style   = 'minimal',
    relative = 'editor',
    anchor  = 'SW',
  },
})
```

All fields shown above are the defaults — omit any key to keep the default.

You can also open the picker programmatically or via a command:

```vim
:BufCtl
```

```lua
require('bufctl').open()
```

## Dependencies

- `nvim-web-devicons` (optional) — file-type icons in the picker. Gracefully skipped if absent.
