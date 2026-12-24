# BufCtl

Neovim Lua plugin — buffer switching/management picker opened via `<leader>b`.

## File structure

```
lua/bufctl/
├── init.lua      Public API: `M.setup(opts)`, `M.open()`, `:BufCtl` command, `<leader>b` keymap
├── config.lua    Configuration with defaults; `setup()` rebuilds from defaults on every call
├── bufinfo.lua   Buffer info collection (pure data, no UI)
└── picker.lua    Float window picker class (window lifecycle, rendering, keymaps, actions)
plugin/
└── bufctl.lua    Auto-loaded: `require('bufctl')`
```

## Entrypoints

- `lua/bufctl/init.lua:1` — module root
- `M.setup(opts)` — user configuration call
- `M.open()` — creates a `Picker` instance and opens it
- Command `:BufCtl` — equivalent to `M.open()`

## Dependencies

| Dependency | Required? | Notes |
|---|---|---|
| `nvim-web-devicons` | No | Gracefully skipped via `pcall` if absent |

No other external deps. Confirmation uses `vim.fn.input` (built-in).

## Keymaps (BufCtl float window)

| Key | Action |
|---|---|
| `<leader>b` | Open picker (configurable via `setup({keymaps={open='...'}})`) |
| `<Enter>` | Switch to selected buffer |
| `s` | Open selected buffer in a horizontal split |
| `v` | Open selected buffer in a vertical split |
| `t` | Open selected buffer in a new tab |
| `D` | Delete selected buffer (confirms via input if modified) |
| `q` / `<Esc>` | Close picker |

## State

Persists picker window across calls via global vars `vim.g.bufctl_bufnr` and `vim.g.bufctl_winid`. The original `guicursor` is saved in `vim.g.bufctl_orig_guicursor` while the picker is open and restored on close.

## Language

All comments, notifications, and UI strings are in Japanese.

## Testing

Run the test suite with:

```bash
nvim --headless --cmd "set rtp+=." -l tests/run.lua
```

No test framework dependency — runner is plain Lua with Neovim API. Exit code 0 = all pass.

## No tooling

No build step, formatter, linter, or CI.
