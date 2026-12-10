# Lean 4 (`.lean`)

Editor support for [Lean 4](https://lean-lang.org/): the language server,
unicode input, and the filetype's own settings. The Lean written with this
config is programs, built and run from a terminal with `lake`, so the editor's
job is editing. The proof-assistant side is there and stays out of the way.

## What you get

| Feature | How |
| --- | --- |
| Filetype | Neovim detects `.lean` as `filetype=lean` on its own, and ships nothing else for it: no ftplugin, no syntax file, no indent. `lakefile.toml` is `toml` and gets `taplo`; `lean-toolchain` has no filetype. |
| Everything else | [lean.nvim](https://github.com/Julian/lean.nvim), in `lua/plugins/lean.lua`, pinned in `lazy-lock.json` and loaded when a `*.lean` file is opened. See [below](#why-one-plugin-and-not-three-table-rows). |
| Comments, shiftwidth, indent | The plugin's ftplugin and indent files: `commentstring=-- %s` (so `gcc` works), 2-space indent, and an indent expression written for Lean. |
| Highlighting | The plugin's syntax file, with the server's semantic tokens over it once it attaches. |
| Language server | `leanls`: `lake serve` inside a Lake project, `lean --server` for a file outside one. Completion, hover, `gd`, references, inlay hints (`<leader>uh`) and diagnostics. See [below](#the-server-row). |
| Unicode input | Type `\to` in insert mode and the next non-abbreviation character turns it into `→`. `\\` in normal mode shows how to type the character under the cursor. |
| Goal view | Closed until asked for. `\i` opens the plugin's side window with the goal or expected type at the cursor; `\i` again closes it. |
| Formatting | Nothing. No Lean 4 formatter exists for conform to run and the server offers none, so a save leaves the buffer alone. |
| Linting | Nothing separate. The server is the linter. |

## Keys

The plugin's suggested mappings are on. They live under `<LocalLeader>` (`\`),
which nothing else in this config uses, and they are buffer-local to Lean
buffers. Press `\` and wait for which-key to list them under `+lean`.

| Key | Does |
| --- | --- |
| `\i` | toggle the goal view |
| `\r` | restart the server's state for this file (this is what rebuilds stale imports) |
| `\<Tab>` | jump into the goal view |
| `\\` | show how to type the unicode character under the cursor |
| `\s` | accept the first suggestion shown in the goal view |
| `\p`, `\x`, `\c` | pause, add and clear goal-view pins |
| `\dx`, `\dc`, `\dd`, `\dt` | diff pins |
| `\w`, `\W`, `\v` | widgets on, widgets off, view options |
| `K` | the plugin's interactive hover, in place of the plain one |

`gd`, `grr`, `<leader>lr` and the rest of the LSP keys work as they do
everywhere else.

## Why one plugin and not three table rows

Zig and Tiltfiles arrived as a row in the `servers` table, a pin in
`parser-revisions.lua` and an entry in `lua/config/formatters.lua`. Lean cannot:

- mason has no Lean 4 language server.
- nvim-lspconfig carries only the Lean 3 config. The Lean 4 one is
  lean.nvim's own.
- conform has no Lean formatter, because there is no Lean 4 formatter.

So lean.nvim supplies the lot, including the server's config, which it ships as
an `lsp/leanls.lua` file on its own runtimepath entry. The server binaries are
not the plugin's and not mason's: they come off `PATH`, from the toolchain
[elan](https://github.com/leanprover/elan) installs, and elan picks the version
each project names in its `lean-toolchain` file. The server therefore always
matches the compiler that builds the project.

### What was rejected

- **A hand-written server row with this config's own ftplugin and syntax
  file.** Nothing external to track, but no unicode input, and this config
  would own the Lean-specific server handling: root detection for packages and
  the standard library, the file-progress and diagnostics handlers, and the
  `on_init` described below. That is a second copy of code that already has a
  maintainer.
- **Opening the goal view automatically**, the plugin's default. It takes a
  third of the screen beside every Lean buffer to show a proof state, and a
  program has none.
- **Inlay hints on by default**, also the plugin's default. They are opt-in in
  every other filetype here, so `lua/plugins/lean.lua` turns the plugin's
  switch off and `<leader>uh` toggles them as usual.

## The server row

The `leanls` row in `lua/plugins/lsp.lua` is half a config. Neovim merges it
over the plugin's half, and what the row adds is what the loop there gives
every server: blink's completion capabilities and the file-operation ones. The
shared `LspAttach` keymaps are global and would reach the client with or
without a row. It differs from the other rows in two ways.

### File watching is on

Every other server has `workspace/didChangeWatchedFiles` turned off, for the
reason the loop gives: Neovim services it with a recursive watch per workspace
root, which in a superproject is one walk per submodule.

Lean keeps it, because watched-file events are the only way the server learns
two things:

- A changed `.lean` file marks every file importing it as out of date.
- A changed `.ilean` file, which is what `lake build` writes, refreshes the
  cross-file reference data behind `grr`.

Without them you edit a module, switch to a file that imports it, and read
errors against the old version with nothing to say why; and a build in the
terminal never reaches the editor. A Lake project is also a single root, so the
cost the opt-out exists to avoid does not arise there. A Lean file outside any
Lake project is rooted at its git repository, and gets one watch over that.

### The plugin's `on_init` is left alone

The loop wraps `on_init` on every row, to run `config.lsp_fs_sync`'s hook.
Neovim's merge replaces functions; it does not chain them. So a wrapped
`on_init` on this row silently removed the plugin's, which the row cannot reach
to call.

That hook matters. It marks every `textDocument/didOpen` with
`dependencyBuildMode = "never"`, and with the field absent the server's own
default is to build the file's imports on the spot. On a project that depends
on a large library that is an unrequested compile for every file opened.

The row carries `inherit_on_init = true`, a flag of this config's own that the
loop reads and honours by not touching `on_init`. The flag stays on the row
and off the copy handed to `vim.lsp.config`, because the loop runs again on a
`:Lazy reload`; clearing it in place got the row wrapped on the second pass. What the row gives
up is the file-sync hook, which only serves servers that stub newly created
files; Lean's does not.

### Resolution order

Neovim resolves every enabled server config on each `FileType` event and caches
the result. Open a Lua file first and `leanls` is resolved while lean.nvim is
still off the runtimepath: filetypes and capabilities, no command. The Lean file
opened next still gets a server because the plugin calls `vim.lsp.enable` as it
loads, and enabling discards the cached resolution. Nothing in this config does
that. If the plugin is ever told not to enable its own server (its
`lsp.enable = false` setting), the row has to.

## When an import is out of date

Open a file whose import has not been built, or save a module that an open file
imports, and the server reports the importing file as out of date. The plugin
turns that into a prompt, "Imports are out of date and must be rebuilt for this
file", with *restart* and *not now*.

*Restart* (or `\r` later) rebuilds the imports and rechecks the file. *Not now*
leaves the diagnostic on the import line. Running `lake build` in a terminal
and then `\r` gets to the same place.

## The goal view

Two things here are this config's, not the plugin's.

- **No whitespace markers.** `ftplugin/leaninfo.lua` turns `list` off in that
  window. The global setting draws every space as a dot, which is right for
  code and made a goal read `⊢·double·n·=·2·*·n`.
- **Closed before a session is saved.** `:mksession` records the goal view's
  window, but the buffer in it is the plugin's and not a file, so `<leader>ql`
  brought it back as an empty split. `lua/plugins/lean.lua` closes it on
  persistence.nvim's pre-save event, which fires on exit, along with the split
  the plugin shows the server's stderr in.

  The hook closes those windows itself, by filetype, and does not call the
  plugin's own close. The plugin's falls back to `:quit` when the goal view is
  the last window, and the event fires from inside `VimLeavePre`: Neovim quit
  there and then, and the session it was about to save was never written.
  `\i`, then `:q` on the Lean window, then `:q` again was enough to get there.
  Closing by window refuses the last one and leaves it alone.

## The prime is not auto-paired

`'` is an identifier character in Lean (`x'`, `foldl'`), and that is nearly all
it is typed for. mini.pairs doubles a quote after anything that is not a letter
or a backslash, so `h₁'` and `f x1'` each came out with a stray quote.
`ftplugin/lean.lua` maps the key to itself for the buffer, which outranks the
global pairing map.

The map is set again on every `InsertEnter`. multicursor.nvim's keymap layer
puts its own buffer-local `'` in place while extra cursors are alive, and
deletes it when they collapse instead of restoring what was there, so one
multi-cursor edit brought the pairing back for the rest of the session.

That file and `ftplugin/leaninfo.lua` have no `did_ftplugin` guard, unlike
`ftplugin/starlark.lua`. The config dir leads the runtimepath, so they are
sourced before the plugin's own ftplugins, and the plugin's Lean ftplugin
opens with exactly that guard: setting the flag here would shut it out and
take the comment string, the indent, the mappings and the abbreviations with
it.

## Without the toolchain

Neovim has to be started from a shell that has `lake` and `lean` on `PATH`.
Without them a Lean buffer still gets its filetype settings, mappings,
highlighting and unicode input, and Neovim reports that the server could not
be spawned. Other servers here are skipped silently in the
same situation; this one cannot be, because its command is a function the
plugin runs rather than a binary name Neovim can check first.

## Tests

- `tests/spec/e2e/lean_spec.lua` (`make test-e2e`): the plugin loads on a Lean
  buffer and its ftplugin was not shut out; the goal view stays closed, has no
  whitespace markers and is closed before a session save, as is the stderr
  split, without a quit being attempted when the goal view is the last window;
  inlay hints start off; the `<LocalLeader>` mappings exist; `'` resolves to
  the buffer-local map and comes back after another plugin deletes it; abbreviations are
  armed; a package file under `.lake/packages` opens read-only. The whole file
  runs with the elan bin dir stripped from `PATH`, so "no toolchain" is the
  default condition rather than a special case.
- `tests/spec/smoke/lsp_filetypes_spec.lua` (`make test-smoke`): `leanls` is
  enabled and is the only server claiming `lean`; file watching is on for it
  and off for `zls`; the plugin's half survives being resolved before the
  plugin loaded; `on_init` is the plugin's, and still is after the servers are
  registered a second time.
- `tests/spec/e2e-lsp/leanls_spec.lua` (`make test-lsp`): a real server
  attaches in a Lake project and reports a type error; opening a file does not
  compile its import (this one fails if `inherit_on_init` is dropped); a file
  outside any project is served too. Self-skips without `lake` and `elan` on
  `PATH`, and pins the toolchain to one already installed so nothing is
  downloaded.

Typing itself cannot be tested headless. `\to` becoming `→`, `x1'` staying one
quote, the `\i` toggle, the diagnostic float and a session round trip were
checked by driving a real terminal.
