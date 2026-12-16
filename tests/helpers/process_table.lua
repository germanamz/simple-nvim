-- The processes this nvim may look into, with their arguments and environment,
-- read from the kernel.
--
-- `ps` is setuid root, so an agent's command sandbox on macOS refuses to start
-- it. The kernel calls it makes are still answered there, for the processes the
-- same command started; every other process is EPERM, and left out here.
--
-- One thing neither this nor `ps -E` can see: macOS gives out no environment
-- for the programs it ships (/bin/sh, /bin/sleep), so theirs reads as empty.

local M = {}

--- The first `count` NUL-terminated strings of `s` from byte `at`, and where
--- the next one would start.
local function strings(s, at, count)
  local out = {}
  while #out < count and at <= #s do
    local stop = s:find("\0", at, true) or #s + 1
    out[#out + 1] = s:sub(at, stop - 1)
    at = stop + 1
  end
  return out, at
end

--- Every string of `s` from byte `at` that is not empty. A program that retitles
--- itself (prettierd, eslint_d) leaves a run of NULs where its arguments were, so
--- an empty string is not the end of anything.
local function rest(s, at)
  local out = {}
  for text in s:sub(at):gmatch("%Z+") do
    out[#out + 1] = text
  end
  return out
end

local function darwin()
  local has_ffi, ffi = pcall(require, "ffi")
  if not has_ffi then
    return nil
  end
  ffi.cdef([[
    int proc_listallpids(void *buffer, int buffersize);
    int sysctl(int *name, unsigned int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
    int getpgid(int pid);
  ]])
  local C = ffi.C
  local CTL_KERN, KERN_ARGMAX, KERN_PROCARGS2 = 1, 8, 49

  local size = ffi.new("size_t[1]", ffi.sizeof("int"))
  local argmax = ffi.new("int[1]")
  if C.sysctl(ffi.new("int[2]", CTL_KERN, KERN_ARGMAX), 2, argmax, size, nil, 0) ~= 0 then
    return nil
  end
  local buffer = ffi.new("char[?]", argmax[0])

  return {
    pids = function()
      -- Asked without a buffer it says how many there are; leave room for more.
      local room = C.proc_listallpids(nil, 0) + 256
      local list = ffi.new("int[?]", room)
      local found = C.proc_listallpids(list, room * ffi.sizeof("int"))
      local pids = {}
      for i = 0, found - 1 do
        pids[#pids + 1] = list[i]
      end
      return pids
    end,
    -- int argc, the executable's path, padding, argc arguments, the environment.
    read = function(pid)
      size[0] = argmax[0]
      local name = ffi.new("int[3]", CTL_KERN, KERN_PROCARGS2, pid)
      if C.sysctl(name, 3, buffer, size, nil, 0) ~= 0 or size[0] < ffi.sizeof("int") then
        return nil
      end
      local argc = ffi.cast("int *", buffer)[0]
      local s = ffi.string(buffer, size[0])
      local path_end = s:find("\0", ffi.sizeof("int") + 1, true)
      local first = path_end and s:find("[^%z]", path_end)
      if not first then
        return nil
      end
      local args, at = strings(s, first, argc)
      return { pid = pid, pgid = C.getpgid(pid), args = args, env = rest(s, at) }
    end,
  }
end

local function linux()
  local function contents(path)
    local file = io.open(path, "rb")
    local text = file and file:read("*a")
    if file then
      file:close()
    end
    return text
  end
  return {
    pids = function()
      local pids = {}
      for name in vim.fs.dir("/proc") do
        pids[#pids + 1] = tonumber(name)
      end
      return pids
    end,
    read = function(pid)
      local dir = "/proc/" .. pid
      local cmdline, environ = contents(dir .. "/cmdline"), contents(dir .. "/environ")
      -- The name in the second field may hold spaces and parentheses itself.
      local pgid = (contents(dir .. "/stat") or ""):match(".*%) %S+ %d+ (%d+)")
      -- No command line: a kernel thread, or a process that is dead already.
      if not environ or not pgid or not cmdline or cmdline == "" then
        return nil
      end
      local _, argc = cmdline:gsub("%z", "")
      return {
        pid = pid,
        pgid = tonumber(pgid),
        args = (strings(cmdline, 1, argc)),
        env = rest(environ, 1),
      }
    end,
  }
end

local SOURCES = { Darwin = darwin, Linux = linux }
local source

--- Call `visit` with { pid, pgid, args, env } for each process that can be
--- read, straight after reading it: what the visitor then does to the pid, it
--- does to the process it was shown. Returns false where there is no way to
--- read the table.
function M.each(visit)
  if source == nil then
    local open = SOURCES[vim.uv.os_uname().sysname]
    source = open and open() or false
  end
  if not source then
    return false
  end
  for _, pid in ipairs(source.pids()) do
    local process = source.read(pid)
    if process then
      visit(process)
    end
  end
  return true
end

return M
