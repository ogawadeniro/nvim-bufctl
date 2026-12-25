# BufCtl

Neovim Lua plugin — buffer switching/management picker opened via `<leader>b`.

## File structure

```
lua/bufctl/
├── init.lua      Public API: `M.setup(opts)`, `M.open()`, `:BufCtl` command, `<leader>b` keymap
├── config.lua    Configuration with defaults; `setup()` rebuilds from defaults on every call
├── bufinfo.lua   Buffer info collection (pure data, no UI)
├── picker.lua    Float window picker class (window lifecycle, rendering, keymaps, actions)
└── health.lua    `:checkhealth bufctl` checks (version, optional dep, module load, config)
plugin/
└── bufctl.lua    Auto-loaded: `require('bufctl')`
doc/
└── bufctl.txt    Vim help (`:help bufctl`)
.github/
└── workflows/
    └── test.yml  GitHub Actions CI (tests, help tags, health)
```

## Entrypoints

- `lua/bufctl/init.lua` — module root
- `M.setup(opts)` — merges config and registers the global `<leader>b` keymap
- `M.open()` — creates a `Picker` instance and opens it
- Command `:BufCtl` — equivalent to `M.open()`

## Dependencies

| Dependency | Required? | Notes |
|---|---|---|
| `nvim-web-devicons` | No | Gracefully skipped via `pcall` if absent |

Requires Neovim 0.9.5+ (verified by `:checkhealth bufctl`). No other external deps. Confirmation uses `vim.fn.input` (built-in).

## Keymaps (defaults)

`<leader>b` is a global normal-mode mapping registered by `setup()`. The other keys are buffer-local in the picker; `p`, `P`, and `keymaps.close` also work in the preview window, and `q` / `<Esc>` / `keymaps.help` close the help window.

| Key | Action |
|---|---|
| `<leader>b` | Open picker (configurable via `setup({keymaps={open='...'}})`) |
| `<Enter>` | Switch to selected buffer |
| `s` | Open selected buffer in a horizontal split |
| `v` | Open selected buffer in a vertical split |
| `t` | Open selected buffer in a new tab |
| `D` | Delete selected buffer (current and terminal buffers are rejected; modified buffers require `y` confirmation via `vim.fn.input`) |
| `p` | Toggle preview of selected buffer (focusable float window) |
| `P` | Toggle focus between the picker and the preview |
| `g?` | Show keymap help in a floating window |
| `q` / `<Esc>` | Close picker |

In the preview window, normal cursor motions scroll through all lines of the target buffer (the preview loads every line), and the close keys (`keymaps.close`, default `q` / `<Esc>`) close only the preview and return focus to the picker while keeping the picker open.

## State

Persists picker window across calls via global vars `vim.g.bufctl_bufnr` and `vim.g.bufctl_winid`. The original return window is saved in `vim.g.bufctl_pre_winid` while the picker is open and cleared on close or external close. The original `guicursor` is saved in `vim.g.bufctl_orig_guicursor` when the picker is opened and restored by `Picker:close()` (the external-close path via `WinClosed` does not restore it).

Auxiliary float windows share state via globals: help uses `vim.g.bufctl_help_winid` / `vim.g.bufctl_help_bufnr`, and preview uses `vim.g.bufctl_preview_winid` / `vim.g.bufctl_preview_bufnr` plus the rendered target buffer `vim.g.bufctl_preview_target_bufnr` and its changedtick `vim.g.bufctl_preview_target_tick` (used to skip reloading and keep the scroll/cursor view when the picker is redisplayed for the same unchanged target). This state is checked lazily and cleaned up when its window or buffer is found invalid, when `Picker.new()` cannot reuse the picker window together with an existing preview (orphan), and when the picker closes (`Picker:close()` or external close via the `WinClosed` autocmd).

Float windows show left-aligned titles on their top border when a border is drawn. The title strings include a space at both ends: `" BufCtl "` (picker), `" BufCtl Help "` (help), and `" BufCtl Preview "` (preview). The help window opens next to the picker on the side with the wider remaining space (right on a tie), touching the picker's outer border without overlap when it fits on that side. If it does not fit on the chosen side but fits on the other side, it uses the other side. Vertically it is aligned to the picker's top or bottom by its anchor and clamped to the available screen area; if it is taller than the available area, its top aligns with the area's top and the bottom may extend past it. Horizontally, when neither side fits, it is clamped into the screen, so it may overlap the picker; if it is wider than the screen, its left edge is clamped to 0 and the right side may extend off-screen. The help is refreshed to follow picker relocation (`_ensure_window`) and size changes after buffer deletion (`_refresh_after_delete`).

## Language

Code comments are in Japanese. User-facing text—`:help bufctl`, the `g?` keymap help window, notification messages, and README—is in English.

## Testing

Run the test suite with:

```bash
nvim --headless --clean -l tests/run.lua
```

or `make test`. No test framework dependency — runner is plain Lua with Neovim API. Exit code 0 = all pass.

CI runs the suite on GitHub Actions (`.github/workflows/test.yml`) across Neovim 0.9.5, 0.10.4, 0.11.0, and stable.

Verify the health check and help tags locally:

```bash
nvim --headless --clean --cmd "set rtp+=." -c "checkhealth bufctl" -c "qa!"
nvim --headless --clean -c "helptags doc" -c "q"
```

## Tooling

No build step, formatter, or linter. CI runs the tests via GitHub Actions.
