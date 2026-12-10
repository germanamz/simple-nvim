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
-- `f x'` both came out with a stray quote. A buffer-local map of the key to
-- itself outranks mini.pairs' global one.
vim.keymap.set("i", "'", "'", { buffer = true, desc = "Insert a prime (no auto-pair in Lean)" })
