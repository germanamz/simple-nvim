---
type: memory
title: "Nvim tests need sandbox disabled"
kind: project
description: "make test-smoke/test-e2e fail under the Claude sandbox; run nvim tests with the sandbox disabled"
---

# Nvim tests need sandbox disabled

The smoke and e2e tiers (`make test-smoke`, `make test-e2e`, anything spawning a real headless nvim subprocess) FAIL under the default Claude Bash sandbox. The isolated test nvim writes swap files, treesitter parsers, and git fixtures under `$TMPDIR` real paths inside the sandbox's temp dir, which fall outside the sandbox write allowlist (it covers a sibling path, not the per-user temp dir). Symptoms: `E303: Unable to open swap file`, checkhealth `ERROR is not writable`, and spurious git-status assertion mismatches in telescope_spec.

**Why:** sandbox write-denials, not config or test regressions — the suite is fully green (unit + smoke 41 + e2e 20) when run normally.

**How to apply:** run `make test`, `make test-smoke`, `make test-e2e`, `make test-lsp` and `make test-file` with `dangerouslyDisableSandbox: true`. The e2e suite is the refactor golden net — see [[docs/superpowers/refactoring]].

What the sandbox does to each lane, as of 2026-12-14:

- The unit lane boots there but is not clean: the same 8 examples failed with and without local changes (two clipboard cases in `tests/spec/unit/review_comments_spec.lua`, six file-watch cases in `tests/spec/unit/git_head_spec.lua`) and the other 1445 passed. Do not read those 8 as a regression.
- A child on the full init dies before its spec starts, with `vim/loader ... EPERM ... luac`: it cannot write its bytecode cache.
- `make test-containment` runs in a reduced form and says what it left out. `ps` is denied there, so the sweep by `NVIM_TEST_RUN` sees nothing and only the process group and each nvim's own parent watch contain a run ([[docs/leak-diagnostics]]).
