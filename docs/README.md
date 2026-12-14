# Documentation

Reference notes for this Neovim config. The config itself is described in the
top-level `CLAUDE.md`; these documents cover the parts that are worth explaining
beyond the code.

## Contents

- **[keybindings.md](keybindings.md).** A searchable cheatsheet of this config's
  keymaps plus the built-in motions that are easy to forget.
- **[smart-files.md](smart-files.md).** The `<leader><leader>` file picker: what
  it shows, and how it opens fast on superprojects with hundreds of submodules.
- **[nvim-tree-git.md](nvim-tree-git.md).** Git integration in the file tree:
  branch and status for the superproject and each submodule, plus the tiered
  scanning model that keeps it fast.
- **[dotted-chain-textobject.md](dotted-chain-textobject.md).** The `ao` / `io`
  mini.ai textobject that selects a whole dotted identifier chain.
- **[section-motion.md](section-motion.md).** Why `]]` skipped every function in
  C and C++ (it searches for a brace in column 1, a style the language moved on
  from), and the treesitter motion that replaces it in every parser-backed
  buffer — including how it finds inline C++ methods the `locals` query misses.
- **[leak-diagnostics.md](leak-diagnostics.md).** The capture playbook for the
  2026-07 CPU and memory runaway, the defects it turned up, and how the
  prettierd and eslint_d daemons are made to end with the session.
- **[lsp-typescript-version.md](lsp-typescript-version.md).** Why ts_ls ran
  mason's bundled TypeScript instead of the project's in pnpm monorepos, and the
  buffer-relative resolution that fixes it.
- **[python-navigation.md](python-navigation.md).** Reading a Python project
  split across files and classes: why `gd` on a call through a base class stops
  at the abstract method and what `gri` / `grc` do about it, why the type server
  is basedpyright rather than pyright, how it is handed the project's
  interpreter and rooted at the workspace, and what to check when a jump still
  lands somewhere odd.
- **[python-diagnostics.md](python-diagnostics.md).** The `<leader>ld` picker for
  per-project pyright rule severities: why `typeCheckingMode = "basic"` does
  nothing for annotated-but-sloppy codebases, which five rules Pydantic actually
  trips, the silent aliasing trap in delivering per-root LSP settings, and
  `:PythonQuiet` for a project whose own config makes basedpyright far louder.
- **[research/python-navigation](research/python-navigation/README.md).** The
  research behind the Python navigation design: how VS Code with Pylance,
  PyCharm, Zed, Helix, Sublime Text and the Neovim distributions handle large
  Python projects, which language servers exist, and an audit of the config
  before the change. A record of October 2026, not a description of the config
  now.
- **[navigation-stack.md](navigation-stack.md).** Why `<C-o>` walks you back
  through everything you read after a `gd`, why the fix is `<C-t>` rather than a
  smarter `<C-o>` (every other editor reached the same conclusion), and the
  `<leader>j` picker over the whole hop chain.
- **[lsp-fs-sync.md](lsp-fs-sync.md).** Why deleting or renaming files from the
  file tree sent gopls and ts_ls into error storms with watchers off, and the
  in-editor notification path that replaces them.
- **[external-changes.md](external-changes.md).** What happens when something
  outside nvim rewrites a file you have open: why `'autoread'` on its own never
  fired, why a bare `:checktime` misses exactly the buffers that go stale, why
  `<leader>lr` could not clear a diagnostic no matter how often you pressed it,
  and the git caches a working-tree write cannot move.
- **[minuet-stale-guard.md](minuet-stale-guard.md).** Why AI ghost text was
  painted against a buffer it no longer fit and then never corrected, why a
  *faster* local model makes that worse rather than better, and the two-part fix
  (trailing-edge pacing plus a buffer-freshness guard) that neither half achieves
  alone.
- **[ai-accept-multicursor.md](ai-accept-multicursor.md).** Why accepting an AI
  suggestion with several cursors alive put the text at one cursor only, why
  `<Esc>` never caught the others up (multicursor replays the *redo record*, and
  an API buffer edit never enters it), and the one-primitive swap that fixes it.
