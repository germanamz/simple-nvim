-- Containment for test runs: nothing a run starts may outlive it.
--
-- A headless nvim does not exit when its parent does. A spec that never reaches
-- plenary's :cquit (an error outside describe(), a wait that never returns, a
-- loop) leaves its child nvim running, and once the runner stops waiting and
-- quits, or is killed, that child has no parent left to end it.
--
-- Both tests inits load this module, so it is in every nvim of a run however
-- the run was started: `make`, scripts/run-plenary.sh, or :PlenaryBusted...
-- typed by hand. tests/containment/check.lua is the regression check, and
-- docs/leak-diagnostics.md has the history.

local M = {}

local uv = vim.uv

local repo = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h")

--- Exit once the process that started this nvim is gone.
---
--- The watch runs on a thread of its own, because the nvim worth ending is
--- often one whose main thread is stuck in Lua and services neither a timer
--- nor SIGTERM. SIGTERM comes first all the same: an nvim that can still act on
--- it runs its exit hooks (lua/config/tool_daemons.lua stops prettierd there).
local function die_with_parent()
  local parent = uv.os_getppid()
  if parent <= 1 then
    return -- started detached: there is nobody to outlive
  end
  -- The thread has a Lua state of its own: no upvalues cross into it.
  M._watchdog = uv.new_thread(function(parent_pid)
    local loop = vim.uv
    while loop.os_getppid() == parent_pid do
      loop.sleep(250)
    end
    local pid = loop.os_getpid()
    loop.kill(pid, "sigterm")
    loop.sleep(2000)
    loop.kill(pid, "sigkill")
  end, parent)
end

--- Leave scripts/reap-test-run.sh standing guard over this run, unless an
--- ancestor already has.
---
--- The watchdog above covers each nvim that loads a tests init. The guard is
--- for what it cannot reach once the runner is gone: an nvim a spec started
--- with another init, a language server, a formatter daemon. They are known by
--- NVIM_TEST_RUN, which every process of the run inherits; run-plenary.sh sets
--- it, and a run started without the script gets one here.
local function leave_a_guard()
  local run = vim.env.NVIM_TEST_RUN
  if run and vim.env.NVIM_TEST_GUARDED == run then
    return
  end
  local pid = uv.os_getpid()
  run = run or ("%d-%d"):format(pid, os.time())
  -- run-plenary.sh starts the runner as the leader of a process group, which
  -- the guard can then signal as one.
  local group = vim.env.NVIM_TEST_OWN_GROUP == "1" and pid or 0

  -- The guard must not carry the mark it sweeps by.
  local env = {}
  for name, value in pairs(uv.os_environ()) do
    if not name:match("^NVIM_TEST_") then
      env[#env + 1] = name .. "=" .. value
    end
  end
  env[#env + 1] = "REAP_NVIM=" .. vim.v.progpath
  -- Detached: a session of its own, out of reach of whatever is aimed at the
  -- run's process group or terminal.
  local guard, err = uv.spawn("/bin/bash", {
    args = { repo .. "/scripts/reap-test-run.sh", "watch", run, tostring(group), tostring(pid) },
    env = env,
    detached = true,
  }, function() end)
  if not guard then
    io.stderr:write(
      ("tests: could not start scripts/reap-test-run.sh (%s); a killed run may leave processes\n"):format(
        tostring(err)
      )
    )
  end
  M._guard = guard

  vim.env.NVIM_TEST_RUN = run
  vim.env.NVIM_TEST_GUARDED = run
  vim.env.NVIM_TEST_OWN_GROUP = nil
end

--- Call first thing in a tests init, before anything that can hang.
function M.guard()
  if M._guarded then
    return
  end
  M._guarded = true
  die_with_parent()
  leave_a_guard()
end

--- Wrap plenary's harness for the nvim that runs it. Call once plenary is on
--- the runtimepath; `init` is the tests init this nvim was started with.
---
--- * Children start with `init` unless the caller names another. Plenary gives
---   :PlenaryBustedFile children no init at all, so they booted the real config
---   with the user's ShaDa and swap directory, and without tests/ on
---   package.path: a spec's first `require("helpers...")` failed outside
---   describe() and the child idled for good.
--- * NVIM_TEST_TIMEOUT_MS overrides how long the harness waits for the specs
---   (plenary's 50 s).
--- * When that wait runs out, plenary quits and leaves the unfinished children
---   running. Here each one is named and sent SIGTERM, and the run fails.
function M.adopt_harness(init)
  local harness = require("plenary.test_harness")
  local Job = require("plenary.job")
  local headless = require("plenary.nvim_meta").is_headless
  local test_directory, join = harness.test_directory, Job.join

  local function join_and_stop(...)
    local done = join(...)
    local args = { ... }
    local timeout = type(args[#args]) == "number" and args[#args] or 0
    local unfinished = {}
    for _, job in ipairs(args) do
      -- An active handle is a child that has not exited: its pid is still its own.
      if type(job) == "table" and not job.is_shutdown and job.handle and job.handle:is_active() then
        unfinished[#unfinished + 1] = job
        io.stdout:write(
          ("Timed out after %d ms, terminating: %s\n"):format(
            timeout,
            tostring(job.nvim_busted_path)
          )
        )
        pcall(job.handle.kill, job.handle, "sigterm")
      end
    end
    if #unfinished > 0 then
      -- Let the ones that can exit do so, so what they printed before they
      -- hung reaches the output; it usually says why.
      vim.wait(1000, function()
        for _, job in ipairs(unfinished) do
          if not job.is_shutdown then
            return false
          end
        end
        return true
      end, 10)
      -- Plenary fails a run on exit codes alone, and a child ended by a signal
      -- reports code 0.
      for _, job in ipairs(unfinished) do
        job.code = 124
      end
    end
    return done
  end

  harness.test_directory = function(target, opts)
    opts = opts or {}
    if not opts.init and not opts.minimal_init then
      opts.minimal_init = init
    end
    opts.timeout = opts.timeout or tonumber(vim.env.NVIM_TEST_TIMEOUT_MS)
    Job.join = join_and_stop
    return test_directory(target, opts)
  end

  -- Plenary's own test_file cannot be given an init; a directory run of the
  -- one file can. It only picks up *_spec.lua, so say so rather than pass
  -- having run nothing.
  harness.test_file = function(path)
    path = vim.fn.expand(path)
    if vim.fn.filereadable(path) == 0 or not path:match("_spec%.lua$") then
      local message = "PlenaryBustedFile: not a readable *_spec.lua file: " .. path
      if not headless then
        error(message, 0)
      end
      io.stderr:write(message .. "\n")
      return vim.cmd("2cq")
    end
    return harness.test_directory(path, {})
  end
end

return M
