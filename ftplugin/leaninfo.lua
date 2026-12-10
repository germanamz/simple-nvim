-- lean.nvim's goal view (`\i` in a Lean buffer). Its own ftplugin sets the
-- window up as a read-only panel — no numbers, no cursorline, soft wrap — but
-- leaves 'list' alone, and this config turns 'list' on globally with a dot for
-- every space. That is right for code and wrong for rendered output: a goal
-- read as `⊢·double·n·=·2·*·n`.
--
-- No `did_ftplugin` guard, for the reason ftplugin/lean.lua gives: this file is
-- sourced before the plugin's.
vim.opt_local.list = false
