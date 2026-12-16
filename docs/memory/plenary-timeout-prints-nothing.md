---
type: memory
title: "Plenary timeout prints nothing"
kind: project
description: "A spec file past plenary's 50 s timeout printed nothing; the tests inits now name it, end it and print what it wrote. Retry loops must still stop on an LSP error reply."
---

# Plenary timeout prints nothing

Plenary by itself says nothing about a spec file that is still running when
its harness stops waiting (50 s by default): no `Fail` line, no
`Success:`/`Failed :` totals, at most the `Testing: <file>` header. It quits
and leaves the child running.

Since 2026-12-14 `tests/helpers/containment.lua` wraps the harness. Such a
file now gets a `Timed out after <n> ms, terminating: <spec>` line, is sent
SIGTERM, and whatever it printed before it hung follows, which usually says
why. The run fails. A child stuck in Lua prints nothing more;
`scripts/reap-test-run.sh` names it when it is killed.

It bit `tests/spec/e2e-lsp/python_navigation_spec.lua` when it was run against
plain pyright as a mutation check. A `vim.wait(60000, ...)` retry loop kept
re-sending `textDocument/implementation` to a server that answered `-32601`
every time, and the file never got as far as failing.

**Why:** e2e-lsp specs wait on slow servers, and a retry budget that covers a
slow machine also hides a server that will never answer.

**How to apply:** in a retry loop around an LSP request, treat `res.err` as
final: stop waiting and carry the message into the assertion. Keep the total of
an `it`'s waits well under 50 s on the failure path, or raise the limit for one
run with `NVIM_TEST_TIMEOUT_MS`. When a lane names a spec as timed out, read
what the spec printed before blaming the harness. See
[[nvim-test-lsp-needs-mason-path]] for running the lane at all.
