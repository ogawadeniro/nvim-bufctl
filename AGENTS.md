# BufCtl

Neovim Lua plugin — buffer switching/management picker opened via `<leader>b`.

## Development conventions

- Code comments are in Japanese.
- User-facing text (`:help bufctl`, keymap help window, notification messages, README) is in English.

## Context notes

Specification and development notes live under `.opencode/notes/`. Start from `.opencode/notes/INDEX.md`, which indexes the specification notes.

Key notes:

- `.opencode/notes/spec/bufctl/overview.md` — module layout and public API
- `.opencode/notes/spec/bufctl/config.md` — configuration defaults and merge behavior
- `.opencode/notes/spec/bufctl/bufinfo.md` — buffer info collection
- `.opencode/notes/spec/bufctl/picker-window.md` — picker window state and rendering
- `.opencode/notes/spec/bufctl/picker-actions.md` — picker keymaps and actions
- `.opencode/notes/spec/bufctl/preview.md` — preview window
- `.opencode/notes/spec/bufctl/help.md` — keymap help window
- `.opencode/notes/spec/bufctl/health.md` — `:checkhealth bufctl`
- `.opencode/notes/spec/bufctl/docs.md` — user-facing documentation and doc tests
- `.opencode/notes/spec/bufctl/tests-ci.md` — test suite and CI
- `.opencode/notes/spec/neovim-compat/picker-and-tests.md` — Neovim version compatibility

When changing behavior, update the relevant context notes as well.
