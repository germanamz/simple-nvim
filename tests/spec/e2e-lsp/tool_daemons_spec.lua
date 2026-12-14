local wait = require("tests.helpers.wait")

-- Real-tool e2e for config.tool_daemons: after a session that formatted with
-- prettierd or eslint_d ends, no daemon it started is still running.
--
-- It lives in the slow lane beside the language-server specs because it has
-- their shape, not because a server is involved: it needs binaries mason
-- installs (so it marks itself pending without them, like its siblings), and
-- each case boots a second full nvim. That second process is the point. The
-- daemons are tied to the editor's EXIT, and the spec's own nvim exiting would
-- end the test, so a child session does the formatting and this one watches
-- what is left behind.
--
-- A daemon is recognised by its working directory, which is the project the
-- formatter ran in. That is exact where a count of `prettierd` processes is
-- not: the machine running the suite may have editors of its own open.
describe("e2e-lsp: save-time daemons die with the session", function()
  local full_init = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h")
    .. "/full_init.lua"
  local root, project, child

  local function write(path, text)
    local fd = assert(io.open(path, "w"))
    fd:write(text)
    fd:close()
  end

  local function read(path)
    local fd = io.open(path, "r")
    if not fd then
      return nil
    end
    local text = fd:read("*a")
    fd:close()
    return text
  end

  --- Pids of the prettierd / eslint_d daemons working in `dir`. Both tools
  --- retitle their daemon, so the process list shows the tool's name where the
  --- one-shot client shows `node <script>`.
  local function daemons_in(dir)
    local pids = {}
    local ps = vim.system({ "ps", "-axo", "pid=,command=" }, { text = true }):wait()
    for line in (ps.stdout or ""):gmatch("[^\n]+") do
      local pid, command = line:match("^%s*(%d+)%s+(.+)$")
      if pid and (command:find("^prettierd") or command:find("^eslint_d")) then
        local lsof = vim
          .system({ "lsof", "-a", "-d", "cwd", "-p", pid, "-Fn" }, { text = true })
          :wait()
        if ("\n" .. (lsof.stdout or "")):match("\nn([^\n]+)") == dir then
          pids[#pids + 1] = tonumber(pid)
        end
      end
    end
    return pids
  end

  --- Boot a second nvim on the real config in `project` and run `lines` in it.
  ---@param lines string[]
  ---@param env? table<string, string> on top of the isolated state and cache
  local function start_nvim(lines, env)
    local driver = root .. "/driver.lua"
    write(driver, table.concat(lines, "\n"))
    child = vim.system(
      { vim.v.progpath, "--headless", "-u", full_init, "-c", "luafile " .. driver },
      {
        cwd = project,
        text = true,
        -- State and cache only. The session then cannot touch real logs or
        -- sessions, and it keeps its daemon bookkeeping under `root`, while
        -- plugins, parsers and the config itself still resolve as they do for
        -- this process. Redirecting the config dir too would boot a session
        -- that cannot find parser-revisions.lua.
        env = vim.tbl_extend(
          "force",
          { XDG_STATE_HOME = root .. "/state", XDG_CACHE_HOME = root .. "/cache" },
          env or {}
        ),
      }
    )
    return child
  end

  --- A session that formats `file` and writes it, then either quits or sits
  --- idle for the caller to end.
  local function start_session(file, quit)
    return start_nvim({
      ("vim.cmd.edit(%q)"):format(file),
      -- An explicit, generous format: the save-time pass is capped at one
      -- second, which a cold daemon on a loaded machine can miss, and a missed
      -- pass would make this spec about the cap.
      'require("conform").format({ async = false, timeout_ms = 20000 })',
      'vim.cmd("silent write")',
      quit and 'vim.cmd("qa!")' or "",
    })
  end

  local function assert_no_daemon_left()
    local left = {}
    vim.wait(8000, function()
      left = daemons_in(project)
      return #left == 0
    end, 250)
    assert.are.same({}, left, "daemons still running in the project after nvim exited")
  end

  local function tools_missing(...)
    for _, tool in ipairs({ "lsof", ... }) do
      if vim.fn.executable(tool) ~= 1 then
        pending(tool .. " not on PATH")
        return true
      end
    end
    return false
  end

  before_each(function()
    root = vim.fn.tempname() .. "-daemons"
    vim.fn.mkdir(root .. "/project", "p")
    -- Canonical, because that is how lsof reports a working directory, and the
    -- temp dir sits behind a symlink on macOS.
    root = vim.uv.fs_realpath(root) or root
    project = root .. "/project"
    child = nil
  end)

  after_each(function()
    if child and not child:is_closing() then
      child:kill("sigkill")
      child:wait(5000)
    end
    -- Whatever a failing case left behind was started by this spec.
    for _, pid in ipairs(daemons_in(project)) do
      pcall(vim.uv.kill, pid, "sigterm")
    end
    vim.fn.delete(root, "rf")
  end)

  local function prettier_project()
    write(project .. "/.prettierrc", "{}\n")
    write(project .. "/data.json", '{"k":1,"z":[1,2]}\n')
  end

  local FORMATTED_JSON = '{ "k": 1, "z": [1, 2] }\n'

  it("leaves no prettierd behind after :qa", function()
    if tools_missing("prettierd") then
      return
    end
    prettier_project()

    local res = start_session("data.json", true):wait(60000)
    assert.are.equal(0, res.code, res.stderr)
    -- prettierd only ever formats through its daemon, so the formatted file is
    -- the proof that one was started — without it the assertion below would
    -- pass on a session that never ran the formatter at all.
    assert.are.equal(FORMATTED_JSON, read(project .. "/data.json"))

    assert_no_daemon_left()
  end)

  -- The path taken when the terminal goes away instead of a `:q`: the UI sends
  -- the server SIGTERM, Neovim exits through its deadly-signal handler, and
  -- VimLeavePre still runs there (v:dying is 1).
  it("leaves no prettierd behind when nvim is terminated by a signal", function()
    if tools_missing("prettierd") then
      return
    end
    prettier_project()

    local session = start_session("data.json", false)
    wait.wait_for(function()
      return read(project .. "/data.json") == FORMATTED_JSON
    end, 60000, "the child session never formatted data.json")
    assert.is_true(#daemons_in(project) > 0, "expected a prettierd while the session is up")

    session:kill("sigterm")
    session:wait(10000)

    assert_no_daemon_left()
  end)

  -- No exit hook runs for a SIGKILL, so the daemon does outlive that session;
  -- the first assertion pins that this case is real. What the config promises
  -- is that it does not stay: the next nvim to start finds the dead session's
  -- directory and stops what it left.
  it("reaps the prettierd of a SIGKILLed session at the next start", function()
    if tools_missing("prettierd") then
      return
    end
    prettier_project()

    local session = start_session("data.json", false)
    wait.wait_for(function()
      return read(project .. "/data.json") == FORMATTED_JSON
    end, 60000, "the child session never formatted data.json")
    session:kill("sigkill")
    session:wait(10000)
    assert.is_true(#daemons_in(project) > 0, "expected the daemon to survive a SIGKILL")

    -- This lane is run with mason's bin dir on PATH, which a real session does
    -- not have until mason.nvim loads on the first file. The sweep runs before
    -- that, so the starting nvim gets the PATH a real one starts with — the
    -- first version of the sweep passed here and reaped nothing in practice.
    local path = vim.tbl_filter(function(entry)
      return not entry:find("/mason/bin$")
    end, vim.split(vim.env.PATH, ":", { plain = true }))

    -- Long enough for the stop it spawns at startup to be sent.
    local res = start_nvim(
      { 'vim.cmd("sleep 1500m")', 'vim.cmd("qa!")' },
      { PATH = table.concat(path, ":") }
    ):wait(60000)
    assert.are.equal(0, res.code, res.stderr)

    assert_no_daemon_left()
  end)

  it("leaves no eslint_d behind after :qa", function()
    if tools_missing("eslint_d") then
      return
    end
    write(project .. "/package.json", '{ "name": "probe", "type": "module" }\n')
    write(
      project .. "/eslint.config.js",
      'export default [{ rules: { "prefer-const": "error" } }];\n'
    )
    write(project .. "/a.js", "let a = 1;\nexport default a;\n")

    local res = start_session("a.js", true):wait(60000)
    assert.are.equal(0, res.code, res.stderr)
    -- Same reasoning as the prettierd case: the applied fix shows the daemon ran.
    assert.are.equal("const a = 1;\nexport default a;\n", read(project .. "/a.js"))

    assert_no_daemon_left()
  end)
end)
