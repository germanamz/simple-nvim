-- Full harness for smoke + e2e tests: loads the real init.lua against a
-- pre-warmed cache. Plugin install skipped via NVIM_BOOTSTRAP=0; lazy still
-- resolves plugin specs from the cache for `:Lazy` introspection.
vim.env.NVIM_BOOTSTRAP = "0"

-- Keep tests hermetic: never read or write the user's ShaDa (see minimal_init).
vim.o.shadafile = "NONE"

-- Keep tests hermetic: never open a swapfile. An unnamed buffer's swap name is
-- derived from the cwd alone (`%Users%...%nvim.sw?`), so every spec that creates
-- one competes for a single finite name family in the user's shared swap dir --
-- and a run reaped by run-plenary.sh's SIGKILL leaves its file behind forever.
-- Enough leftovers and Neovim runs out of alternatives: E303, mid-`before_each`.
vim.o.swapfile = false

-- Plenary's PlenaryBustedDirectory always passes `--noplugin` to child nvim
-- when `minimal_init` is set. That flips `loadplugins` off, which makes
-- `lazy.setup` short-circuit before registering any specs. Re-enable here
-- so the harness actually mirrors a real boot.
vim.go.loadplugins = true

local config_dir = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":h:h")
vim.opt.runtimepath:prepend(config_dir)
package.path = config_dir .. "/tests/?.lua;" .. config_dir .. "/tests/?/init.lua;" .. package.path

-- lazy.setup resets the runtimepath to the standard paths plus plugins. In a
-- real boot the repo *is* stdpath("config") and survives the reset; under the
-- harness's redirected XDG dirs it does not, so repo modules first required
-- mid-setup or later (plugin config functions, statusline's deferred
-- requires) would fail. package.path is immune to the reset, so route module
-- resolution through it as well.
package.path = config_dir .. "/lua/?.lua;" .. config_dir .. "/lua/?/init.lua;" .. package.path

-- Nothing this nvim starts may outlive the run, and it must not outlive the
-- process that started it. Before the real init, which is the first thing here
-- that could hang.
local containment = require("helpers.containment")
containment.guard()

dofile(config_dir .. "/init.lua")

require("lazy").setup("plugins", {
  install = { missing = false },
  change_detection = { enabled = false },
})
vim.opt.rtp:prepend(vim.fn.stdpath("data") .. "/lazy/plenary.nvim")
vim.cmd("runtime plugin/plenary.vim")

-- When this nvim is the one running the harness: start the children with this
-- init whichever :PlenaryBusted... command was used, and stop the ones the
-- harness gives up on.
containment.adopt_harness(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p"))
