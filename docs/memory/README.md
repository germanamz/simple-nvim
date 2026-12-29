# Memory

What coding agents have learned working on this config, one fact per file.
Every session starts with this index (it is pinned in `tusk.toml`), so add a
line here for each new memory. `AGENTS.md` has the rules for writing one.

- [[nvim-tests-need-sandbox-disabled|Nvim tests need sandbox disabled]] — make test-smoke/test-e2e/test-lsp fail under an agent's command sandbox (cache/parser/git writes); run with sandbox off. test-unit and test-containment pass inside it.
- [[nvim-test-lsp-needs-mason-path|Nvim test-lsp needs mason PATH]] — plain make test-lsp self-skips as pending (exit 0); prepend ~/.local/share/nvim/mason/bin to PATH to exercise the real server.
- [[nvim-pty-probe-for-blink|Nvim pty probe for blink]] — verify blink menus/snippets in a real TUI via Python pty + --listen/--remote-expr; needs a draining reader thread or RPC deadlocks; `[` trigger vs mini.pairs finding.
- [[nvim-headless-no-insert-in-prompt|Nvim headless can't insert in prompt]] — headless e2e can't enter insert, and CursorMoved never fires in a script context (input is never drained); use nvim_exec_autocmds, or a PTY + --remote-send for real keys.
- [[nvim-headless-mini-operator-hang|Nvim headless mini operator hang]] — feedkeys for mini.surround/mini.ai operator+textobject keystrokes hangs in a -c luafile script; drive find_textobject (Lua API) instead of keys.
- [[nvim-float-winbar-row-trap|Nvim float winbar row trap]] — relative='win' floats render below the winbar (row=0 = first text row); headless position APIs report frame-relative and "prove" a bogus +1 offset.
- [[nvim-headless-window-height|Nvim headless window height]] — headless windows are ~43 rows, so scroll-dependent e2e specs must shrink vim.o.lines or winrestview's topline silently clamps.
- [[nvim-e2e-no-edit-lsp-filetypes|Nvim e2e: don't :edit LSP filetypes]] — :edit after the first isolated env hits a stale lsp.log path; API buffers avoid it but never attach a REAL server (use bufadd+bufload in one it); fake servers need :noautocmd filetype.
- [[claudecode-automode-no-ide-events|Claudecode auto-mode fires no IDE events]] — auto-accept edits write straight to disk, no openDiff/openFile; editor-follow needs a PostToolUse hook, not a plugin. Dropped claudecode.nvim.
- [[nvim-tree-decorator-gotchas|Nvim-tree decorator gotchas]] — custom decorators get metatable-less api-node CLONES (fields only, no node methods → is_dotfile crash); decorators-list order = overlap winner (last wins). Grey/blue/teal ignore/dotfolder/symlink trio.
- [[spec-docs-in-repo-not-scratchpad|Spec docs in repo not scratchpad]] — specs/plans go in docs/ but stay UNCOMMITTED; docs of how things currently work do get committed (rewrite spec voice first).
- [[plenary-curl-error-semantics|Plenary curl error semantics]] — plenary.curl raises inside a luv callback (pcall can't catch) unless opts.on_error is passed; timeout is sync-only, use raw --max-time async.
- [[gitsigns-base-is-blame-revision|Gitsigns base is the blame revision]] — a global review base made submodule buffers blame the latest committer; per-buffer bases via nvim_buf_call in config.gitsigns_base.
- [[nvim-ephemeral-extmark-no-line-hl|Ephemeral extmarks ignore line_hl_group]] — accepted without error, never painted; use persistent marks keyed on changedtick+filetype, and pty-probe with a control row.
- [[nvim-lsp-semantic-tokens-outrank-treesitter|LSP semantic tokens outrank treesitter]] — prio 125 vs 100, so capture-level tweaks need wiring twice; servers disagree on definition/declaration, and extmark attrs OR together.
- [[cmux-browser-from-nvim|Cmux browser from nvim]] — nvim runs inside cmux; `cmux browser open|goto` puts docs URLs in an in-app pane (store surface UUID, detect via CMUX_SURFACE_ID).
- [[nvim-pty-probe-key-timing|Nvim pty probe key timing]] — one key per os.write (~0.8s apart) or bursts fake "motion ignored" bugs; one case per process; keys-in/file-out beats --remote-expr.
- [[qwen-fim-ollama-template-blocker|Qwen FIM blocked by Ollama templates]] — no Qwen3-era tag can replace qwen2.5-coder:7b-base; missing template layer → /v1/completions 400s.
- [[multicursor-autopairs-conflict|Multicursor autopairs conflict]] — multicursor replays inserts from getreg("."); mini.pairs + <CR> inside the pair truncates it, fixed by neutralising openers in the keymap layer.
- [[nvim-virtual-lines-and-headless-lies|Virt_lines traps + two more headless lies]] — virt_lines silently do not render on closed folds or when ephemeral; headless composites relative='win' floats at the origin; state() is "oS" with no UI.
- [[nvim-hidden-buffer-edit-traps|Nvim hidden-buffer edit traps]] — no BufModifiedSet/TextChanged on hidden-buffer API edits, nvim_buf_attach refuses unloaded buffers, buffer names are realpath'd; nvim-tree FolderCreated passes the whole target path.
- [[nvim-typeahead-batching-expr-maps|Nvim typeahead batching vs expr maps]] — feedkeys bursts evaluate the NEXT insert expr map before a preceding normal char lands (insertchar peek); split flows into two insert sessions; <C-u> deletes only chars typed this session, <C-w> clears a leader to the indent.
- [[nvim-checktime-reload-traps|Nvim checktime/reload traps]] — autoread needs a check nothing runs; bare :checktime skips hidden buffers; FileChangedShell suppressed under autocmd_busy (headless lies); :checktime's Ex try context unwinds User consumers.
- [[cmux-send-targeting-hazards|Cmux send targeting hazards]] — rpc paste/send_text ignore surfaceId (hit the ACTIVE surface); address by id not ref; no backslash escape, real newline = Enter.
- [[nvim-exec-autocmds-wrong-buffer|Nvim_exec_autocmds fires on the wrong buffer]] — {buffer=b} sets <abuf> but never makes b current, so runtime ftplugins setlocal onto the buffer you're standing in; wrap in nvim_buf_call.
- [[clang-format-fallback-style|Clang-format fallback style]] — --fallback-style rejects inline YAML, so the no-config style is a gated --style; conform function-override + prepend_args mechanics.
- [[cmux-terminal-cwd|Cmux terminal cwd]] — <leader>tt/tv/th: new-split has no cwd flag but rpc surface.split takes working_directory; typed --command is eaten by a shell startup prompt; safe probing.
- [[nvim-tempname-vs-getcwd-symlink|Tempname vs getcwd symlink]] — tempname() is /tmp/... but getcwd() after chdir is /private/tmp/...; build spec paths from getcwd() or cwd-relative predicates silently fail open.
- [[nvim-zig-format-flake|Zig format-on-save flake]] — the zigfmt e2e can time out under full `make test` load; re-run the spec alone before calling it a regression.
- [[sandbox-hides-live-nvim-sockets|Sandbox hides live nvim sockets]] — inside the Bash sandbox every nvim socket says E247 connection refused and ps is blocked, so live nvims look stale; probe with the sandbox off.
- [[claude-mod-authoring-traps|Claude mod authoring traps]] — `$` only to top-level functions or the module won't load; the kit strips refusal causes; prompt.fill insert glues; read the TUI via tmux capture-pane; claude --debug times every $ call.
- [[plenary-timeout-prints-nothing|Plenary timeout prints nothing]] — plenary is silent about a spec past its 50 s timeout; the tests inits now print `Timed out after <n> ms, terminating: <spec>` and what it wrote. Stop LSP retry loops on an error reply.
- [[plenary-quit-in-spec-passes|A :quit inside a spec passes the lane]] — code under test that quits ends the plenary child with status 0 and the file counts as passing; make the quit refuse (modified hidden buffer → E37) and assert v:errmsg.
- [[nvim-tmux-probe|Nvim tmux probe]] — drive a real nvim TUI through a private tmux server (send-keys -l, capture-pane -p, scratch XDG state/cache); no reader thread, simpler than the pty recipe.
- [[nvim-tempdir-gone-before-vimleavepre|Nvim temp dir is gone before VimLeavePre on a signal exit]] — SIGTERM/SIGHUP delete the temp dir (and stdpath("run")) before the exit autocmds; keep hook state under stdpath("state") by pid; test with a signalled child, not :qa.
- [[mason-bin-not-on-path-at-startup|Mason's bin dir is not on PATH at startup]] — mason.nvim adds it on the first file, so a mason tool spawned from init.lua raises ENOENT; the slow lane hides it unless the child's PATH is stripped.
- [[process-probe-matches-itself|A process probe matches its own command line]] — `ps | grep` from an agent's `zsh -c` counts the shell when the command text holds the pattern; bracket the pattern, capture ps first; in the sandbox use `kill -0` on a recorded pid or `process_table.lua`.
