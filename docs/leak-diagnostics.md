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
test (unit, smoke, and e2e suites green). The Makefile test targets now reap hung
plenary children through `scripts/run-plenary.sh`; use that wrapper for single-spec
runs too, since a direct `nvim --headless -c PlenaryBusted...` still strands
children (the run finishes but a live libuv handle keeps the process from exiting).
The wrapper runs the parent as its own process group and SIGKILLs what is left of
it, because a child wedged in Lua never services SIGTERM. Pre-existing orphans need
a one-time `pkill -f plenary.busted`.

| Where | Defect |
| --- | --- |
| `Makefile` test targets | Plenary spawns one headless nvim child per spec and never reaps hung ones; about 35 orphans (~6 MB each) had accumulated since June. Fixed with a timeout/trap wrapper. |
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
