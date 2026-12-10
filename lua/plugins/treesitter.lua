-- nvim-treesitter `main` branch — new API for Neovim 0.11+
-- Differences vs master:
--   • no `configs.setup({...})` — you call `vim.treesitter.start()` per buffer
--   • parsers installed via `require("nvim-treesitter").install({...})`
--   • no `highlight`/`indent` modules; indent handled by nvim core
return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      -- parser-revisions.lua (repo root, beside its sibling pin files
      -- lazy-lock.json and mason-tool-versions.lock) is the single source of
      -- truth for WHICH parsers we install and at WHAT revision: we install
      -- exactly the pinned set, so a parser can never be downloaded without a
      -- pin (the drift that once left `latex` installed, unpinned, and wired
      -- to nothing). See lua/config/ts_pinned.lua for why pinning can't be a
      -- per-call arg. The config root isn't on package.path, so load by
      -- absolute path.
      --
      -- The pins are applied from a `User TSUpdate` autocmd rather than
      -- inline: install() reloads the parser table as its first statement and
      -- would discard an inline apply()'s writes before reading them.
      local revisions = dofile(vim.fn.stdpath("config") .. "/parser-revisions.lua")
      -- Grammars nvim-treesitter's registry does not carry, registered on the
      -- same TSUpdate seam before the pins are applied (revision comes from the
      -- pin file like everyone else's; see config.ts_pinned). Their queries
      -- come one of two ways. Vendored in queries/<lang>/ (fga): the config dir
      -- is first on the runtimepath, so those are the base queries and the
      -- installer has nothing to copy. Or copied by the installer out of the
      -- pinned tarball, when the entry names the grammar's own `queries`
      -- directory (lean).
      local out_of_tree = {
        -- OpenFGA authorization models (.fga, fga.mod). Upstream's own
        -- highlights use a `#is-not? local` predicate core Neovim lacks, which
        -- is why queries/fga/highlights.scm is a vendored, adapted copy.
        fga = { url = "https://github.com/matoous/tree-sitter-fga" },
        -- Lean 4, on trial (docs/lean.md). `queries` has the installer copy
        -- the grammar's own highlights/folds/locals/injections out of the
        -- pinned tarball into the data dir, so nothing but context.scm is
        -- vendored in queries/lean/ and the two always match one revision.
        lean = { url = "https://github.com/Julian/tree-sitter-lean", queries = "queries" },
      }
      require("config.ts_pinned").setup(revisions, out_of_tree)
      require("nvim-treesitter").install(vim.tbl_keys(revisions))

      -- Global filetype → parser registration: the single source of truth for
      -- which parser a filetype resolves to. The FileType handler below starts
      -- TS with NO explicit lang and lets core resolve through this registry, so
      -- there is no second ad-hoc mapping table to drift out of sync. Core
      -- already self-resolves an unregistered ft to a same-named parser and
      -- knows help→vimdoc, so we only register the fts whose parser differs AND
      -- that core doesn't already know.
      -- mdx has no dedicated parser, so reuse markdown.
      vim.treesitter.language.register("markdown", "mdx")
      -- jsonc has no dedicated parser; the json parser handles it.
      vim.treesitter.language.register("json", "jsonc")
      -- Go html templates (.tmpl, ft=gohtmltmpl from init.lua) parse with the
      -- gotmpl parser so the `{{ ... }}` actions highlight; the literal markup
      -- around them is injected back as one combined html tree (see
      -- after/queries/gotmpl/injections.scm) so tags/attributes still highlight
      -- and nvim-ts-autotag — which descends into injected trees — keeps working.
      vim.treesitter.language.register("gotmpl", "gohtmltmpl")
      -- terraform-vars (.tfvars) is terraform syntax with no parser of its own;
      -- the terraform parser handles it. .tf → ft terraform, .hcl → ft hcl and
      -- .graphql → ft graphql each self-resolve to a same-named parser, so only
      -- terraform-vars needs an explicit alias.
      vim.treesitter.language.register("terraform", "terraform-vars")
      -- React fts and `sh` aren't core-registered (their parsers are tsx /
      -- javascript / bash); without these, start() would resolve a nonexistent
      -- same-named parser and the fold/indent wiring would be silently skipped.
      vim.treesitter.language.register("tsx", "typescriptreact")
      vim.treesitter.language.register("javascript", "javascriptreact")
      vim.treesitter.language.register("bash", "sh")
      -- The parser is named git_config; the filetype Neovim sets is gitconfig.
      vim.treesitter.language.register("git_config", "gitconfig")
      -- Tiltfiles (Tiltfile, Tiltfile.local, *.tiltfile → ft tiltfile, detected
      -- by core) are Starlark. There is no `tiltfile` grammar, so point the ft
      -- at the starlark parser; `.star` files self-resolve to it. The parser
      -- comes with nvim-treesitter's own queries, unlike fga above.
      vim.treesitter.language.register("starlark", "tiltfile")

      local ft_pattern = {
        "markdown",
        "mdx",
        "typescript",
        "typescriptreact",
        "javascript",
        "javascriptreact",
        "python",
        "go",
        "gomod",
        "gosum",
        "gowork",
        "rust",
        "c",
        "cpp",
        "zig",
        "lean",
        "lua",
        "vim",
        "help",
        "sh",
        "bash",
        "json",
        "jsonc",
        "yaml",
        "toml",
        "sql",
        "html",
        "gohtmltmpl",
        "css",
        "gitconfig",
        "terraform",
        "terraform-vars",
        "hcl",
        "graphql",
        "fga",
        "tiltfile",
        "starlark",
      }

      -- Per-filetype 'indentexpr' overrides, for filetypes that should not
      -- get nvim-treesitter's own. fga wraps it, handing comment lines back to
      -- autoindent (see config.fga_indent). `false` means "set nothing": Lean
      -- keeps the expression lean.nvim's indent plugin already put on the
      -- buffer, which is written for the language, where the grammar's indent
      -- query is a short list that stops answering inside any region it failed
      -- to parse. Every other filetype uses nvim-treesitter's directly.
      local indentexpr_override = {
        fga = "v:lua.require'config.fga_indent'.indentexpr()",
        lean = false,
      }

      -- Filetypes whose regex syntax stays loaded UNDER the treesitter
      -- highlighter. Starting the highlighter switches regex syntax off, which
      -- is normally the point — but lean.nvim's indent expression (kept above)
      -- decides by reading the regex syntax groups at the cursor: inside a
      -- bracket, a comment, a declaration's arguments. With them gone it still
      -- ran, and answered every one of those "no": the line after an opening
      -- `[` came back at column 0. Treesitter captures outrank syntax groups,
      -- so the colours are still the parser's wherever it has an opinion.
      local keep_regex_syntax = { lean = true }

      vim.api.nvim_create_autocmd("FileType", {
        pattern = ft_pattern,
        callback = function(args)
          -- Large-file guard. treesitter highlight + the foldexpr's first
          -- whole-buffer parse can stall for seconds on the giant generated /
          -- vendored files a polyglot superproject is full of (bundled JS,
          -- *.pb.go, minified assets, sqlite3.c) — exactly the files you land in
          -- by accident via a grep hit or definition jump. Past the shared
          -- threshold (util.largefile), skip TS entirely (start + fold/indent
          -- wiring together, no half-wired state) and fall back to regex syntax
          -- + core indent.
          if require("util.largefile").is_large(args.buf) then
            return
          end
          -- start() with no explicit lang lets core resolve the parser through
          -- the registry above. Skip the redundant start for fts $VIMRUNTIME
          -- ftplugins already highlight (lua/markdown/help): if a highlighter is
          -- already active, treat TS as started and just layer our fold/indent
          -- wiring on top instead of re-doing core's bookkeeping. Relies on the
          -- semi-internal highlighter.active field and on this autocmd running
          -- after core's filetypeplugin autocmd — true under default startup
          -- ordering. Folds still get wired everywhere.
          local ok = vim.treesitter.highlighter.active[args.buf] ~= nil
            or pcall(vim.treesitter.start, args.buf)
          if ok then
            if keep_regex_syntax[args.match] then
              vim.bo[args.buf].syntax = args.match
            end
            vim.wo.foldmethod = "expr"
            vim.wo.foldexpr = "v:lua.vim.treesitter.foldexpr()"
            local indentexpr = indentexpr_override[args.match]
            if indentexpr ~= false then
              vim.bo[args.buf].indentexpr = indentexpr
                or "v:lua.require'nvim-treesitter'.indentexpr()"
            end
            -- `]]` / `[[` as a syntax-tree section motion. Wired here rather
            -- than per-ftplugin so it inherits the large-file guard above and
            -- only ever runs on a buffer whose parser actually started; running
            -- after core's filetypeplugin autocmd is what lets these buffer-local
            -- maps replace the runtime's own `]]`. See config.ts_sections.
            require("config.ts_sections").attach(args.buf)
          end
        end,
      })

      -- fold defaults — start fully unfolded
      vim.opt.foldenable = true
      vim.opt.foldlevel = 99
      vim.opt.foldlevelstart = 99
      -- auto:1 instead of a fixed "1" so fold-less buffers (non-TS, large-file
      -- skipped, plain text) don't reserve a permanent blank gutter; TS buffers
      -- still get a 1-col gutter showing fold structure.
      vim.opt.foldcolumn = "auto:1"
    end,
  },
}
