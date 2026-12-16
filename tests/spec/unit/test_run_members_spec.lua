local process_table = require("helpers.process_table")
local wait = require("helpers.wait")

local here = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local script = vim.fs.normalize(here .. "/../../../scripts/test-run-members.lua")

local it_reads = process_table.each(function() end) and it
  or function(desc)
    pending(desc .. " (no way to read the process table here)")
  end

-- What scripts/reap-test-run.sh ends a run by: which processes are its, and
-- that nothing else is signalled.
describe("scripts/test-run-members.lua", function()
  local started, run

  --- Start `argv` in a session of its own, with `value` as its NVIM_TEST_RUN.
  local function spawn(value, argv)
    local process = {}
    local handle = vim.system(argv, { detach = true, env = { NVIM_TEST_RUN = value } }, function()
      process.gone = true
    end)
    process.pid, process.handle = handle.pid, handle
    started[#started + 1] = process
    return process
  end

  --- The same for an nvim that does nothing; `extra` goes on its command line.
  local function start(value, extra)
    local argv = { vim.v.progpath, "--headless", "-u", "NONE", "-i", "NONE", "-n" }
    return spawn(value, vim.list_extend(argv, extra or {}))
  end

  local function members(...)
    local argv = { vim.v.progpath, "-u", "NONE", "-i", "NONE", "-n", "-l", script, ... }
    local out = vim.system(argv, { text = true }):wait()
    assert.are.equal(0, out.code, out.stderr)
    local pids = {}
    for pid in out.stdout:gmatch("(%d+) [^\n]*\n") do
      pids[#pids + 1] = tonumber(pid)
    end
    table.sort(pids)
    return pids
  end

  local function sorted(...)
    local pids = { ... }
    table.sort(pids)
    return pids
  end

  before_each(function()
    started = {}
    -- Nested in the value of the run this spec is part of, so that run's own
    -- sweep takes what a failure here leaves.
    run = ("%s.members-%d"):format(vim.env.NVIM_TEST_RUN or "spec", vim.uv.hrtime())
  end)

  after_each(function()
    for _, process in ipairs(started) do
      if not process.gone then
        process.handle:kill("sigkill")
      end
    end
  end)

  it_reads("finds the run and the runs inside it, by the environment alone", function()
    local member, nested = start(run), start(run .. ".1-2")
    start(run .. "2") -- another run, whose value begins the same
    start("other", { "-c", "let g:said = ' NVIM_TEST_RUN=" .. run .. " '" })

    assert.are.same(sorted(member.pid, nested.pid), members(run, "0"))
  end)

  -- prettierd and eslint_d overwrite their own arguments with a shorter title.
  it_reads("finds a process that has retitled itself", function()
    if vim.fn.executable("node") == 0 then
      pending("node not on PATH")
      return
    end
    local ready = vim.fn.tempname()
    local title = "process.title = 'd'; require('fs').writeFileSync(process.argv[1], '');"
    local daemon = spawn(run, { "node", "-e", title .. "setInterval(() => {}, 1000)", ready })
    wait.wait_for(function()
      return vim.uv.fs_stat(ready) ~= nil
    end, 10000, "node did not start")
    assert.are.same({ daemon.pid }, members(run, "0"))
  end)

  it_reads("finds the members of the process group", function()
    local leader = start("other")
    start("other")
    assert.are.same({ leader.pid }, members(run, tostring(leader.pid)))
  end)

  it_reads("signals the run and leaves everything else running", function()
    local member = start(run)
    local bystander = start("other", { "-c", "let g:said = ' NVIM_TEST_RUN=" .. run .. " '" })

    assert.are.same({ member.pid }, members(run, "0", "TERM"))
    wait.wait_for(function()
      return member.gone
    end, 5000, "the member was not ended")
    assert.are.same({}, members(run, "0"))
    assert.is_nil(bystander.gone)
    assert.are.equal(0, vim.uv.kill(bystander.pid, 0))
  end)
end)
