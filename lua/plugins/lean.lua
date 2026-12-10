-- Lean 4 (https://lean-lang.org). Everything a `.lean` buffer needs comes from
-- this one plugin, because nothing else carries it: mason has no Lean 4 server,
-- nvim-lspconfig ships only the Lean 3 config, conform has no Lean formatter,
-- and Neovim itself only detects the filetype. lean.nvim brings the language
-- server's config (`lsp/leanls.lua`, on the runtimepath), the syntax file, the
-- indent expression, the ftplugin and unicode input. See docs/lean.md.
return {
  "Julian/lean.nvim",
  -- Loaded by the file pattern, not by `ft`: its ftplugin, syntax and indent
  -- files have to be on the runtimepath before FileType fires for the buffer,
  -- and BufReadPre is the last event that is true of.
  event = { "BufReadPre *.lean", "BufNewFile *.lean" },
  -- lean.nvim has no setup(); it reads this global when it loads, so it has to
  -- be in place first. `init` runs at startup, before any event can load it.
  --
  -- mappings: the plugin's suggested set, all under <LocalLeader> (`\`), which
  --   nothing else in this config uses — `\i` toggles the goal view, `\r`
  --   restarts the file's server state. It also takes `K` for its own hover.
  -- infoview.autoopen: off. The goal view is where a proof's state is read, and
  --   by default it takes a third of the screen beside every Lean buffer. The
  --   Lean written here is programs, built and run from a terminal, so it stays
  --   shut until `\i` asks for it.
  init = function()
    vim.g.lean_config = {
      mappings = true,
      infoview = { autoopen = false },
    }
  end,
}
