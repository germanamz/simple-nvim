-- Containment fixture, run only by tests/containment/check.lua.
--
-- A hung spec that SIGTERM kills outright. Neovim catches the signal and exits
-- 1, which fails the run by itself; this child dies of it instead, and then
-- plenary sees exit code 0 and would count the file as passed.
local dir = assert(vim.env.NVIM_CONTAINMENT_CHECK, "run through tests/containment/check.lua")

local ffi = require("ffi")
ffi.cdef("void (*signal(int sig, void (*handler)(int)))(int);")
ffi.C.signal(15, nil) -- SIG_DFL

vim.fn.writefile({ tostring(vim.uv.os_getpid()) }, dir .. "/pids/signalled")

error("containment fixture: this child never exits by itself")
