# CPU and memory runaway: findings and capture playbook

Incident (2026-07-06): after about an hour of an interactive nvim session
(editing a Go project), CPU sat near 96% across three processes with a reported
"400+ GB virtual memory."

## What the audit established

- **The 400 GB virtual memory is a red herring.** On Apple Silicon macOS every
  process shows roughly 435 GB of reserved address space, not real memory. Even
  WindowServer shows 437 GB. Watch RSS and %CPU only.
- **The three hot processes were never identified.** That is the missing evidence.
  Run step 1 below the moment it recurs.
- A 78-agent audit of all ~8,800 lines of config found no runaway loop, timer, or
  watcher that could sustain 96% CPU or ramp up after an hour. Every claimed hot
  loop was refuted or measured to be microscopic; the block_guides recompute, for
  example, is about 1.1 ms per keystroke, near 1% CPU.

## Best current explanation (partial)

1. **Ollama runner.** minuet fires a FIM completion at qwen2.5-coder:7b about once
   a second while typing (`auto_trigger_ft = {"*"}`, throttle 1000 ms, debounce
   400 ms, `--max-time 3`, all verified working). A 7b prefill per second keeps the
   runner near 100% by design, but only while typing, and it stops about 3 seconds
   after the last keystroke. If the runner shows 96% CPU rather than GPU, the Metal
   offload failed; check the GPU column of `ollama ps` during the burn.
2. **gopls.** The "semantic_tokens: no package metadata" errors were a two-second
   startup race (four log lines), not a loop. Neovim 0.12.3's semantic-tokens
   client does re-request after errored responses with no terminal error state (a
   real upstream weakness), but the log rules it out as this session's burner.
   gopls's own background typechecking was never profiled.
3. **nvim itself.** No confirmed mechanism exceeds a few percent CPU. If nvim was
   hot, `sample` it (step 2). One possibility not investigated: nvim, Ghostty, and
   WindowServer together in a redraw storm, which heats all three at once.

## Capture playbook

Run the first three within a minute of noticing the burn; everything else was
guesswork for lack of them.

1. Name the processes:
   ```sh
   ps -Ao pid,ppid,pcpu,pmem,rss,etime,command -r | head -20   # x3, 10s apart
   ps -o ppid= -p <hot-pid>                                    # child of nvim?
   ```
2. Wall-clock profile each hot pid:
   ```sh
   sample <pid> 10 -file ~/sample-<name>.txt
   ```
3. Check whether RSS actually grows:
   ```sh
   while :; do date; ps -o pid=,rss=,pcpu= -p <p1>,<p2>,<p3>; sleep 60; done | tee ~/leak.log
   ```
4. Ollama: `ollama ps` (CPU vs GPU column) and
   `grep -c /v1/completions ~/.ollama/logs/server.log` per minute.
5. gopls: pre-arm `cmd = { "gopls", "-debug=localhost:6060" }` in lsp.lua, then
   `curl 'localhost:6060/debug/pprof/profile?seconds=15' -o /tmp/gopls.pb.gz` and
   `go tool pprof -top /tmp/gopls.pb.gz`.
6. In-nvim spot checks:
   ```vim
   " autocmd stacking (nvim-tree handlers registered without a group)
   :lua print(#vim.api.nvim_get_autocmds({event="FocusGained"}))
   " event-loop spin at idle (hands off keyboard; thousands = spinning timer)
   :lua local a=vim.uv.metrics_info().loop_count; vim.defer_fn(function() print(vim.uv.metrics_info().loop_count-a) end, 5000)
   " libuv handle census: run twice 30 min apart; growing timer/process/fs_event = leak
   :lua local c={}; vim.uv.walk(function(h) local t=h:get_type(); c[t]=(c[t] or 0)+1 end); vim.print(c)
   " in-flight LSP request pileup
   :lua vim.print(vim.tbl_map(function(c) return {c.name, vim.tbl_count(c.requests)} end, vim.lsp.get_clients()))
   ```

## Defects found and fixed (2026-07-06)

