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

    -- Shut the plugin's panels before a session is written. :mksession records
    -- their windows, but the buffers in them are the plugin's and not files, so
    -- a restore (`<leader>ql`) brought each back as an empty split that nothing
    -- would ever fill. Two panels: the goal view (`leaninfo`) and the split the
    -- server's stderr goes to (`leanstderr`). persistence.nvim saves on exit
    -- and fires this first, so closing here costs nothing you would see.
    --
    -- The windows are closed here, by filetype, and NOT through the plugin's
    -- own infoview.close_all(). That one falls back to `:quit` when the goal
    -- view is the last window — and this runs inside VimLeavePre, so Neovim
    -- quit on the spot and the session it was about to save was never written.
    -- (`\i`, `:q` on the Lean window, `:q` again is all it took.)
    -- nvim_win_close refuses the last window, and the pcall lets it.
    vim.api.nvim_create_autocmd("User", {
      pattern = "PersistenceSavePre",
      group = vim.api.nvim_create_augroup("lean_session", { clear = true }),
      callback = function()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
          if ft == "leaninfo" or ft == "leanstderr" then
            pcall(vim.api.nvim_win_close, win, true)
          end
        end
      end,
    })
  end,
}
