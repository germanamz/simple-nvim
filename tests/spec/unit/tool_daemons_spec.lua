-- Pins config.tool_daemons: the Node daemons that format and lint on save must
-- not outlive the session that started them.
--
-- Both tools fork a detached daemon on first use and neither is told when the
-- editor goes away. Measured after a clean `:qa`: prettierd (no idle timeout, no
-- parent watch) stays until reboot, one ~70 MB node process per project
-- directory it formatted in; eslint_d stays for its 15 idle minutes. Every
-- language server, by contrast, was gone within two seconds on every way of
-- closing nvim, because they hang off stdio pipes that close with it.
local daemons = require("config.tool_daemons")

-- The module keeps its files under stdpath("state"), which this harness leaves
-- pointing at the real one. Redirected before the first call, because the
-- module resolves its directory once. Beside Neovim's temp dir rather than in
-- it (vim.fn.tempname): one case below is about the directory NOT being there.
local state_home = ("%s/tool-daemons-spec-%d"):format(vim.uv.os_tmpdir(), vim.uv.os_getpid())
vim.env.XDG_STATE_HOME = state_home

--- Replace vim.system for one call to `fn`, recording every spawn.
---@param fn fun()
---@param behave? fun(cmd: string[], opts: table): table? raise from here to
---  fail the spawn itself; return a table to be the result `wait` hands back
---@return { cmd: string[], opts: table, waited: boolean, async: boolean }[]
local function with_system_stub(fn, behave)
  local calls = {}
  local real = vim.system
  vim.system = function(cmd, opts, on_exit)
    local call = { cmd = cmd, opts = opts or {}, waited = false, async = on_exit ~= nil }
    calls[#calls + 1] = call
    local result = behave and behave(cmd, opts) or { code = 0, signal = 0 }
    if on_exit then
      on_exit(result)
    end
    return {
      wait = function()
        call.waited = true
        return result
      end,
    }
  end
  local ok, err = pcall(fn)
  vim.system = real
  assert(ok, err)
  return calls
end

--- `call` ran `prettierd stop`, whichever copy of the binary it resolved.
local function assert_is_stop(call)
  assert.are.equal(2, #call.cmd)
  assert.are.equal("prettierd", vim.fs.basename(call.cmd[1]))
  assert.are.equal("stop", call.cmd[2])
end

describe("config.tool_daemons prettierd runtime dir", function()
  it("is this process's own, keyed by its pid under the state dir", function()
    assert.are.equal(
      ("%s/nvim/tool_daemons/%d/prettierd"):format(state_home, vim.uv.os_getpid()),
      daemons.prettierd_runtime_dir()
    )
  end)

  -- The temp dir is per-instance and cleans itself up, so it is where this
  -- directory was first put. Neovim deletes it BEFORE VimLeavePre when it is
  -- ended by a signal — closing the terminal is that path — so the portfiles
  -- were gone by the time the exit hook looked, and the daemons were left
  -- running with nothing on disk to find them by.
  it("is not inside Neovim's temp dir", function()
    local own_tmp = vim.fs.dirname(vim.fn.tempname())
    assert.is_false(vim.startswith(daemons.prettierd_runtime_dir(), own_tmp .. "/"))
  end)

  -- prettierd uses XDG_RUNTIME_DIR verbatim only when its basename is
  -- "prettierd" (or ".prettierd"); any other name gets "/.prettierd" appended,
  -- and the directory we later hand to `prettierd stop` would then resolve to
  -- the same place only by repeating that rule.
  it("is named prettierd, the form the tool uses as-is", function()
    assert.are.equal("prettierd", vim.fs.basename(daemons.prettierd_runtime_dir()))
  end)

  it("is the same directory on every call", function()
    assert.are.equal(daemons.prettierd_runtime_dir(), daemons.prettierd_runtime_dir())
  end)

  it("reaches the formatter as XDG_RUNTIME_DIR and nothing else", function()
    assert.are.same({ XDG_RUNTIME_DIR = daemons.prettierd_runtime_dir() }, daemons.prettierd_env())
  end)
end)

describe("config.tool_daemons.stop_prettierd", function()
  local dir, session_dir

  before_each(function()
    dir = daemons.prettierd_runtime_dir()
    session_dir = vim.fs.dirname(dir)
    vim.fn.delete(session_dir, "rf")
  end)

  after_each(function()
    vim.fn.delete(state_home, "rf")
  end)

  -- prettierd creates the directory itself the first time it runs, so its
  -- absence means no daemon of ours exists and quitting must cost nothing.
  it("spawns nothing in a session that never ran prettierd", function()
    local calls = with_system_stub(daemons.stop_prettierd)
    assert.are.same({}, calls)
  end)

  it("stops the daemons recorded in this session's runtime dir", function()
    vim.fn.mkdir(dir, "p")
    local calls = with_system_stub(daemons.stop_prettierd)
    assert.are.equal(1, #calls)
    assert_is_stop(calls[1])
    assert.are.equal(dir, calls[1].opts.env.XDG_RUNTIME_DIR)
  end)

  -- The process is on its way out: a stop nvim does not wait for is a stop
  -- that may never have been sent.
  it("waits for the stop to finish, within a bound", function()
    vim.fn.mkdir(dir, "p")
    local calls = with_system_stub(daemons.stop_prettierd)
    assert.is_true(calls[1].waited)
    assert.is_number(calls[1].opts.timeout)
  end)

  -- vim.system raises ENOENT synchronously for a binary that is not on PATH,
  -- and this runs inside VimLeavePre: an error there prints over the exit.
  it("survives prettierd being gone from PATH", function()
    vim.fn.mkdir(dir, "p")
    with_system_stub(daemons.stop_prettierd, function()
      error("ENOENT: no such file or directory")
    end)
  end)

  it("removes the session's directory once its daemons are stopped", function()
    vim.fn.mkdir(dir, "p")
    with_system_stub(daemons.stop_prettierd)
    assert.is_nil(vim.uv.fs_stat(session_dir))
  end)

  -- The portfiles are the only record of which daemons this session started.
  -- Deleting them after a stop that did not happen turns a daemon that could
  -- still be stopped into one that has to be found by pid.
  it("keeps the directory when the stop could not be run", function()
    vim.fn.mkdir(dir, "p")
    with_system_stub(daemons.stop_prettierd, function()
      error("ENOENT: no such file or directory")
    end)
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)

  it("keeps the directory when the stop failed or timed out", function()
    vim.fn.mkdir(dir, "p")
    with_system_stub(daemons.stop_prettierd, function()
      return { code = 124, signal = 15 }
    end)
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)
end)

-- Which prettierd runs the stop. mason.nvim is what puts its bin dir on PATH,
-- and it loads lazily, on the first file: at startup — when the sweep for dead
-- sessions runs — `prettierd` resolved to nothing, the spawn raised ENOENT, and
-- the orphan stayed, start after start.
describe("config.tool_daemons prettierd binary", function()
  local saved_path, bindir, dir

  before_each(function()
    saved_path = vim.env.PATH
    bindir = vim.fn.tempname()
    vim.fn.mkdir(bindir, "p")
    dir = daemons.prettierd_runtime_dir()
    vim.fn.mkdir(dir, "p")
  end)

  after_each(function()
    vim.env.PATH = saved_path
    vim.fn.delete(bindir, "rf")
    vim.fn.delete(state_home, "rf")
  end)

  it("is mason's own copy, by path, when PATH has none", function()
    vim.env.PATH = bindir
    local calls = with_system_stub(daemons.stop_prettierd)
    assert.are.equal(vim.fn.stdpath("data") .. "/mason/bin/prettierd", calls[1].cmd[1])
  end)

  -- Once PATH resolves it, that is the copy conform formatted with.
  it("is the one on PATH when there is one", function()
    local fake = bindir .. "/prettierd"
    vim.fn.writefile({ "#!/bin/sh", "exit 0" }, fake)
    vim.fn.setfperm(fake, "rwxr-xr-x")
    vim.env.PATH = bindir
    local calls = with_system_stub(daemons.stop_prettierd)
    assert.are.equal("prettierd", calls[1].cmd[1])
  end)
end)

describe("config.tool_daemons.setup", function()
  local saved

  before_each(function()
    saved = { ppid = vim.env.ESLINT_D_PPID, idle = vim.env.ESLINT_D_IDLE }
    vim.env.ESLINT_D_PPID = nil
    vim.env.ESLINT_D_IDLE = nil
  end)

  after_each(function()
    vim.env.ESLINT_D_PPID = saved.ppid
    vim.env.ESLINT_D_IDLE = saved.idle
    pcall(vim.api.nvim_del_augroup_by_name, "tool_daemons")
    vim.fn.delete(state_home, "rf")
  end)

  it("tells eslint_d to exit when this nvim does", function()
    daemons.setup()
    assert.are.equal(tostring(vim.uv.os_getpid()), vim.env.ESLINT_D_PPID)
  end)

  -- eslint_d turns its idle exit OFF once it is given a parent pid, so without
  -- this a session left open for days would hold the daemon the whole time.
  it("keeps eslint_d's 15 minute idle exit alongside the parent watch", function()
    daemons.setup()
    assert.are.equal("15", vim.env.ESLINT_D_IDLE)
  end)

  it("leaves an idle time the environment already chose", function()
    vim.env.ESLINT_D_IDLE = "5"
    daemons.setup()
    assert.are.equal("5", vim.env.ESLINT_D_IDLE)
  end)

  it("stops prettierd when nvim leaves", function()
    daemons.setup()
    vim.fn.mkdir(daemons.prettierd_runtime_dir(), "p")
    local calls = with_system_stub(function()
      vim.api.nvim_exec_autocmds("VimLeavePre", { group = "tool_daemons" })
    end)
    assert.are.equal(1, #calls)
    assert_is_stop(calls[1])
  end)

  -- The specs' own harness is what found this. Each isolated spec points
  -- XDG_STATE_HOME at a temp tree and deletes it afterwards, so a directory
  -- first resolved mid-session sat inside one of those trees, went with it, and
  -- the exit hook had nothing to stop: every run of the format-on-save specs
  -- left a prettierd behind. Resolved at startup, it is where nvim began.
  it("fixes the runtime dir at startup, before the environment can move", function()
    local loaded = package.loaded["config.tool_daemons"]
    package.loaded["config.tool_daemons"] = nil
    local fresh = require("config.tool_daemons")
    package.loaded["config.tool_daemons"] = loaded

    local ok, err = pcall(function()
      with_system_stub(fresh.setup)
      vim.env.XDG_STATE_HOME = state_home .. "-moved"
      assert.is_true(vim.startswith(fresh.prettierd_runtime_dir(), state_home .. "/"))
    end)
    vim.env.XDG_STATE_HOME = state_home
    assert(ok, err)
  end)

  it("does not stack a second exit handler when set up twice", function()
    daemons.setup()
    daemons.setup()
    assert.are.equal(
      1,
      #vim.api.nvim_get_autocmds({ group = "tool_daemons", event = "VimLeavePre" })
    )
  end)
end)

-- The exit hook cannot run for a session that was SIGKILLed or crashed, and its
-- daemons sit behind a directory no plain `prettierd stop` looks in. So every
-- startup stops the daemons of sessions whose process is gone.
describe("config.tool_daemons.reap_orphans", function()
  local root = state_home .. "/nvim/tool_daemons"

  --- A pid that is certainly not running: one that just exited.
  local function dead_pid()
    local proc = vim.system({ "true" })
    proc:wait()
    return proc.pid
  end

  local function session(pid)
    local dir = ("%s/%s/prettierd"):format(root, pid)
    vim.fn.mkdir(dir, "p")
    return dir
  end

  --- Run the sweep and let its scheduled cleanup land.
  local function reap(behave)
    local calls = with_system_stub(daemons.reap_orphans, behave)
    vim.wait(200, function()
      return false
    end)
    return calls
  end

  after_each(function()
    vim.fn.delete(state_home, "rf")
  end)

  it("does nothing when no session ever left a directory", function()
    assert.are.same({}, reap())
  end)

  it("stops the daemons of a session whose process is gone", function()
    local dir = session(dead_pid())
    local calls = reap()
    assert.are.equal(1, #calls)
    assert_is_stop(calls[1])
    assert.are.equal(dir, calls[1].opts.env.XDG_RUNTIME_DIR)
    assert.is_nil(vim.uv.fs_stat(vim.fs.dirname(dir)))
  end)

  -- Startup must not wait on a node process for someone else's leftovers.
  it("does not block startup on the stop", function()
    session(dead_pid())
    local calls = reap()
    assert.is_true(calls[1].async)
    assert.is_false(calls[1].waited)
  end)

  -- The parent of this test process stands in for another open nvim: alive,
  -- and not us.
  it("leaves a session that is still running alone", function()
    local dir = session(vim.uv.os_getppid())
    assert.are.same({}, reap())
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)

  -- A pid we may not signal (EPERM) exists. Reading that as "gone" would stop
  -- the daemons of a live session that merely belongs to another user or sits
  -- behind a sandbox.
  it("treats a process it may not signal as running", function()
    local dir = session(1)
    assert.are.same({}, reap())
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)

  it("leaves its own directory to the exit hook", function()
    local dir = session(vim.uv.os_getpid())
    assert.are.same({}, reap())
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)

  it("ignores entries that are not a session", function()
    vim.fn.mkdir(root .. "/notes", "p")
    vim.fn.writefile({ "x" }, root .. "/12345")
    assert.are.same({}, reap())
    assert.is_not_nil(vim.uv.fs_stat(root .. "/notes"))
    assert.is_not_nil(vim.uv.fs_stat(root .. "/12345"))
  end)

  it("keeps the directory when the stop failed, for the next start to retry", function()
    local dir = session(dead_pid())
    reap(function()
      return { code = 1, signal = 0 }
    end)
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)

  it("survives prettierd being gone from PATH", function()
    local dir = session(dead_pid())
    reap(function()
      error("ENOENT: no such file or directory")
    end)
    assert.is_not_nil(vim.uv.fs_stat(dir))
  end)

  it("runs when the module is set up", function()
    local saved = { ppid = vim.env.ESLINT_D_PPID, idle = vim.env.ESLINT_D_IDLE }
    session(dead_pid())
    local calls = with_system_stub(daemons.setup)
    vim.env.ESLINT_D_PPID = saved.ppid
    vim.env.ESLINT_D_IDLE = saved.idle
    pcall(vim.api.nvim_del_augroup_by_name, "tool_daemons")
    assert.are.equal(1, #calls)
  end)
end)
