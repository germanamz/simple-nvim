# Tests

Test harness for this Neovim configuration. Specs run via [plenary.nvim](https://github.com/nvim-lua/plenary.nvim)'s busted-style runner against a deterministic, pre-warmed plugin cache.

## One-time setup

```sh
make warm
```

Populates `~/.local/share/nvim/lazy/` with all plugins at the revisions pinned in `lazy-lock.json`, plus Mason tools (`mason-tool-versions.lock`) and treesitter parsers (`parser-revisions.lua`). Re-run after pulling in pin changes.

## Running tests

| Command          | What it runs                                         |
| ---------------- | ---------------------------------------------------- |
| `make test`      | unit + smoke + e2e, then the containment check (the default fast lane) |
| `make test-unit` | unit tests against the plenary-only minimal harness  |
| `make test-smoke`| smoke tests against the full init (no real LSP)      |
| `make test-e2e`  | end-to-end tests against the full init               |
| `make test-lsp`  | slow LSP end-to-end tests (excluded from `make test`)|
| `make test-mod`  | the Claude Code mods' own tests, via `claude plugin test` (excluded from `make test`)|
| `make test-file FILE=…` | one spec file, with the init its lane uses  |
| `make test-containment` | checks that no way of running or ending a run leaves a process behind |

### Running a single spec file

```sh
make test-file FILE=tests/spec/<dir>/<file>_spec.lua
```

The file runs the way its lane runs it: `scripts/run-plenary.sh` picks `tests/minimal_init.lua` for a spec under `tests/spec/unit/` and `tests/full_init.lua` for any other, and the child gets the same init. To give a slow spec longer than plenary's 50 s, set `NVIM_TEST_TIMEOUT_MS`:

```sh
NVIM_TEST_TIMEOUT_MS=120000 make test-file FILE=tests/spec/e2e-lsp/leanls_spec.lua
```

This is the only supported way to run one spec. Do not type `nvim --headless -c "PlenaryBusted…"` yourself: a run started that way is still contained (see below), but it skips the script's process group and its sweep on the way out, so cleanup happens a moment after the command returns instead of before.

### In an agent's command sandbox

`make test-unit`, `make test-file` on a unit spec and `make test-containment` work there. The unit lane exits 0 with the file-watch cases of `tests/spec/unit/git_head_spec.lua` pending: macOS serves directory watches through FSEvents, which the sandbox denies. The containment check skips the scenarios on the full init, which cannot write its bytecode cache there. Every other lane needs the sandbox off.

### No run leaves a process behind

A headless `nvim` does not exit when its parent does, and plenary quits without ending the spec children it stopped waiting for. A spec that never reaches plenary's `:cquit` (an error outside `describe()`, a wait that never returns, a loop) used to leave its child running for good once the run was over. Three things now prevent that, and `make test-containment` fails if any of them stops working:

- Every `nvim` that loads a tests init exits once the process that started it is gone, even when its main thread is stuck in Lua (`tests/helpers/containment.lua`).
- The `nvim` running the harness names each spec it gives up on (`Timed out after 50000 ms, terminating: <spec>`), ends it, and fails the run. What the spec printed before it hung follows, and usually says why.
- `scripts/reap-test-run.sh` ends everything else the run started: on the way out of `scripts/run-plenary.sh`, and from a guard process the runner leaves behind, which still does it when the runner or the script is killed with `SIGKILL`.

Kills are scoped to the run: its process group, and the processes that inherited its `NVIM_TEST_RUN` value. Other runs going on at the same time are left alone. `docs/leak-diagnostics.md` has the history and the limits.

## Updating pins

```sh
make update
```

Bumps `lazy-lock.json`, `mason-tool-versions.lock`, and `parser-revisions.lua` to current versions, then runs `make test-containment`, because containment wraps parts of plenary that an update can change. Review the diff and commit.

## Layout

```
tests/
├── README.md             — this file
├── minimal_init.lua      — plenary-only harness (unit tests)
├── full_init.lua         — real init.lua + lazy-resolved plugin specs (smoke, e2e, e2e-lsp)
├── containment/
│   ├── check.lua         — `make test-containment`: specs that never finish, run and ended every way
│   └── fixtures/         — those specs (not part of any lane)
├── helpers/
│   ├── containment.lua   — loaded by both inits: no nvim of a run outlives it
│   ├── process_table.lua — every readable process with its arguments and environment, without `ps`
│   ├── nvim_env.lua      — isolated XDG dirs; symlinks the host's lazy cache
│   ├── wait.lua          — vim.wait wrappers (wait_for, wait_for_buffer, wait_for_event)
│   ├── keymap_probe.lua  — resolve a keymap to its callback/rhs without firing it
│   └── git_fixture.lua   — build deterministic temp git repos for gitsigns tests
└── spec/
    ├── unit/             — pure-lua unit tests; no plugin loading
    ├── smoke/            — full init loads cleanly; commands and keymaps registered
    ├── e2e/              — user-visible behaviors end-to-end (no real LSP)
    └── e2e-lsp/          — slow lane: real language servers
```

Only the `e2e-lsp/` lane still ships a `_placeholder_spec.lua`. It now holds a self-skipping real `lua_ls` end-to-end spec: it runs the assertions when `lua-language-server` is on `PATH` and otherwise marks itself pending, so the slow lane never fails just because a machine lacks the language server.

`docs/superpowers/testing.md` covers the determinism pins behind `make warm`, why the suite needs the agent command sandbox disabled, and the headless-harness constraints (no insert mode in a telescope prompt, `CursorMoved` never firing, ~43-row windows) that shape how specs are written.