The audit turned up several real but minor defects, all fixed with a red-green
test (unit, smoke, and e2e suites green). One of them was the test suite leaving
headless `nvim` children behind; the fix made then was not enough, and
[Test runs that leave an nvim behind](#test-runs-that-leave-an-nvim-behind) has
what replaced it.

| Where | Defect |
| --- | --- |
| `Makefile` test targets | Plenary spawns one headless nvim child per spec and never reaps hung ones; about 35 orphans (~6 MB each) had accumulated since June. `scripts/run-plenary.sh` was added to kill the harness's process group afterwards, which left the gaps described below. |
| `lua/config/ai_models.lua` (library scrape) | The fallback curl had no `--max-time`; a stall wedged `active_scrape` for the session, killing `<C-u>`. |
| `lua/config/ai_models.lua` (`pull_model`) | The streaming curl had no watchdog; a wedged ollama daemon wedged `active_pull` for the session. |
| `lua/config/telescope_smart.lua` (`_list_all_async`) | The rg/fd walk had no timeout, unlike every other git spawn in the file. |
| `lua/plugins/nvim-tree.lua` | Three autocmds registered without an augroup; re-sourcing or `:Lazy reload` stacked duplicate handlers, multiplying git spawns per `FocusGained`. |
| `lua/config/statusline.lua` + `lua/config/review_base.lua` | `FocusGained` swept every loaded buffer with no per-root dedup, firing N identical `git rev-parse` spawns per alt-tab plus cache invalidation forcing sync re-validation. Burst churn, not sustained CPU. The fix's in-flight guard is released only by `on_done`, so each spawn carries a timeout and the fan-out is `pcall`ed; a hung `git` would otherwise wedge it and drop every later sweep. |
| `lua/util/git.lua` | `root_cache` cached only successes, so every non-repo buffer re-ran a synchronous `git rev-parse ... :wait(2000)` on each miss, stalling the main thread on buffer churn. |
| `lua/config/nvim_tree_git.lua` | `refresh_labels` bypassed the in-flight dedup, overlapping whole-tree `git status` pipelines during rebases and rapid refreshes. |

The timer-handle discipline these defects exposed is why the [file
picker's](smart-files.md) loading float reuses one lazily created `vim.uv` timer
rather than allocating one per press.

## Processes that outlive nvim

Two reports, two different answers. "nvim starts lots of processes on multiple
ports and they never go away" came from the terminal's sidebar, not the config.
"Node processes stay open after nvim is closed" was real: the save-time daemons,
below.

- **Language servers exit with nvim.** In a PTY reproduction on a polyglot repo,
  dprint, ts_ls (with its two tsservers) and gopls (with its telemetry child) all
  talked stdio, none listened on a port, and all were gone 3 s after `:qa!`.
  nvim's `--embed` server and every child run with no controlling tty, so a
  tty-based port scan cannot attribute anything to nvim. A second pass added
  jsonls, oxlint and oxfmt (both `node … --lsp`) and every way of closing nvim:
  `:qa`, a hangup to the UI process, killing the terminal pane, and SIGKILL of
  either the UI or the `--embed` server. Nothing was left after 2 s in any of
  them. Neovim does not wait for a server to answer `shutdown` and never
  signals it (`exit_timeout` defaults to false, and LSP servers are spawned
  detached); they go because their stdin closes, which is why the way nvim
  dies does not matter.
- **Sidebar port badges are not live processes.** The ports cmux showed had no
  socket behind them. cmux scans each panel (`ps -t` plus `lsof -sTCP:LISTEN`,
  driven by shell preexec/precmd hooks, no timer) and keeps ports per panel
  across restarts; detached daemons (ppid 1, no tty) are invisible to it. Its
  scan included the root-owned `login` on each panel's tty, failed to inspect
  it, marked itself incomplete, and so never retired a port it had once seen —
  fixed upstream in cmux PR #9324. Check `lsof -nP -iTCP:<port>` before
  suspecting the config.
- **The only path in the config that can start Ollama** is the `ollama list`
  fallback in `lua/config/ai_models.lua`.

### The save-time daemons

prettierd and eslint_d are the two things the config starts that are built to
outlive it: the first call forks a detached daemon, reparented to init, and
neither is told when the editor goes. Left alone, after a clean `:qa`:

| Daemon | How many | Size | Goes away |
| --- | --- | --- | --- |
| prettierd | one per working directory it formatted in (`CORE_D_DOTFILE=.prettierd@<cwd>`) | ~70 MB | never: no idle timeout, no parent watch |
| eslint_d | one per ESLint install; the bundled one is titled `eslint_d - global` | ~80 MB | after 15 idle minutes |

Both retitle themselves, so `ps` shows `prettierd` and `eslint_d - …` where a
process monitor that lists executables shows `node`. A search for `node` in
`ps` output finds neither.

`lua/config/tool_daemons.lua` ties both to the session that started them:

- **eslint_d** has a switch for it. `ESLINT_D_PPID` is set to nvim's pid at
  startup, and the daemon polls that pid every second and exits when it is
  gone, crash and SIGKILL included. A parent pid turns eslint_d's idle exit
  off, so `ESLINT_D_IDLE=15` is set beside it.
- **prettierd** has none, so nvim stops its own daemons on `VimLeavePre`.
  conform hands the formatter a runtime dir that belongs to the session,
  `<state>/tool_daemons/<pid>/prettierd`, where prettierd keeps a portfile per
  daemon; `prettierd stop` against that directory stops exactly the daemons
  this session started and nobody else's. The stop is synchronous (30 ms with
  two daemons up) and a session that never formatted pays nothing.
- **A session that dies without its exit hook** (SIGKILL, a crash) leaves its
  prettierd daemons up. Every startup lists `<state>/tool_daemons`, and stops
  the daemons of any pid that is no longer running.

The cost is a cold start per project per session, where before the daemon was
still warm from last time: about 0.2 s on the first save against 0.04 s after.

The test suite was a source of its own. With mason's bin dir on `PATH`,
`tests/spec/e2e/format_on_save_spec.lua` formats through the real prettierd, and
every run left one daemon behind, with a deleted temp directory as its working
directory. That is likely where a good share of the strays came from, since
agents run the suite far more often than a person saves a JSON file.

Three things the first versions got wrong, none of them visible to a `:qa` test:

- The runtime dir was first put in Neovim's temp dir. When nvim is ended by a
  signal, which is what closing the terminal amounts to, it deletes that
  directory before `VimLeavePre` runs. The portfiles were gone when the hook
  looked, so it stopped nothing, and the daemons were left with no record of
  them on disk. `stdpath("run")` is the same directory unless
  `XDG_RUNTIME_DIR` is set.
- The startup sweep ran `prettierd` off `PATH`. mason.nvim is what puts its bin
  dir there and it loads on the first file, so at startup the name resolved to
  nothing and the spawn failed quietly. The stop now falls back to mason's copy
  by path.
- The runtime dir was resolved on first use. An isolated spec points
  `XDG_STATE_HOME` at a temp tree and deletes it when it is done, so a directory
  resolved inside one was gone before that spec's nvim exited, and the suite
  kept leaking exactly as before. `setup()` now fixes the directory at startup,
  under the state dir nvim began with.

To check a machine: `ps -axo pid,ppid,etime,rss,command | grep -E
'^ *[0-9]+ +1 .*(prettierd|eslint_d)'` lists daemons that belong to no session.
`tests/spec/e2e-lsp/tool_daemons_spec.lua` runs a real child session through
each exit and fails if a daemon is left in its project.

## Test runs that leave an nvim behind

Two rounds. The first (2026-07-06) found about 35 orphaned plenary children and
added `scripts/run-plenary.sh`, which ran the harness in its own process group
and killed the group when the harness exited. The second (2026-12-14) found
seven more, all started after that script existed: headless `nvim` processes
with parent pid 1 and no tty, idle, between 4 and 56 days old.

### Why a child outlived its run

Each of these was reproduced on 2026-12-14:

- **A headless `nvim` does not exit when its parent does.** Start one under a
  shell and kill the shell: it is still there, now a child of pid 1.
- **A spec that never reaches plenary's `:cquit` leaves its child idle for
  good.** `plenary.busted` quits only after the file has run to its end. An
  error outside `describe()` escapes it, and so does a `coroutine.yield()`; a
  `vim.fn.input()` or a wait that never returns never gets there. In each case
  the child sits in the event loop using no CPU. (`confirm()` answers itself in
  a headless nvim and is harmless.)
- **Plenary quits without ending the children it stopped waiting for.** In the
  default parallel mode its harness waits 50 s for the spec files and then
  quits. Only `sequential` mode signals a file that timed out.
- **A child of `PlenaryBustedFile` never loaded a tests init.** The harness
  passes `--noplugin` and no `-u` unless it is given `minimal_init`, and
  `PlenaryBustedFile` takes no options. So the child booted the real `init.lua`
  with the user's ShaDa and swap directory, and without `tests/` on
  `package.path`. 16 of the 74 unit specs begin with
  `require("helpers.nvim_env")`, outside `describe()`: the require failed, the
  error escaped, and the child idled. Six of the seven orphans had exactly this
  command line. The recipe for running one spec, in `tests/README.md` and in a
  memory note, produced it.
- **The script did not reap when it was killed itself, nor outside its
  group.** Job control put the harness in a process group of its own, so
  `SIGKILL` or `SIGHUP` of the script (it trapped only `INT` and `TERM`) left
  that group running with nothing to end it. And `jobstart()` gives a child a
  session of its own: an nvim that a spec started that way survived even a
  normal exit of the script.

One orphan is not explained. Its command line (`--noplugin -u` with the full
init) is what a directory run produces, through the script or typed by hand.
Every spec file committed at the time was run as such a child, all 128 of them,
and each exited by itself. So it was a spec still being written that day or a
run whose script was killed; which one is not known.

### What contains a run now

A run is the nvim that runs plenary's harness (the runner), one child nvim per
spec file, and whatever those start. `tests/helpers/containment.lua` is loaded
by both tests inits, so it is in every nvim of a run however the run was
started.

| Layer | Where | What it ends |
| --- | --- | --- |
| Parent watch | every nvim that loads a tests init | Itself, once the process that started it is gone: `SIGTERM`, then `SIGKILL` 2 s later. The watch is on a thread of its own, because the nvim worth ending is often stuck in Lua and services neither a timer nor a signal. |
| Harness | the runner | Each spec file it stops waiting for. It prints `Timed out after <n> ms, terminating: <spec>`, sends `SIGTERM`, prints what the spec wrote before it hung, and fails the run. It also starts every child with the runner's init, whichever `PlenaryBusted…` command was used. |
| Sweep on exit | `scripts/run-plenary.sh` | Everything left of the run when the script returns, on a normal exit and on `INT`, `TERM` and `HUP`. Done by `scripts/reap-test-run.sh`. |
| Guard | a `reap-test-run.sh watch` process the runner leaves in a session of its own | The same sweep, once the runner is gone. This is what still works when the runner or the script got `SIGKILL`. |

The sweep finds a run two ways. The runner leads a process group when the
script started it, and the kernel keeps that list. And every process of the
run inherits `NVIM_TEST_RUN`, which follows it into another session and
outlives its parent. `scripts/test-run-members.lua` reads it back from each
process's environment. Both are the run's own, so runs going on at the same time
do not touch each other (two unit lanes, the e2e lane and the containment check
were run at once to confirm it). A run started from inside another gets a value
nested in the outer one, so the outer sweep takes it too.

Reading environments does not go through `ps`, which is setuid root and which an
agent's command sandbox refuses to start. `tests/helpers/process_table.lua` asks
the kernel instead: `proc_listallpids` and `sysctl(KERN_PROCARGS2)` through
LuaJIT's `ffi` on macOS, `/proc` on Linux. In the sandbox those calls answer for
the processes the same command started and refuse every other one, which is all a
sweep needs. Two things came with the change:

- A process is matched by a variable in its environment, not by text in a line
  of `ps` output. The old match also took a process that only mentioned the
  run's `NVIM_TEST_RUN=...` in its arguments, as the shell of an agent does when
  it typed the value, and ended it.
- No pid is kept. A process is signalled in the moment its environment has been
  read, so there is no list that could go stale and point at a reused pid.

Signals go `SIGTERM` first and `SIGKILL` after 2 s. An nvim that can still act
on the first runs its exit hooks, which is where the prettierd daemons above
are stopped. Both tests inits turn the swapfile off, and the children of a run
now always load one, so an nvim ended by `SIGKILL` leaves no swapfile behind.

Run one spec with `make test-file FILE=tests/spec/<lane>/<name>_spec.lua`.
`NVIM_TEST_TIMEOUT_MS` raises plenary's 50 s for a slow one.

`make test-containment` (part of `make test`) is the regression check:
`tests/containment/check.lua` runs specs that never finish through the script,
through `make test-file`, and through both `PlenaryBusted…` commands typed by
hand. One fixture errors outside `describe()`, one loops for ever, one starts a
detached nvim of its own, one dies of `SIGTERM` instead of catching it. Each run
is ended by its own timeout, by `INT`, `TERM`, `HUP` or `KILL`, or by killing the
shell above it, and the check fails if a process of the run is alive 15 s later,
or 1 s later where the script was there to sweep. Each layer, and the lookup the
sweep works by, was switched off in turn, inside the sandbox and outside, to see
the check fail without it. The guard covers for a missing parent watch, so one
scenario runs without a guard. A machine that goes to sleep during the check
fails it.

### The part of plenary this leans on

The harness layer is `adopt_harness` in `tests/helpers/containment.lua`. It wraps
`test_directory`, `test_file` and `Job.join`, and reads or sets four fields of a
job (`handle`, `is_shutdown`, `nvim_busted_path`, `code`). Plenary promises none
of them. The wrap stays, for two reasons:

- A runner of our own would not end the reliance. The children still run their
  spec through `plenary.busted`, and the `PlenaryBusted…` commands come from
  plenary's own plugin file and call its harness module, so a runner would have
  to take that module's place to be reached by them.
- It would be more code than the wrap, for the same result: start the children,
  collect what they print, wait, and turn exit codes into one.

What the wrap needs is a check when plenary moves. `make update` is the only
thing that moves it, and it now ends with `make test-containment`. To see that
the check notices, each of those names was renamed in a copy of plenary in turn:
every one made it fail. `code` did not at first, which is why one fixture dies of
its signal.

### Limits

- macOS gives out no environment for the programs it ships (`/bin/sh`,
  `/bin/sleep`), and `ps -E` never showed one either. One that a spec starts in a
  session of its own, and that does not end by itself, is not found. A shell
  between a spec and an nvim is no obstacle: the nvim inherits the mark.
- On a system that is neither macOS nor Linux, or with an nvim built without
  LuaJIT's `ffi` on macOS, the sweep covers the process group only. The check
  then says so and leaves the detached fixture out.
- Linux was tested in a Debian container, with no sandbox: the whole check
  passes there, and the unit, smoke and e2e lanes leave nothing behind.
- A process started with a cleared environment carries no mark. Nothing in the
  suite does that. On 2026-12-16 all four lanes were run with every descendant
  followed by parent pid, about 6000 of them, and only the sweep's own helper
  was without it. `nvim-lint` does clear the environment for a linter that sets
  `env`; `eslint_d`, the one configured here, does not set it.
- A run on the real config has none of this, but it does not start either.
  `nvim --headless -c "PlenaryBustedDirectory ..."` with no `-u` answers
  `E492: Not an editor command`, because nothing loads plenary at startup. The
  nvim then stays open, as any headless nvim without a `qa` does, so end it.
  The commands appear once Telescope or another plugin has pulled plenary in, and
  `:lua require("plenary.test_harness")` does the same; neither happens by
  accident, so `init.lua` carries no guard against it.

### Checking a machine

```sh
ps -axo pid,ppid,etime,command | awk '$2 == 1' | grep 'nvim.* --headles[s]'
```

lists headless nvims that belong to nobody. The bracket keeps the pattern from
matching the command line it was typed in, which otherwise reports one process
too many.
