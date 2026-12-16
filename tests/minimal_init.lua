-- Minimal harness for unit tests: plenary only, plus the project's lua/ on rtp.
-- Runs against a pre-warmed cache (`make warm` first).
vim.env.NVIM_BOOTSTRAP = "0"

-- Keep tests hermetic: never read or write the user's ShaDa. Specs that load or
-- wipe real file buffers (the git_head lifecycle / statusline scoping tests)
-- otherwise touch the shared state path, which fails on a corrupt or contended
-- shada file and could clobber the user's marks/history.
vim.o.shadafile = "NONE"

-- Keep tests hermetic: never open a swapfile. An unnamed buffer's swap name is
-- derived from the cwd alone (`%Users%...%nvim.sw?`), so every spec that creates
-- one competes for a single finite name family in the user's shared swap dir --
-- and a run reaped by run-plenary.sh's SIGKILL leaves its file behind forever.
-- Enough leftovers and Neovim runs out of alternatives: E303, mid-`before_each`.
vim.o.swapfile = false

local data = vim.fn.stdpath("data")
vim.opt.rtp:prepend(data .. "/lazy/plenary.nvim")

local config_dir = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":h:h")
vim.opt.rtp:prepend(config_dir)

package.path = config_dir .. "/tests/?.lua;" .. config_dir .. "/tests/?/init.lua;" .. package.path

-- Nothing this nvim starts may outlive the run, and it must not outlive the
-- process that started it. When it is the one running the harness: start the
-- children with this init whichever :PlenaryBusted... command was used, and
-- stop the ones the harness gives up on.
local containment = require("helpers.containment")
containment.guard()
containment.adopt_harness(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p"))
