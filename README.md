# BufCtl

A minimal Neovim plugin to list and switch between open buffers via a floating window picker.

Open the picker with `<leader>b` (configurable), then press `<Enter>` to jump, `s` to open in a horizontal split, `v` to open in a vertical split, `t` to open in a new tab, `D` to delete, `p` to toggle a preview of the selected buffer, `P` to move focus between the picker and the preview, `g?` to show the keymap help (close the help with `q` / `<Esc>` / `g?`), or `q` / `<Esc>` to close.

The preview opens as a focusable floating window next to the picker, loads all lines of the selected buffer so long buffers can be scrolled with normal cursor motions while it has focus, updates as the selection moves, and closes together with the picker. Press `p` again in either the picker or the preview to hide it; closing it while the preview has focus returns focus to the picker. While the preview has focus, the close keys (`q` / `<Esc>` by default, configurable via `keymaps.close`) close only the preview and return focus to the picker.

Each floating window shows a left-aligned title on its top border when a border is drawn. The titles include one space before and after the text: `" BufCtl "` for the picker, `" BufCtl Help "` for the help, and `" BufCtl Preview "` for the preview.

The keymap help (`g?`) shows the configured keymaps and the styles for each buffer state, and opens next to the picker on the side with the wider remaining space (right on a tie), touching the picker's outer border with no gap so their borders do not overlap. If the help does not fit on the chosen side but fits on the other side, it is placed on the other side. Vertically it is aligned with the picker's top or bottom according to the picker's anchor and clamped inside the available area (excluding the tabline, statusline, and command line). If the help is taller than the available area, its top aligns with the top of the available area and the bottom may extend past it. If the help is wider than the screen, its left edge is clamped to 0 and the right side may extend off-screen.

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
" Then run :PlugInstall and restart Neovim.
```

**vim.pack.add** (Neovim 0.12+ built-in)

```lua
vim.pack.add({ 'https://github.com/ogawadeniro/nvim-bufctl' })
```

## Setup

An explicit `setup()` call is required.

defaults:

```lua
require('bufctl').setup({
  notifications = true, -- Set to false to suppress INFO and lower notifications (WARN/ERROR are always shown).
  icons = {
    no_name = "󱪟", -- Icon for No Name (unnamed) buffers.
    term    = "",
    file    = "",
  },
  keymaps = {
    open   = '<leader>b',
    select = '<Enter>',
    split  = 's', -- Open the selected buffer in a horizontal split.
    vsplit = 'v', -- Open the selected buffer in a vertical split.
    tab    = 't', -- Open the selected buffer in a new tab.
    delete = 'D',
    preview = 'p', -- Toggle a preview of the selected buffer.
    preview_focus = 'P', -- Toggle focus between the picker and the preview.
    help   = 'g?', -- Show the keymap help in a floating window.
    close  = {"q", "<Esc>"}, -- Must be a table.
  },
  window = {
    border    = 'rounded',
    style     = 'minimal',
    relative  = 'editor',
    position  = 'bottom-left', -- 'top-left', 'top-right', 'bottom-left', or 'bottom-right'.
    anchor    = false, -- Override the position's anchor ('NW'/'NE'/'SW'/'SE'); other values use the position.
    max_width = 80, -- Max display width in cells; longer rows end with '…'.
    row       = false, -- Override the window row (number); false uses the position.
    col       = false, -- Override the window column (number); false uses the position.
  },
  highlights = {
    current  = { underline = true }, -- Underline the current buffer name.
    modified = { fg = '#f9e2af' }, -- Yellow name for modified buffers.
    term     = { fg = '#a6e3a1' }, -- Green name for terminal buffers.
    nofile   = { fg = '#6c7086' }, -- Muted color for No Name buffers.
  },
})
```

`position` places the picker against one of the four screen corners: `'top-left'`,
`'top-right'`, `'bottom-left'` (default), or `'bottom-right'`. An invalid value falls
back to `'bottom-left'`. The top corners (`'top-left'`, `'top-right'`) keep a margin for
the visible tabline, and the bottom corners (`'bottom-left'`, `'bottom-right'`) keep a
margin for the visible statusline and command line. When the tabline or statusline is
hidden, there is no margin for it and the picker sits flush against that screen edge.
The window width matches the widest rendered row (no extra padding).

The corner coordinates of `position` assume `relative = 'editor'`. If you change
`relative`, adjust `anchor`, `row`, and `col` to match the new positioning context.

The preview panel (`p`) opens as a focusable floating window on the side with
the wider remaining space (right on a tie), touching the picker's outer border
with no gap, and fills the remaining width and the available height (excluding
the tabline, statusline, and command line). When the screen is too narrow or
too short to fit the preview borders plus at least one cell of content, the
preview is not shown. It loads all lines of the selected buffer so long buffers
can be scrolled with normal cursor motions while the preview has focus, keeps
the full available height even when the buffer has fewer lines, and updates its
placement and border as the selection moves, settings change, or the picker is
reopened. Press `p` again in either the picker or the preview to hide it;
closing it while it has focus returns focus to the picker. In the preview, the
close keys (`q` / `<Esc>` by default, configurable via `keymaps.close`) close
only the preview and return focus to the picker. Press `P` to move focus between
the picker and the preview.

`anchor`, `row`, and `col` override the values derived from `position`: `anchor` is
used only when it is one of `'NW'`, `'NE'`, `'SW'`, or `'SE'` (any other value,
including `false`, keeps the anchor from `position`). Numeric `row` / `col` override
that coordinate while the other stays on the automatic placement; `false` (or any
non-numeric value) keeps the placement derived from `position`. When overriding
`anchor`, specify `row` / `col` explicitly as needed for the desired position.

All fields shown above are the defaults — omit any key to keep the default.

`notifications` controls `vim.notify` messages from the picker; setting `notifications = false` suppresses INFO and lower notifications, while WARN and ERROR notifications are always shown regardless of this setting. The default is `true`.

Calling `setup()` again rebuilds the configuration from the defaults merged with the options of that call, so overrides from a previous `setup()` are not carried over. Calling `setup({})` resets everything to the defaults.

When multiple open buffers share the same file name, the picker shows them with their parent directory (e.g. `a/init.lua`, `b/init.lua`) to tell them apart.

Icon strings should not contain leading or trailing spaces; the plugin adds
the spacing when rendering rows. Each row has a one-space left padding and a
one-space right padding. After the left padding comes the buffer icon
(`no_name`, `term`, or `file`), followed by a single space and the buffer
name, so the file-type icon column lines up on every row. `no_name` is used
for `No Name` buffers. Leading or trailing spaces on any icon add extra
spacing.

Buffer state is shown by styling the buffer name rather than by an extra
icon or leading slot:

| State           | Appearance                                                |
| --------------- | --------------------------------------------------------- |
| Current buffer  | underlined buffer name                                    |
| Modified buffer | yellow buffer name (default `#f9e2af`)                    |
| Terminal buffer | green buffer name                                         |
| No name buffer  | disabled/muted color buffer name (displayed as `No Name`) |

These styles can be combined: the base color comes from the terminal or No
Name style, and current (underline) and modified (yellow) styles are applied
on top. For example, a current modified buffer has an underlined yellow name,
and a modified terminal buffer has a yellow name. A modified buffer is
yellow even when it is a terminal or No Name buffer. Configure them with
`highlights.current`, `highlights.modified`, `highlights.term`, and
`highlights.nofile`.

Highlight groups may use `link` (for example, `nofile = { link = 'Comment' }`).
The linked attributes are resolved and merged with the current and modified
styles.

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

See `:help bufctl` for usage documentation. See the sections above for detailed behavior.

To verify your environment (Neovim version, optional dependencies, module loading, and configuration), run:

```vim
:checkhealth bufctl
```
