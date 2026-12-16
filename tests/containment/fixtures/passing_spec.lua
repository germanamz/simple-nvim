-- Containment fixture, run only by tests/containment/check.lua.
--
-- A healthy spec that takes a few seconds, so that it is still running while
-- the scenarios around it end their runs and sweep them. Containment has to
-- leave it alone: a sweep that reached past its own run would end this one,
-- and its scenario expects exit 0.
local dir = assert(vim.env.NVIM_CONTAINMENT_CHECK, "run through tests/containment/check.lua")
vim.fn.writefile({ tostring(vim.uv.os_getpid()) }, dir .. "/pids/passing")

describe("containment fixture", function()
  it("passes after the runs around it were swept", function()
    vim.wait(4000, function()
      return false
    end)
    assert.is_true(true)
  end)
end)
