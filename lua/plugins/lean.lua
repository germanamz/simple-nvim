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
    -- inlay_hint.enabled: off. Inlay hints are opt-in in every other filetype
    --   here (`<leader>uh`, see the LspAttach block in lua/plugins/lsp.lua); the
    --   plugin's default is to switch them on for each Lean buffer.
    vim.g.lean_config = {
      mappings = true,
      infoview = { autoopen = false },
      inlay_hint = { enabled = false },
    }

    -- Shut the goal view before a session is written. :mksession records its
    -- window, but the buffer in it is the plugin's and not a file, so a restore
    -- (`<leader>ql`) brought the window back as an empty split that nothing
    -- would ever fill. persistence.nvim saves on exit and fires this first, so
    -- closing here costs nothing you would see. Guarded on the module being
    -- loaded: a session with no Lean buffer has no goal view to close, and must
    -- not pull the plugin in on the way out.
    vim.api.nvim_create_autocmd("User", {
      pattern = "PersistenceSavePre",
      group = vim.api.nvim_create_augroup("lean_session", { clear = true }),
      callback = function()
        local infoview = package.loaded["lean.infoview"]
        if infoview then
          infoview.close_all()
        end
      end,
    })
  end,
}
