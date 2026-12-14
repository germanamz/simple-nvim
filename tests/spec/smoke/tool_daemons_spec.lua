-- Pins the wiring of config.tool_daemons into the real config: the module only
-- helps if init.lua sets it up and conform actually hands prettierd the
-- session's runtime dir. The unit spec covers what the module does; whether the
-- daemons really die with nvim is the slow lane's question
-- (tests/spec/e2e-lsp/tool_daemons_spec.lua).
describe("smoke: tool daemons wiring", function()
  local daemons = require("config.tool_daemons")

  it("binds eslint_d to this nvim from startup", function()
    assert.are.equal(tostring(vim.uv.os_getpid()), vim.env.ESLINT_D_PPID)
  end)

  it("registers the exit handler that stops prettierd", function()
    assert.are.equal(
      1,
      #vim.api.nvim_get_autocmds({ group = "tool_daemons", event = "VimLeavePre" })
    )
  end)

  -- Resolved through conform rather than read off our own table: conform merges
  -- an override into its builtin, and a key it does not carry across would leave
  -- the formatter on the shared default directory with every assertion about our
  -- table still passing.
  it("gives conform's prettierd the session's runtime dir", function()
    require("lazy").load({ plugins = { "conform.nvim" } })
    local config = assert(require("conform").get_formatter_config("prettierd", 0))
    local env = config.env
    if type(env) == "function" then
      env = env(config, { buf = 0, filename = "x.json", dirname = vim.fn.getcwd() })
    end
    assert.are.same({ XDG_RUNTIME_DIR = daemons.prettierd_runtime_dir() }, env)
  end)

  -- The override must not cost the builtin its command or cwd resolution.
  it("keeps conform's own prettierd command and cwd", function()
    require("lazy").load({ plugins = { "conform.nvim" } })
    local config = assert(require("conform").get_formatter_config("prettierd", 0))
    assert.is_not_nil(config.command)
    assert.is_function(config.cwd)
    assert.are.same({ "$FILENAME" }, config.args)
  end)
end)
