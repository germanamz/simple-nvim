# Neovim Config

Personal Neovim configuration for Neovim **0.11+**. Uses `lazy.nvim` for plugin management with automatic bootstrapping, and Neovim's native LSP API (`vim.lsp.config` / `vim.lsp.enable`) backed by `mason.nvim` for server binaries.

## Prerequisites

### Required

| Tool | Why |
| --- | --- |
| **Neovim ≥ 0.11** | Native `vim.lsp.config` API and the `main` branch of `nvim-treesitter` both require it. |
| **git** | Used by `lazy.nvim` to clone plugins and by `gitsigns`. |
| **A C compiler** (`cc` / `clang` / `gcc`) | Treesitter parsers compile to native shared objects on install. |
| **make** | Builds the `telescope-fzf-native` extension. Without it, Telescope still works but falls back to the slower Lua sorter. |
| **ripgrep** (`rg`) | Required by Telescope's `live_grep` and `grep_string`. |
| **Node.js + npm** | Backs the JS-based LSP servers Mason installs (`ts_ls`, `bashls`, `jsonls`, `yamlls`, `html`, `cssls`, `marksman`, `mdx_analyzer`). |

### Optional but recommended

| Tool | Why |
| --- | --- |
| **fd** | Faster file discovery for Telescope. |
| **stylua** | Lua formatter used by conform (format-on-save for this config itself) and the `make lint` / `make fmt` targets. Shell-PATH-managed (Homebrew/cargo), not mason-pinned. |
| **Go toolchain** | Needed at runtime by `gopls` if you edit Go files. |
| **Rust toolchain** (`rustup` / `cargo`) | Needed at runtime by `rust_analyzer` if you edit Rust files. |
| **Lean toolchain** (`elan`) | Needed at runtime by `leanls` if you edit Lean 4 files: the server is the `lake` / `lean` on `PATH`, not a mason install. See [docs/lean.md](docs/lean.md). |
| **Python ≥ 3.8** | Mason installs `basedpyright` (the Python type server, which bundles its own Node) into a Python venv. |

### Install on macOS (Homebrew)

```sh
brew install neovim git make ripgrep fd node go rustup-init stylua
brew install --cask font-jetbrains-mono-nerd-font
```

### Install on Debian / Ubuntu

```sh
sudo apt update
sudo apt install -y neovim git build-essential ripgrep fd-find nodejs npm golang
# rustup: see https://rustup.rs
# stylua (not in apt): cargo install stylua, or grab a release binary
```

