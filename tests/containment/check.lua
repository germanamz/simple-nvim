-- Regression check for test-run containment: no way of running the specs may
-- leave a process behind.
--
--   make test-containment
--   nvim -l tests/containment/check.lua [name-pattern]
--
-- Each scenario starts a run whose specs never finish (fixtures/), through one
-- of the ways a run gets started, ends it one of the ways a run ends, and fails
-- if anything the run started is still alive afterwards.
--
-- A process is the run's when it recorded its pid on the way up, or when it
-- carries the scenario's directory in its environment or command line: every
-- descendant inherits NVIM_CONTAINMENT_CHECK, whatever session or process group
-- it ends up in. The second test uses `ps`, which is not what the sweep under
-- test uses, so a mistake in one does not hide in the other. An agent's command
-- sandbox denies `ps`; the check then reads the process table the way the sweep
-- does and the recorded pids are the independent witness. The scenarios on the
-- full init are skipped where that cannot write its cache, as in a sandbox.

local uv = vim.uv

local here = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local repo = vim.fn.fnamemodify(here, ":h:h")
local process_table = dofile(repo .. "/tests/helpers/process_table.lua")
local nvim = vim.v.progpath

local MINIMAL = "tests/minimal_init.lua"
local FULL = "tests/full_init.lua"

-- The harness stops waiting for a hung spec after this long (plenary's default
-- is 50 s, which the fixtures would otherwise sit out in full).
local SPEC_TIMEOUT_MS = 6000
-- How long the fixtures get to come up, and a run to end by itself.
local START_LIMIT_MS = 30000
local EXIT_LIMIT_MS = 90000
-- How long after the run has ended its processes may take to be gone. The slow
-- case is a child stuck in Lua: it is given 2 s to act on SIGTERM first.
local CLEAN_LIMIT_MS = 15000
-- The same for a run whose script swept before it returned: only long enough
-- for the dead to be collected, and well short of those 2 s.
local RETURN_LIMIT_MS = 1000
local JOBS = 6

-- The pid files each fixture writes.
local LABELS = {
  idle = { "idle" },
  wedged = { "wedged" },
  nested = { "nested", "nested_child" },
  passing = { "passing" },
  signalled = { "signalled" },
}
-- Fixtures whose leftovers can only be found by reading process environments.
local NEEDS_ENVIRONMENTS = { nested = true }

local HANGS = { "idle", "wedged", "nested" }

local function wrapper(init)
  return function(t)
    return { "scripts/run-plenary.sh", init, t.dir }
  end
end

local function make_file(t)
  return { "make", "--no-print-directory", "test-file", "FILE=" .. t.file }
end

local function direct(init, command)
  return function(t)
    return { nvim, "--headless", "-u", init, "-c", command(t) }
  end
end

local function busted_file(t)
  return "PlenaryBustedFile " .. t.file
end

local function busted_directory(init)
  return function(t)
    return ("PlenaryBustedDirectory %s { minimal_init = '%s' }"):format(t.dir, init)
  end
end

local function busted_directory_bare(t)
  return "PlenaryBustedDirectory " .. t.dir
end

-- The same command with a shell left standing as its parent, the way an agent
-- or a script runs it.
local function under_shell(command)
  return function(t)
    local argv = { "/bin/sh", "-c", '"$@"; exit $?', "sh" }
    vim.list_extend(argv, command(t))
    return argv
  end
end

