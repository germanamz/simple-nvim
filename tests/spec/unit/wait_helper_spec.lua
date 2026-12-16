local wait = require("helpers.wait")

describe("helpers.wait", function()
  -- vim.wait checks its deadline before it looks at the predicate again. One
  -- event that takes longer than the whole limit (a stall on a busy machine)
  -- makes it report a timeout although the condition holds by then.
  it("sees a condition that came true during a stall longer than the limit", function()
    local landed = false
    vim.schedule(function()
      vim.uv.sleep(150)
    end)
    vim.schedule(function()
      landed = true
    end)
    wait.wait_for(function()
      return landed
    end, 50, "the condition already holds")
  end)

  it("still fails when the condition never holds", function()
    local ok, err = pcall(wait.wait_for, function()
      return false
    end, 50, "never true")
    assert.is_false(ok)
    assert.is_truthy(err:find("wait_for timed out after 50ms: never true", 1, true))
  end)
end)
