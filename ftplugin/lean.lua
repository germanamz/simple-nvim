-- Lean 4. The filetype's real settings (comment string, indent, mappings,
-- unicode abbreviations) come from lean.nvim's own ftplugin; this file only
-- adds what is specific to this config.
--
-- There is deliberately NO `did_ftplugin` guard here, unlike
-- ftplugin/starlark.lua. The config dir leads the runtimepath, so this file is
-- sourced before lean.nvim's — and lean.nvim's opens with that very guard.
-- Setting the flag here would shut the plugin's ftplugin out and take every
-- setting listed above with it.

-- `'` is an identifier character in Lean (`x'`, `foldl'`), which is nearly all
-- it is ever typed for; a character literal is the rare case. mini.pairs
-- doubles it after anything that is not a letter or a backslash, so `h₁'` and
-- `f x1'` both came out with a stray quote. A buffer-local map of the key to
-- itself outranks mini.pairs' global one.
local function unpair_prime(buf)
  vim.keymap.set("i", "'", "'", { buffer = buf, desc = "Insert a prime (no auto-pair in Lean)" })
end

local buf = vim.api.nvim_get_current_buf()
unpair_prime(buf)

-- Set again on every InsertEnter, because the map does not survive a
-- multi-cursor edit: multicursor.nvim's keymap layer (lua/plugins/multicursor.lua)
-- puts its own buffer-local `'` in place while extra cursors are alive and
-- DELETES it when they collapse, rather than restoring what was there. One such
-- edit and the prime was being auto-paired again for the rest of the session.
local group = vim.api.nvim_create_augroup("lean_prime", { clear = false })
vim.api.nvim_clear_autocmds({ group = group, buffer = buf })
vim.api.nvim_create_autocmd("InsertEnter", {
  group = group,
  buffer = buf,
  callback = function(args)
    unpair_prime(args.buf)
  end,
})