- **[js-toolchain.md](js-toolchain.md).** How a JavaScript/TypeScript project's
  formatter and linter are detected, why prettier no longer runs in projects that
  never configured it, and how to diagnose which tool owns a buffer. Also the
  full decision record: what was rejected and why, and what ships imperfect.
- **[openfga.md](openfga.md).** OpenFGA `.fga` models: the out-of-tree
  treesitter parser, the vendored queries, and the model-aware completion
  source that stands in for a language server.
- **[tiltfile.md](tiltfile.md).** Tiltfiles: the starlark parser registered for
  the `tiltfile` filetype, the ftplugin the runtime lacks, and why the language
  server is the `tilt` on `PATH` rather than a mason install.
- **[zig.md](zig.md).** Zig: why `.zon` inherits the whole Zig toolchain from one
  core filetype mapping, what each half of that toolchain then does with a
  `build.zig.zon` (they disagree), why there is no lint pass, and the version
  coupling between a mason-pinned `zls` and the `zig` on `PATH`.
- **[lean.md](lean.md).** Lean 4: why it arrives as one plugin instead of rows
  in three tables, the two ways its server row differs from the others (file
  watching on, the plugin's `on_init` left alone), the goal view kept closed,
  and what this config adds around the plugin. Also the tree-sitter grammar on
  trial: what was measured, what breaks after a construct it cannot parse, and
  how to remove it.
- **[comments.md](comments.md).** Enter continues a comment in every code
  filetype (Go's bundled ftplugin never did), Enter on the empty leader ends
  it, and `gqc` reflows a comment block: the one thing `gq` could not do while
  conform owned `formatexpr`, and why `gqip` must not be used for it.
- **[agent-review-comments.md](agent-review-comments.md).** Annotate lines while
  reading a change and hand the batch to a coding agent in one paste, each
  comment carrying the `@path#L39-41` it names. Why the ranges follow your edits,
  why the destination is the clipboard rather than the agent's terminal, the
  Claude Code mod that pulls the batch over nvim's RPC socket instead, and the
  five transports that were investigated and rejected.
- **[hover-docs.md](hover-docs.md).** Why `K` on `realloc`, `std::vector::push_back`
  or `len` showed a signature and nothing else (the headers and stubs carry no
  docs), and how `K` now appends an excerpt from offline DevDocs bundles
  (`:DocsInstall`): how clangd and the Python type server name the symbol, how
  each page family is cut down to a hover, and the alternatives that were
  rejected.
- **[memory/](memory/README.md).** Short notes a coding agent keeps between
  sessions: Neovim and plugin traps, approaches that were tried and refuted, and
  how to work in this repo. One fact per file, indexed by
  [tusk](https://github.com/germanamz/tusk) with the rest of these docs.
- **[superpowers/](superpowers/README.md).** The engineering record: how the
  larger pieces were designed and what actually shipped. Start with
  [testing.md](superpowers/testing.md) before changing anything — it covers the
  determinism pins, the four-tier suite, and the harness constraints.

## The git-at-scale throughline

Several of these documents share one concern: this config is used on large
superprojects, monorepos with hundreds of git submodules over tens of thousands
of files, and naive git integration is far too slow there. The file picker and the
file tree both grew out of the same work and share machinery:

- **Cheap submodule discovery.** Both enumerate submodules by reading `.gitmodules`
  directly rather than running `git submodule status --recursive`, which spawns a
  subprocess per submodule. `telescope_smart._submodule_paths_async` is the shared
  enumerator. See [smart-files.md](smart-files.md).
- **A shared status cache, scanned incrementally.** Per-submodule status is
  computed once and cached, keyed by each submodule's index mtime so an unchanged
  submodule is never re-scanned. `config.submodule_status` owns the cache and both
  the picker and the tree read from it. See [nvim-tree-git.md](nvim-tree-git.md).
- **Leak-safe timers and spawns.** The [leak audit](leak-diagnostics.md) set the
  discipline the rest of the config follows: bounded concurrency on git fan-outs,
  timeouts on every spawn, and one reused timer rather than one per event.
