-- test-run-members.lua — list the processes of a test run, or signal them.
--
--   nvim -l scripts/test-run-members.lua <run> <group> [<signal>]
--
-- Prints "<pid> <command line>" for each process that is in process group
-- <group> (0 for none) or was started with NVIM_TEST_RUN=<run>, or with a value
-- nested in <run>, in its environment. Given a signal, sends it to each.
--
-- The proof and the signal go together: a process is signalled in the moment
-- its environment or group has been read, never from a list made earlier, when
-- its pid may have passed to somebody else's process.
--
-- Exits 3 where the process table cannot be read. reap-test-run.sh, which runs
-- this, then has only the process group to go by.

local script = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p")
local process_table =
  dofile(vim.fn.fnamemodify(script, ":h:h") .. "/tests/helpers/process_table.lua")

local run, group, signal = arg[1], tonumber(arg[2]), arg[3]
if not run or run == "" or not group then
  io.stderr:write("usage: test-run-members.lua <run> <group> [<signal>]\n")
  os.exit(2)
end

local mark = "NVIM_TEST_RUN=" .. run

local function is_member(process)
  if group ~= 0 and process.pgid == group then
    return true
  end
  for _, variable in ipairs(process.env) do
    if variable == mark or vim.startswith(variable, mark .. ".") then
      return true
    end
  end
  return false
end

local self = vim.uv.os_getpid()
local readable = process_table.each(function(process)
  if process.pid == self or not is_member(process) then
    return
  end
  if signal then
    vim.uv.kill(process.pid, "sig" .. signal:lower())
  end
  io.stdout:write(process.pid, " ", (table.concat(process.args, " "):gsub("%c", " ")), "\n")
end)
io.stdout:flush()
os.exit(readable and 0 or 3)
