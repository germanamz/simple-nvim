---
type: memory
title: "A :quit inside a spec passes the lane"
kind: project
description: "Code under test that runs :quit ends the plenary child with status 0: the file reports as passing with every later example missing; make the quit refuse instead."
---

# A `:quit` inside a spec passes the lane

Found 2026-12-10, testing a `User PersistenceSavePre` hook whose bug was calling
`:quit` on the last window.

When the code under test quits Neovim, the plenary child for that spec file
exits with status 0. The lane prints the examples that ran before it, no
summary for the file, and counts the file as passing. Every later example in
the file is silently missing. A `VimLeavePre` autocmd calling `os.exit(1)` does
not help: the exit is already under way and the status stays 0.

**Why:** the first version of the regression test "passed" against the bug it
was written for. It only showed up because the output stopped four examples in.

**How to apply:** make the quit *refuse* rather than succeed. Leave a buffer
modified and hidden before triggering the code: `:quit` then raises E37, the
process stays up, and the test can assert `vim.v.errmsg == ""` (reset it
first). Clear `modified` afterwards so the teardown can wipe the buffer. And
when a spec file's output has no `Success:` / `Failed :` summary, treat the
file as failed whatever the exit code says. Related:
[[plenary-timeout-prints-nothing]].