-- full = true:        the children boot tests/full_init.lua (make test-file picks
--                      it for a spec outside tests/spec/unit).
-- swept_on_return:    the script lived to its end, so its own sweep ran: every
--                      nvim of the run is gone by the time it returns, not
--                      a moment later when the guard gets to it.
-- unguarded = true:   the runner is told that an ancestor already left a guard,
--                      so nothing sweeps up after it: the run whose guard was
--                      killed as well. Only the parent watch is left.
-- expect = "pass":    the run exits 0.
-- expect = "timeout": the run exits non-zero and names every spec it gave up on.
-- kill = { signal, to }: once the fixtures are up, signal the process that was
--   started ("runner") or its whole process group ("group", what Ctrl-C and a
--   closed terminal do).
local scenarios = {
  { name = "wrapper-pass", specs = { "passing" }, command = wrapper(MINIMAL), expect = "pass" },
  {
    name = "wrapper-timeout",
    specs = HANGS,
    command = wrapper(MINIMAL),
    expect = "timeout",
    swept_on_return = true,
  },
  -- The only spec of its run, so nothing else can fail it.
  {
    name = "wrapper-signalled-timeout",
    specs = { "signalled" },
    command = wrapper(MINIMAL),
    expect = "timeout",
    swept_on_return = true,
  },
  {
    name = "wrapper-sigint",
    specs = HANGS,
    command = wrapper(MINIMAL),
    kill = { "sigint", "group" },
    swept_on_return = true,
  },
  {
    name = "wrapper-sigterm",
    specs = HANGS,
    command = wrapper(MINIMAL),
    kill = { "sigterm", "group" },
    swept_on_return = true,
  },
  {
    name = "wrapper-sighup",
    specs = HANGS,
    command = wrapper(MINIMAL),
    kill = { "sighup", "group" },
    swept_on_return = true,
  },
  {
    name = "wrapper-sigkill",
    specs = HANGS,
    command = wrapper(MINIMAL),
    kill = { "sigkill", "runner" },
  },
  {
    name = "make-file-pass",
    specs = { "passing" },
    command = make_file,
    full = true,
    expect = "pass",
  },
  {
    name = "make-file-timeout",
    specs = { "idle" },
    command = make_file,
    full = true,
    expect = "timeout",
  },
  -- make dies, the wrapper under it lives: the run ends by itself, and clean.
  {
    name = "make-sigkill",
    specs = { "idle" },
    command = make_file,
    full = true,
    kill = { "sigkill", "runner" },
  },
  {
    name = "direct-file-timeout",
    specs = { "idle" },
    command = direct(MINIMAL, busted_file),
    expect = "timeout",
  },
  {
    name = "direct-file-full-init-timeout",
    specs = { "idle" },
    command = direct(FULL, busted_file),
    full = true,
    expect = "timeout",
  },
  {
    name = "direct-directory-timeout",
    specs = HANGS,
    command = direct(MINIMAL, busted_directory(MINIMAL)),
    expect = "timeout",
  },
  {
    name = "direct-directory-no-opts-timeout",
    specs = { "idle" },
    command = direct(MINIMAL, busted_directory_bare),
    expect = "timeout",
  },
  {
    name = "direct-sigterm",
    specs = HANGS,
    command = direct(MINIMAL, busted_directory(MINIMAL)),
    kill = { "sigterm", "runner" },
  },
  {
    name = "direct-sigkill",
    specs = HANGS,
    command = direct(MINIMAL, busted_directory(MINIMAL)),
    kill = { "sigkill", "runner" },
  },
  -- Not the nested fixture: it loads no tests init, so it has no parent watch.
  {
    name = "direct-sigkill-unguarded",
    specs = { "idle", "wedged" },
    command = direct(MINIMAL, busted_directory(MINIMAL)),
    kill = { "sigkill", "runner" },
    unguarded = true,
  },
  {
    name = "direct-shell-sigkill",
    specs = HANGS,
    command = under_shell(direct(MINIMAL, busted_directory(MINIMAL))),
    kill = { "sigkill", "runner" },
  },
}

---------------------------------------------------------------------------
-- Coroutine plumbing: every scenario is a coroutine, so they overlap.

local function resume(co, ...)
  local ok, err = coroutine.resume(co, ...)
  if not ok then
    error(debug.traceback(co, err), 0)
  end
end

