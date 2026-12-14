-- Keep the save-time Node daemons from outliving the session that started them.
--
-- Why this exists
-- ---------------
-- prettierd and eslint_d are fast because the first call forks a daemon that
-- stays up: `detached`, stdio closed, reparented to init. Nothing tells either
-- one that the editor has gone. Measured after a clean `:qa`:
--
--   prettierd  one daemon per working directory it formatted in, ~70 MB each,
--              with no idle timeout and no parent watch — so it stays until
--              reboot, and a day across several projects leaves one per project.
--   eslint_d   one daemon per ESLint install (the bundled one shows up as
--              "eslint_d - global"), ~80 MB, gone after 15 idle minutes.
--
-- Language servers are not part of this. They talk over stdio pipes that close
-- when nvim does, and every one of them was gone within two seconds on every
-- way of closing nvim that was tried: `:qa`, hangup, a killed terminal pane,
-- SIGKILL of either nvim process.
--
-- The two tools get two different fixes because only one of them has a switch.
local M = {}

-- eslint_d
-- --------
-- ESLINT_D_PPID is the tool's own parent watch: the daemon polls that pid once
-- a second and shuts down when it is gone, which also covers a crash or a
-- SIGKILL, where no exit hook runs.
--
-- Set on the process environment rather than at the two spawn sites (conform's
-- formatter and nvim-lint's linter) because nvim-lint's `env` option REPLACES
-- the child's environment instead of adding to it (lint.lua keeps only PATH),
-- so scoping it there means rebuilding HOME, TMPDIR and the rest by hand. The
-- name is the tool's own; nothing else reads it.
--
-- Giving eslint_d a parent also switches its idle exit off (lib/launcher.js:
-- idle defaults to 0 once a ppid is set), so the 15 minutes are restated here.
-- Without that a session left open for days would hold the daemon throughout.
--
-- A daemon belongs to whichever nvim started it. A second nvim reuses it while
-- it lasts and starts its own, bound to itself, the first time it finds it gone.
local ESLINT_D_IDLE_MINUTES = "15"

-- prettierd
-- ---------
-- No parent watch and no idle timeout exist to turn on, so the session stops
-- its daemons itself, and to do that it has to know which ones are its own.
-- prettierd keeps a portfile per daemon in $XDG_RUNTIME_DIR (falling back to
-- $TMPDIR), and `prettierd stop` stops every daemon that has a portfile there.
-- Handing the formatter a runtime dir no other process uses therefore makes
-- one `prettierd stop` mean exactly "the daemons this session started":
-- nothing to track per project, and another open nvim never loses the daemon
-- it is formatting with.
--
-- The directory is <state>/tool_daemons/<pid>/prettierd:
--
--   * NOT under Neovim's temp dir, the obvious per-instance place. When nvim is
--     ended by a signal it deletes that directory BEFORE VimLeavePre runs
--     (preserve_exit closes the memfiles, which removes the temp dir, and only
--     then calls getout). The portfiles went with it, the stop found nothing,
--     and the daemons were left running where no `prettierd stop` could reach
--     them. Closing the terminal is that path.
--   * keyed by pid so a session can tell its own directory from another's.
--   * named "prettierd" because the tool takes a runtime dir with that basename
--     as it is and appends "/.prettierd" to any other.
local own_runtime_dir

---@return string
local function sessions_root()
  return vim.fn.stdpath("state") .. "/tool_daemons"
end

--- The directory this session's prettierd daemons keep their portfiles in.
--- Not created here: prettierd makes it on first use, which is what lets
--- stop_prettierd tell a session that formatted from one that did not.
---
--- Resolved once, and setup() does it at startup. The state dir follows the
--- environment, and a directory that moved between the formatter's first run
--- and the exit hook would leave the hook looking in the wrong place.
---@return string
function M.prettierd_runtime_dir()
  own_runtime_dir = own_runtime_dir
    or ("%s/%d/prettierd"):format(sessions_root(), vim.uv.os_getpid())
  return own_runtime_dir
end

--- conform's `env` for the prettierd formatter (lua/plugins/conform.lua).
--- vim.system adds these to the inherited environment; it does not replace it.
---@return table<string, string>
function M.prettierd_env()
  return { XDG_RUNTIME_DIR = M.prettierd_runtime_dir() }
end

--- The prettierd to stop daemons with: whatever PATH resolves, which is the
--- copy conform formatted with, and otherwise mason's own by path.
---
--- The fallback is what makes the startup sweep work at all. mason.nvim is the
--- thing that puts its bin dir on PATH and it loads lazily, on the first file,
--- so at startup a bare `prettierd` resolves to nothing — and the spawn's
--- ENOENT is swallowed below, which made the miss silent.
---@return string
local function prettierd_bin()
  if vim.fn.executable("prettierd") == 1 then
    return "prettierd"
  end
  return vim.fn.stdpath("data") .. "/mason/bin/prettierd"
end

--- Stop the prettierd daemons recorded in `dir` (a session's runtime dir), then
--- drop that session's directory.
---
--- The directory is the only record of those daemons, so it goes only once the
--- stop succeeded; left in place, the next start tries again. `prettierd stop`
--- exits 0 for a portfile whose daemon is already dead, so a stale entry does
--- not keep a directory alive forever.
---@param dir string
---@param wait boolean block until the stop has finished
local function stop_daemons_in(dir, wait)
  local function forget(res)
    if res.code == 0 then
      vim.fn.delete(vim.fs.dirname(dir), "rf")
    end
  end
  -- pcall: vim.system raises ENOENT synchronously when the binary is missing,
  -- and both callers run where an error is worse than a daemon left over —
  -- VimLeavePre prints it across the exit, startup across the first screen.
  pcall(function()
    -- Scheduled, because on_exit runs in a fast context, where vim.fn is off
    -- limits.
    local stop = vim.system(
      { prettierd_bin(), "stop" },
      { env = { XDG_RUNTIME_DIR = dir }, timeout = 2000 },
      not wait and vim.schedule_wrap(forget) or nil
    )
    if wait then
      forget(stop:wait())
    end
  end)
end

--- Stop every prettierd daemon this session started.
---
--- Synchronous on purpose: the process is on its way out, and a stop that nvim
--- does not wait for is a stop that may never have been sent. It measured 30 ms
--- with two daemons up; the timeout only bounds one that hangs. A session that
--- never formatted with prettierd has no directory and pays nothing.
function M.stop_prettierd()
  local dir = M.prettierd_runtime_dir()
  if vim.uv.fs_stat(dir) then
    stop_daemons_in(dir, true)
  end
end

--- Is a process with this pid running? Signal 0 delivers nothing and only
--- reports. EPERM means the pid exists but is not ours to signal — another
--- user's, or one behind a sandbox — and that is still running.
---@param pid integer
---@return boolean
local function running(pid)
  local ok, _, err = vim.uv.kill(pid, 0)
  return ok == 0 or err == "EPERM"
end

--- Stop the daemons of sessions that ended without running their exit hook.
---
--- A SIGKILLed or crashed nvim leaves its prettierd daemons up and its
--- directory behind, and nothing else will ever look there: the private runtime
--- dir that makes the exit hook exact also hides those daemons from a plain
--- `prettierd stop`. A directory whose pid is no longer running is one of
--- those. Asynchronous — these are another session's leftovers, and this runs
--- at startup.
---
--- The usual case costs one directory listing that finds nothing.
function M.reap_orphans()
  local root = sessions_root()
  local own = vim.uv.os_getpid()
  for name, kind in vim.fs.dir(root) do
    local pid = kind == "directory" and name:match("^%d+$") and tonumber(name)
    -- A dead session's pid can be handed to a new nvim. Its directory is then
    -- ours, and the exit hook stops old and new daemons alike.
    if pid and pid ~= own and not running(pid) then
      stop_daemons_in(("%s/%s/prettierd"):format(root, name), false)
    end
  end
end

function M.setup()
  -- Fix the runtime dir now, while the state dir is the one nvim started with.
  -- The test harness is the case that needs it: each isolated spec re-points
  -- XDG_STATE_HOME at a temp tree and deletes it afterwards, and a directory
  -- resolved inside one of those was gone, portfiles and all, by the time the
  -- spec's nvim exited. Every run of the format-on-save specs left a daemon.
  M.prettierd_runtime_dir()

  vim.env.ESLINT_D_PPID = tostring(vim.uv.os_getpid())
  vim.env.ESLINT_D_IDLE = vim.env.ESLINT_D_IDLE or ESLINT_D_IDLE_MINUTES

  -- VimLeavePre also runs when nvim is ended by a signal (v:dying is 1), which
  -- is what closing the terminal amounts to: the UI process gets the hangup and
  -- sends the server SIGTERM. It does not run when nvim is SIGKILLed or
  -- crashes: eslint_d notices that on its own, and prettierd's daemons wait for
  -- the next nvim to start and reap them, below.
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("tool_daemons", { clear = true }),
    callback = M.stop_prettierd,
  })

  M.reap_orphans()
end

return M