> Confirm `nvim --version` reports `≥ 0.11`. Distro packages are often older — install from [the official release](https://github.com/neovim/neovim/releases) or via a version manager if needed.

## Setup

1. Back up any existing config:

   ```sh
   mv ~/.config/nvim ~/.config/nvim.bak 2>/dev/null
   mv ~/.local/share/nvim ~/.local/share/nvim.bak 2>/dev/null
   mv ~/.local/state/nvim ~/.local/state/nvim.bak 2>/dev/null
   mv ~/.cache/nvim ~/.cache/nvim.bak 2>/dev/null
   ```

2. Clone this repo into `~/.config/nvim`:

   ```sh
   git clone <this-repo-url> ~/.config/nvim
   ```

3. Launch Neovim:

   ```sh
   nvim
   ```

   On first launch:
   - `init.lua` clones `lazy.nvim` into `~/.local/share/nvim/lazy/lazy.nvim`.
   - `lazy.nvim` installs every plugin under `lua/plugins/`.
   - `nvim-treesitter` compiles parsers (`:TSUpdate` runs automatically — wait for it to finish).
   - `mason-lspconfig` installs the LSP servers listed in `lua/plugins/lsp.lua`.

   Expect the first launch to take a few minutes. You may see transient errors while parsers and servers are still downloading; restart `nvim` once everything finishes.

4. Verify the install:

   ```vim
   :checkhealth
   :Lazy
   :Mason
   ```

   `:checkhealth` should report no errors for `nvim-treesitter`, `telescope`, and `lsp`.

## What's included

- **Plugin manager:** `lazy.nvim` (auto-bootstrapped from `init.lua`)
- **Treesitter:** `nvim-treesitter` (main branch) + `nvim-treesitter-context` for sticky scope headers
- **Fuzzy finder:** `telescope.nvim` + `telescope-fzf-native`
- **LSP:** native `vim.lsp` + `mason.nvim` + `mason-lspconfig.nvim` + `nvim-lspconfig` (defaults only)
- **Git:** `gitsigns.nvim` (signs, blame, hunk navigation, review-base diffing)
- **Markdown:** `<leader>mp` previews the file in a **cmux markdown panel** — a pane of the surrounding terminal that renders the file properly and re-renders it on every save, rather than anything Neovim draws. Works from the buffer and from the file tree, and every preview tabs into one pane instead of stacking splits. Needs cmux (the terminal this config is used in); anywhere else the keymap says so and no-ops. Editing stays in raw markdown.
- **Terminal:** `<leader>tt` / `<leader>tv` / `<leader>th` open a **cmux** terminal (a tab in Neovim's pane, a split to the right, a split below) already in the current buffer's folder, or in nvim-tree the folder under the cursor. Needs cmux; anywhere else the keys say so and no-op.
- **Images:** opening a png, jpg, gif, webp (or another raster image) from nvim-tree shows it in a **cmux** pane beside the editor rather than as bytes in a buffer, and the tree stays open. It opens as a tab in a pane that is already open, and splits a new one only when Neovim is alone. Outside cmux it opens in the system viewer.
- **Long lines:** soft-wrap is off, so wide lines are cut at the right edge. Rest the cursor on one for a couple of seconds and it **unfolds in place** — wrapped across the rows below, which are pushed down rather than covered — then folds back the moment you move. Automatic; there is no key for it and nothing to dismiss.
- **Comments:** Enter inside a comment continues it with the same leader (`// `, `-- `, `# `) in every code filetype, Go included (its bundled ftplugin never enabled that). Enter again on the empty leader ends the comment and leaves a code line at the same indent; `o`/`O` never add a leader. `gqc` reflows the comment block under the cursor to the project's editorconfig `max_line_length` (79 columns without one), and `gq` over comment lines does the same instead of silently running the code formatter. See [docs/comments.md](docs/comments.md).
- **Discoverability:** `which-key.nvim` (`<leader>K` shows every mapping)

## Key bindings

Leader is `<Space>`; local leader is `\`. Press `<Space>?` (Telescope keymaps) or `<Space>K` (which-key) at any time to browse every mapping. A few highlights:

| Keys | Action |
| --- | --- |
| `<Space><Space>` | Files (changed first) |
| `<Space>ff` / `<Space>fg` | Find files / live grep |
| `<Space>gB` | Pick a review base branch (drives gitsigns + Telescope sort) |
| `]c` / `[c` | Next / previous git hunk |
| `gd` | LSP go-to-definition (or `_typescript.goToSourceDefinition` in TS buffers) |

## Layout

```
init.lua                 # bootstraps lazy.nvim, sets leaders, loads modules
lua/
  config/
    options.lua          # editor options + autocommands
    lsp_refs.lua         # in-file LSP reference highlighting + statusline count
    review_base.lua      # per-repo "review base" ref used by gitsigns / telescope
    telescope_smart.lua  # files picker that surfaces changed files first
  plugins/
    *.lua                # one file per plugin spec; lazy.nvim auto-discovers
```

## Adding a plugin

Drop a new file in `lua/plugins/` returning a `lazy.nvim` spec. No imports or registration needed — `require("lazy").setup("plugins")` picks it up on next launch.

```lua
-- lua/plugins/example.lua
return {
  "author/plugin",
  event = "VeryLazy",
  opts = {},
}
```