local function sleep(ms)
  local co = coroutine.running()
  vim.defer_fn(function()
    resume(co)
  end, ms)
  coroutine.yield()
end

--- Poll `done` every `step` ms for at most `limit` ms; true when it held.
local function wait_until(limit, step, done)
  local deadline = uv.now() + limit
  while true do
    if done() then
      return true
    end
    if uv.now() >= deadline then
      return false
    end
    sleep(step)
  end
end

---------------------------------------------------------------------------
-- Looking at processes.

--- Every process with its environment, one per line, or nil where `ps` is denied.
local function ps_snapshot()
  local co = coroutine.running()
  local ok = pcall(
    vim.system,
    { "ps", "-axEww", "-o", "pid=,command=" },
    { text = true },
    vim.schedule_wrap(function(res)
      resume(co, res)
    end)
  )
  if not ok then
    return nil
  end
  local res = coroutine.yield()
  if res.code ~= 0 then
    return nil
  end
  return vim.split(res.stdout, "\n", { trimempty = true })
end

--- The same from the kernel, or nil where that cannot be read either.
local function table_snapshot()
  local lines = {}
  local readable = process_table.each(function(process)
    local words = { process.pid }
    vim.list_extend(words, process.args)
    vim.list_extend(words, process.env)
    lines[#lines + 1] = table.concat(words, " ")
  end)
  return readable and lines or nil
end

-- Whichever of the two works here; nil when neither does.
local snapshot

-- Scenarios overlap and poll often; one listing serves them all for a moment.
local listing = { at = -math.huge }
local function processes()
  if uv.now() - listing.at > 400 then
    local lines = snapshot()
    listing = { at = uv.now(), lines = lines }
  end
  return listing.lines
end

--- The full init byte-compiles what it loads and dies where it may not.
local function full_init_boots()
  local dir = vim.fn.stdpath("cache") .. "/luac"
  vim.fn.mkdir(dir, "p")
  local probe = dir .. "/containment-check-probe"
  local fd = uv.fs_open(probe, "w", 420)
  if not fd then
    return false
  end
  uv.fs_close(fd)
  uv.fs_unlink(probe)
  return true
end

local function alive(pid)
  return uv.kill(pid, 0) == 0
end

local function command_of(line)
  local text = line:gsub("^%s*%d+%s+", "")
  -- Environment follows the arguments on the same line: stop at its first name.
  local cut = text:find(" [A-Z_][A-Z0-9_]*=")
  return (cut and text:sub(1, cut - 1) or text):sub(1, 160)
end

---------------------------------------------------------------------------

local root = vim.fn.tempname()

local function read_pids(dir)
  local pids = {}
  for name in vim.fs.dir(dir .. "/pids") do
    local pid = tonumber(vim.fn.readfile(dir .. "/pids/" .. name)[1])
    if pid then
      pids[name] = pid
    end
  end
  return pids
end

--- What is left of a scenario: { [pid] = description }.
local function survivors(dir, pids)
  local left = {}
  for label, pid in pairs(pids) do
    if alive(pid) then
      left[pid] = label
    end
  end
  if snapshot then
    for _, line in ipairs(processes() or {}) do
      if line:find(dir, 1, true) then
        local pid = tonumber(line:match("^%s*(%d+)"))
        if pid and pid ~= uv.os_getpid() then
          left[pid] = (left[pid] and left[pid] .. ": " or "") .. command_of(line)
        end
      end
    end
  end
  return left
end

local function describe_left(left)
  local parts = {}
  for pid, what in pairs(left) do
    parts[#parts + 1] = ("\n        pid %d  %s"):format(pid, what)
  end
  table.sort(parts)
  return table.concat(parts)
end

local function tail(path, lines)
  if vim.fn.filereadable(path) == 0 then
    return ""
  end
  local all = vim.fn.readfile(path)
  local from = math.max(1, #all - lines + 1)
  local out = {}
  for i = from, #all do
    out[#out + 1] = "        | " .. all[i]:gsub("\r", "")
  end
  return "\n      output:\n" .. table.concat(out, "\n")
end

local function run_scenario(s)
  -- Looked for as plain text among other scenarios' processes, so no scenario's
  -- directory may be the beginning of another's: hence the ending.
  local dir = root .. "/" .. s.name .. ".run"
  vim.fn.mkdir(dir .. "/pids", "p")
  vim.fn.mkdir(dir .. "/specs", "p")

  local labels, files = {}, {}
  for _, name in ipairs(s.specs) do
    if snapshot or not NEEDS_ENVIRONMENTS[name] then
      local file = ("%s/specs/%s_spec.lua"):format(dir, name)
      assert(uv.fs_copyfile(("%s/fixtures/%s_spec.lua"):format(here, name), file))
      files[#files + 1] = file
      vim.list_extend(labels, LABELS[name])
    end
  end

  -- The run's own environment: the marker, a short spec timeout, and no trace
  -- of a test run this check may itself have been started from.
  local env = {}
  for name, value in pairs(uv.os_environ()) do
    if not name:match("^NVIM_TEST_") then
      env[#env + 1] = name .. "=" .. value
    end
  end
  env[#env + 1] = "NVIM_CONTAINMENT_CHECK=" .. dir
  if s.unguarded then
    env[#env + 1] = "NVIM_TEST_RUN=" .. s.name
    env[#env + 1] = "NVIM_TEST_GUARDED=" .. s.name
  end
  -- A run that is meant to pass keeps plenary's own limit: it has nothing to
  -- sit out, and must not fail for being slow on a busy machine.
  if s.expect ~= "pass" then
    env[#env + 1] = "NVIM_TEST_TIMEOUT_MS=" .. SPEC_TIMEOUT_MS
  end

  local log = dir .. "/output.log"
  local out = assert(uv.fs_open(log, "w", 420))
  local argv = s.command({ dir = dir .. "/specs", file = files[1] })
  local exit
  local handle, pid = uv.spawn(table.remove(argv, 1), {
    args = argv,
    cwd = repo,
    env = env,
    stdio = { nil, out, out },
    -- A session of its own, as a command typed at a terminal has: signalling
    -- the group reaches what Ctrl-C would reach.
    detached = true,
  }, function(code, signal)
    exit = { code = code, signal = signal }
  end)
  uv.fs_close(out)
  if not handle then
    return false, "could not start: " .. tostring(pid)
  end

  local function started()
    for _, label in ipairs(labels) do
      if not uv.fs_stat(dir .. "/pids/" .. label) then
        return false
      end
    end
    return true
  end

  local function finish(ok, detail)
    local left = survivors(dir, read_pids(dir))
    if not exit then
      left[pid] = "the run itself"
    end
    for leftover in pairs(left) do
      uv.kill(leftover, "sigkill")
    end
    if not handle:is_closing() then
      handle:close()
    end
    return ok, detail .. (ok and "" or tail(log, 12))
  end

  if s.kill then
    local up = wait_until(START_LIMIT_MS, 50, function()
      return started() or exit ~= nil
    end)
    if not (up and started()) then
      return finish(false, "the fixtures never came up")
    end
    sleep(300)
    local signal, to = s.kill[1], s.kill[2]
    uv.kill(to == "group" and -pid or pid, signal)
  end

  if not wait_until(EXIT_LIMIT_MS, 50, function()
    return exit ~= nil
  end) then
    return finish(false, ("the run was still going after %d s"):format(EXIT_LIMIT_MS / 1000))
  end
  local ended = uv.now()

  if not started() then
    return finish(false, "the run ended before every fixture had started")
  end

  local pids = read_pids(dir)
  if s.swept_on_return then
    local late = {}
    local swept = wait_until(RETURN_LIMIT_MS, 20, function()
      late = {}
      for label, recorded in pairs(pids) do
        if alive(recorded) then
          late[recorded] = label
        end
      end
      return next(late) == nil
    end)
    if not swept then
      return finish(
        false,
        ("still alive %d s after the script returned:%s"):format(
          RETURN_LIMIT_MS / 1000,
          describe_left(late)
        )
      )
    end
  end
  local left
  local clean = wait_until(CLEAN_LIMIT_MS, 100, function()
    left = survivors(dir, pids)
    return next(left) == nil
  end)
  if not clean then
    return finish(
      false,
      ("still alive %d s after the run ended:%s"):format(CLEAN_LIMIT_MS / 1000, describe_left(left))
    )
  end
  local took = ("nothing left %.1f s after the run ended"):format((uv.now() - ended) / 1000)

  if s.expect == "pass" and not (exit.code == 0 and exit.signal == 0) then
    return finish(false, ("expected exit 0, got %d (signal %d)"):format(exit.code, exit.signal))
  end
  if s.expect == "timeout" then
    if exit.code == 0 then
      return finish(false, "a run whose specs never finished exited 0")
    end
    local text = table.concat(vim.fn.readfile(log), "\n")
    for _, file in ipairs(files) do
      local name = vim.fs.basename(file)
      if not text:find("Timed out after %d+ ms, terminating: [^\n]*" .. vim.pesc(name)) then
        return finish(false, "the run did not name " .. name .. " as timed out")
      end
    end
  end

  local how = exit.signal ~= 0 and ("killed by signal %d"):format(exit.signal)
    or ("exit %d"):format(exit.code)
  return finish(true, ("%s, %s"):format(how, took))
end

---------------------------------------------------------------------------

local only = arg[1]
local queue = {}
for _, s in ipairs(scenarios) do
  if not only or s.name:find(only) then
    queue[#queue + 1] = s
  end
end

local failed, skipped, running, total = 0, 0, 0, #queue
local full_boots = full_init_boots()

local function report(s, verdict, detail)
  io.stdout:write(("  %-4s  %-34s %s\n"):format(verdict, s.name, detail))
  io.stdout:flush()
end

local function pump()
  while running < JOBS and #queue > 0 do
    local s = table.remove(queue, 1)
    if s.full and not full_boots then
      skipped = skipped + 1
      report(s, "skip", "the full init cannot write its cache here (a command sandbox?)")
    else
      running = running + 1
      resume(coroutine.create(function()
        local ran, ok, detail = xpcall(run_scenario, debug.traceback, s)
        if not ran then
          ok, detail = false, "the check itself failed: " .. tostring(ok)
        end
        if not ok then
          failed = failed + 1
        end
        report(s, ok and "ok" or "FAIL", detail)
        running = running - 1
        pump()
      end))
    end
  end
end

resume(coroutine.create(function()
  snapshot = ps_snapshot() and ps_snapshot or table_snapshot() and table_snapshot or nil
  io.stdout:write(("containment check: %d scenario(s)\n"):format(total))
  if snapshot == table_snapshot then
    io.stdout:write(
      "  note: `ps -E` does not work here (a command sandbox, or not macOS); reading the process\n"
        .. "        table without it\n"
    )
  elseif not snapshot then
    io.stdout:write(
      "  note: process environments cannot be read here, so processes are followed by pid only\n"
        .. "        and the nested fixture, which only its environment gives away, is left out\n"
    )
  end
  pump()
end))

vim.wait(total * (START_LIMIT_MS + EXIT_LIMIT_MS + CLEAN_LIMIT_MS), function()
  return running == 0 and #queue == 0
end, 50)

vim.fn.delete(root, "rf")
local ran = total - skipped
io.stdout:write(
  failed == 0 and ("containment check: passed (%d run, %d skipped)\n"):format(ran, skipped)
    or ("containment check: %d of %d failed\n"):format(failed, ran)
)
os.exit(failed == 0 and 0 or 1)
