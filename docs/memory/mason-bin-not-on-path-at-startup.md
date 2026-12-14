---
type: memory
title: "Mason's bin dir is not on PATH at startup"
kind: reference
description: "mason.nvim adds its bin dir to PATH when it loads, on the first file; a mason tool spawned from init.lua raises ENOENT, and the slow test lane hides it because it runs with that dir already on PATH."
---

# Mason's bin dir is not on PATH at startup

Found 2026-12-14. `lua/config/tool_daemons.lua` ran `prettierd stop` from
`init.lua` and it did nothing, on every start, with no message.

- mason.nvim is what prepends `stdpath("data")/mason/bin` to `PATH`, and here it
  loads lazily, as a dependency of the plugins that load on `BufReadPre`. Before
  the first file is opened, `vim.fn.executable("prettierd")` is 0.
- `vim.system` raises ENOENT synchronously for a missing binary. Code that has a
  reason to `pcall` the spawn turns the miss into silence.
- Anything that runs a mason tool at startup has to name it by path
  (`stdpath("data") .. "/mason/bin/<tool>"`) or wait for mason to load.
- The slow lane cannot catch this as it is normally run: it needs mason's bin
  dir on `PATH` to do anything ([[nvim-test-lsp-needs-mason-path]]), so a child
  nvim started from a spec inherits a `PATH` no real session starts with. Strip
  the `/mason/bin` entry from the child's `PATH` when the code under test runs
  at startup.
- A real session in a private tmux server ([[nvim-tmux-probe]]) showed it at
  once, because that starts from the shell's `PATH`.
