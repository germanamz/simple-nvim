# AGENTS.md

This file provides guidance to coding agents when working with code in this repository.

## Overview

Personal Neovim configuration targeting Neovim 0.11+. Uses lazy.nvim for plugin
management with automatic bootstrapping.

## Architecture

- `init.lua` — Entry point: bootstraps lazy.nvim, sets leader keys
(`<Space>`/`\`), loads options, then calls `require("lazy").setup("plugins")`
- `lua/config/options.lua` — Editor options and autocommands (indentation,
search, display, markdown writing mode)
- `lua/plugins/*.lua` — Each file returns a lazy.nvim plugin spec (or table of
specs). lazy.nvim auto-discovers all files in this directory.
- `claude-mods/` — Claude Code mods, as a plugin marketplace on disk, installed
per project with `:ClaudeModInstall` (`lua/config/claude_mods.lua`). Today:
`nvim-review`, which pulls the review-comment queue into Claude's prompt (see
`docs/agent-review-comments.md`). Tests: `make test-mod`.
- `ftplugin/*.lua` — Filetype options for filetypes the runtime ships no
ftplugin for (e.g. `starlark`, sourced by `tiltfile`; see `docs/tiltfile.md`).

## Plugin conventions

- Treesitter uses the `main` branch API (Neovim 0.11+): no `configs.setup()`,
parsers installed via `require("nvim-treesitter").install()`, highlighting
started per-buffer via `vim.treesitter.start()` in a FileType autocmd.
Parsers are pinned in `parser-revisions.lua`; grammars nvim-treesitter does
not ship (e.g. `fga`) are registered out-of-tree in `lua/plugins/treesitter.lua`
with their queries vendored under `queries/<lang>/` (see `docs/openfga.md`).
- Telescope uses fzf-native extension (requires `make`). Pickers open in normal
mode (`initial_mode = "normal"`); press `i`/`a` to type. In insert mode `<esc>`
drops back to normal mode, `<C-c>` closes; in normal mode `<esc>` closes.
- LSP uses Neovim 0.11+ native API (`vim.lsp.config` / `vim.lsp.enable`) with
`mason.nvim` managing server binaries. Servers are declared as a single table in
`lua/plugins/lsp.lua`; each entry's `filetypes` gates per-buffer attach.
Buffer-local keymaps are set from a single `LspAttach` autocmd.

## Adding a plugin

Create `lua/plugins/<name>.lua` returning a lazy.nvim spec table. lazy.nvim
picks it up automatically — no imports needed.

## Running tests

- `make test-unit`, `make test-smoke`, `make test-e2e`, `make test-lsp`; `make test`
runs the first three and then `make test-containment`.
- One spec: `make test-file FILE=tests/spec/<lane>/<name>_spec.lua`. It is the only
supported way. Never type `nvim --headless -c "PlenaryBusted…"`: without a
tests init it does not start, and its nvim stays open for good.
- Inside the command sandbox only `make test-unit`, `make test-file` on a unit
spec and `make test-containment` work. Run the rest with it disabled.
- After changing `tests/helpers/containment.lua`, either tests init or the scripts
behind them, run `make test-containment` inside the sandbox and outside.
- Details: `tests/README.md`; traps: `docs/superpowers/testing.md`.

## Memory and docs (tusk)

The repo is a [tusk](https://github.com/germanamz/tusk) vault: `tusk.toml`
indexes every markdown file (except this one and agent config files) into a
searchable graph, and the plugin in `.agents/plugins/tusk/` gives each session
the `tusk_*` MCP tools, the `vault` skill, edit reminders, and the memory index
(`docs/memory/README.md`). Tusk is the only memory for this repo; keep learned
facts in `docs/memory/` rather than an agent's built-in auto memory.

- Look things up with `tusk_query` (a filter plus `semantic`) before grepping
`docs/`.
- A memory is `docs/memory/<slug>.md`, one fact per file, with frontmatter
`type: memory`, `title`, `kind` (`feedback` | `project` | `reference`) and a
one-line `description`. For feedback and project memories, follow the fact with
**Why:** and **How to apply:** lines. Link related memories with `[[slug]]`, and
add a line for each new memory to `docs/memory/README.md`. Update an existing
memory rather than adding a duplicate; delete one that turned out wrong.
- Memories and docs are public. Never name the host machine (paths outside the
repo and nvim's stdpath dirs, usernames, hardware, installed app versions) or
the projects the config is used on; describe their shape instead ("a pnpm
monorepo with TypeScript installed only in a leaf package").
- Specs and plans in `docs/` stay uncommitted; docs of how things currently work
are committed (`docs/memory/spec-docs-in-repo-not-scratchpad.md`).
- Docs name the files they describe in inline code. After you edit a file, the
plugin lists the docs that name it; fix any the change made wrong. Name a file
that no longer exists in plain text, not inline code: doctor warns about every
code-formatted path that is not on disk.
- A memory is for what no committed doc says. When a feature ships with a doc,
fold the memory's lasting facts into the doc and delete the memory.
- Run `tusk doctor` after editing docs: it exits 1 on a dangling link or a
broken rule. Semantic search needs Ollama with `nomic-embed-text`.

## Editing conventions

- 2-space indentation, spaces not tabs
- All Lua files
- Leader key: `<Space>` (global), `\` (local)
