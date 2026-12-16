-- Containment fixture, run only by tests/containment/check.lua.
--
-- A spec that starts an nvim of its own and then hangs. jobstart() puts the
-- nested nvim in a session of its own, outside the runner's process group, it
-- loads no tests init, and `detach` keeps Neovim from stopping it on the way
-- out. Only a sweep that knows the run by something other than its process
-- group can find it.
local dir = assert(vim.env.NVIM_CONTAINMENT_CHECK, "run through tests/containment/check.lua")
vim.fn.writefile({ tostring(vim.uv.os_getpid()) }, dir .. "/pids/nested")

describe("containment fixture", function()
  it("starts a detached nvim, then waits for ever", function()
    local job = vim.fn.jobstart(
      { vim.v.progpath, "--headless", "-u", "NONE", "-i", "NONE", "-n" },
      { detach = true }
    )
    assert.is_true(job > 0, "jobstart failed to launch the nested nvim")
    vim.fn.writefile({ tostring(vim.fn.jobpid(job)) }, dir .. "/pids/nested_child")
    vim.wait(3600000, function()
      return false
    end)
  end)
end)
