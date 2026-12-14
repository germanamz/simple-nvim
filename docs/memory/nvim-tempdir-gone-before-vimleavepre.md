---
type: memory
title: "Nvim temp dir is gone before VimLeavePre on a signal exit"
kind: reference
description: "Ended by a signal, Neovim deletes its temp dir before VimLeavePre runs, so an exit hook cannot read anything kept under tempname() or stdpath('run'); a :qa test never shows it."
---

# Nvim temp dir is gone before VimLeavePre on a signal exit

Found 2026-12-14, when `lua/config/tool_daemons.lua` kept prettierd's portfiles
under `vim.fn.tempname()` and its `VimLeavePre` hook stopped nothing after the
terminal was closed.

- On `:qa` the order is `VimLeavePre`, then the temp dir is removed. On SIGTERM
  or SIGHUP it is the other way round: Neovim closes its memfiles first, which
  deletes the temp dir, and only then runs the exit autocmds (with `v:dying`
  set to 1). `vim.fn.tempname()` called inside the hook hands back a path in a
  new, empty directory.
- `stdpath("run")` is that same directory unless `XDG_RUNTIME_DIR` is set, so
  it is no better.
- Closing a terminal is this path: the UI process gets the hangup and sends the
  `--embed` server SIGTERM.
- For state an exit hook has to read, use `stdpath("state")` keyed by
  `vim.uv.os_getpid()`, and clean it up in the hook.
- Blocking in the hook is fine on both paths: `vim.wait` and
  `vim.system(...):wait()` behaved the same under `:qa`, SIGTERM and SIGHUP.

To test it, start a child `nvim --headless`, let it idle, and send it SIGTERM
(`tests/spec/e2e-lsp/tool_daemons_spec.lua` does this). A spec that only quits
passes with the bug in place.
