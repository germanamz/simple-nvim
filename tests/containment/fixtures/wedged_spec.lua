-- Containment fixture, run only by tests/containment/check.lua.
--
-- A main thread that never returns to the event loop: no timer fires and no
-- SIGTERM is serviced, so only SIGKILL ends this child.
local dir = assert(vim.env.NVIM_CONTAINMENT_CHECK, "run through tests/containment/check.lua")
vim.fn.writefile({ tostring(vim.uv.os_getpid()) }, dir .. "/pids/wedged")

while true do
end
