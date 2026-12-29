---
type: memory
title: "Nvim tests need sandbox disabled"
kind: project
description: "make test-smoke/test-e2e/test-lsp fail under an agent's command sandbox; run them with it disabled. test-unit and test-containment work inside it."
---

# Nvim tests need sandbox disabled

The smoke and e2e tiers (`make test-smoke`, `make test-e2e`, anything spawning a real headless nvim subprocess) FAIL under the default agent command sandbox. The isolated test nvim writes swap files, treesitter parsers, and git fixtures under `$TMPDIR` real paths inside the sandbox's temp dir, which fall outside the sandbox write allowlist (it covers a sibling path, not the per-user temp dir). Symptoms: `E303: Unable to open swap file`, checkhealth `ERROR is not writable`, and spurious git-status assertion mismatches in telescope_spec.

**Why:** sandbox write-denials, not config or test regressions — the suite is fully green (unit + smoke 41 + e2e 20) when run normally.

**How to apply:** run `make test`, `make test-smoke`, `make test-e2e`, `make test-lsp`, and `make test-file` on anything but a unit spec, with the command sandbox disabled. The e2e suite is the refactor golden net — see [[docs/superpowers/refactoring]].

What the sandbox does to each lane, as of 2026-12-16:

- The unit lane exits 0 there. The six file-watch cases in `tests/spec/unit/git_head_spec.lua` are pending, because the sandbox denies FSEvents ([[docs/superpowers/testing]]). A failure in this lane is a real one.
- A child on the full init dies before its spec starts, with `vim/loader ... EPERM ... luac`: it cannot write its bytecode cache.
- `make test-containment` covers every way of ending a run there and skips only the scenarios on the full init. `ps` is denied, so the sweep reads the process table from the kernel ([[docs/leak-diagnostics]]).
