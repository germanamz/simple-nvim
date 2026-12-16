-- Containment fixture, run only by tests/containment/check.lua.
--
-- The shape of every orphan found so far: an error outside describe() escapes
-- plenary's runner, nothing calls :cquit, and the child sits idle for good.
local dir = assert(vim.env.NVIM_CONTAINMENT_CHECK, "run through tests/containment/check.lua")
vim.fn.writefile({ tostring(vim.uv.os_getpid()) }, dir .. "/pids/idle")

error("containment fixture: this child never exits by itself")
