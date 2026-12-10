local nvim_env = require("tests.helpers.nvim_env")
local git_fixture = require("tests.helpers.git_fixture")
local wait = require("tests.helpers.wait")

-- Real-server e2e for Lean 4: `lake serve` (or `lean --server`) attaching to a
-- Lean buffer through lean.nvim's server config plus this config's `leanls`
-- row. Slow lane (`make test-lsp`), self-skipping like its siblings: the
-- binaries are the toolchain elan installs, on PATH, never mason's.
--
-- elan resolves its home from $HOME, which the harness redirects, and resolves
-- a bare `lean` to the newest release by asking the network. Both are pinned
-- below — ELAN_HOME to the real install, ELAN_TOOLCHAIN to a toolchain already
-- on disk — so the lane neither loses the toolchain nor downloads a new one.
local REAL_ELAN_HOME = vim.env.ELAN_HOME or (vim.uv.os_homedir() .. "/.elan")

local LAKEFILE = table.concat({
  'name = "demo"',
  'defaultTargets = ["demo"]',
  "",
  "[[lean_lib]]",
  'name = "Hello"',
  "",
  "[[lean_exe]]",
  'name = "demo"',
  'root = "Main"',
  "",
}, "\n")

describe("e2e-lsp: leanls", function()
  local root, prev_cwd, prev_select, prev_env

  local function available()
    return vim.fn.executable("lake") == 1 and vim.fn.executable("elan") == 1
  end

  before_each(function()
    prev_env = { home = vim.env.ELAN_HOME, toolchain = vim.env.ELAN_TOOLCHAIN }
    root = nvim_env.setup_isolated_env()
    prev_cwd = vim.fn.getcwd()
    vim.env.ELAN_HOME = REAL_ELAN_HOME
    if available() then
      local installed = vim.fn.systemlist({ "elan", "toolchain", "list" })[1] or ""
      vim.env.ELAN_TOOLCHAIN = (installed:gsub("%s*%(.*%)$", ""))
    end
    -- lean.nvim asks "restart the file?" through vim.ui.select when a file's
    -- imports are out of date. Headless, the stock picker would wait on input
    -- that never comes; declining is also the answer that builds nothing.
    prev_select = vim.ui.select
    vim.ui.select = function(_, _, on_choice)
      on_choice(nil)
    end
  end)

  after_each(function()
    for _, c in ipairs(vim.lsp.get_clients({ name = "leanls" })) do
      pcall(function()
        c:stop(true)
      end)
    end
    vim.ui.select = prev_select
    vim.cmd("silent! %bwipeout!")
    pcall(vim.fn.chdir, prev_cwd)
    vim.env.ELAN_HOME = prev_env.home
    vim.env.ELAN_TOOLCHAIN = prev_env.toolchain
    nvim_env.teardown(root)
  end)

  -- Writes `files` into a fresh git repo, opens `path`, and returns the buffer
  -- and the repo's canonical path.
  local function open(files, path)
    local repo = git_fixture.repo({ commits = { { files = files, message = "init" } } })
    local canonical = vim.uv.fs_realpath(repo) or repo
    vim.fn.chdir(canonical)
    vim.cmd("edit " .. canonical .. "/" .. path)
    return vim.api.nvim_get_current_buf(), canonical
  end

  local function wait_attached(bufnr)
    wait.wait_for(function()
      return #vim.lsp.get_clients({ bufnr = bufnr, name = "leanls" }) > 0
    end, 60000, "leanls never attached to the Lean buffer")
    return vim.lsp.get_clients({ bufnr = bufnr, name = "leanls" })[1]
  end

  local function wait_diagnostic(bufnr, needle)
    wait.wait_for(function()
      for _, d in ipairs(vim.diagnostic.get(bufnr)) do
        if d.message:lower():find(needle, 1, true) then
          return true
        end
      end
      return false
    end, 60000, "leanls published no diagnostic mentioning " .. needle)
  end

  it("attaches in a Lake project and reports a type error", function()
    if not available() then
      pending("lake / elan not on PATH")
      return
    end
    local bufnr, project = open({
      ["lakefile.toml"] = LAKEFILE,
      ["Hello.lean"] = 'def hello := "world"\n',
      ["Main.lean"] = 'def x : Nat := "hello"\n',
    }, "Main.lean")

    local client = wait_attached(bufnr)
    assert.are.equal(project, vim.uv.fs_realpath(client.config.root_dir))
    wait_diagnostic(bufnr, "mismatch")
  end)

  -- The property the `inherit_on_init` flag on the row exists for. Main imports
  -- Hello and nothing has been built. A server left to its own default answers
  -- that by compiling Hello on the spot; with lean.nvim's on_init in place it
  -- reports the import as not built and waits to be asked. On a real project
  -- the difference is an unrequested build of every dependency of every file
  -- you open.
  it("does not build a file's dependencies when it opens", function()
    if not available() then
      pending("lake / elan not on PATH")
      return
    end
    local bufnr, project = open({
      ["lakefile.toml"] = LAKEFILE,
      ["Hello.lean"] = 'def hello := "world"\n',
      ["Main.lean"] = "import Hello\n\ndef main : IO Unit :=\n  IO.println hello\n",
    }, "Main.lean")

    wait_attached(bufnr)
    wait.wait_for(function()
      return #vim.diagnostic.get(bufnr) > 0
    end, 60000, "leanls said nothing about a file whose import is not built")

    local built = vim.fs.find("Hello.olean", { path = project, type = "file", limit = 1 })
    assert.are.same({}, built, "opening Main.lean compiled its import")
  end)

  -- No lakefile: lean.nvim falls back to `lean --server` rooted at the git
  -- repo. A scratch file gets the same checking as one in a project.
  it("serves a Lean file that is not in a Lake project", function()
    if not available() then
      pending("lake / elan not on PATH")
      return
    end
    local bufnr = open({ ["Scratch.lean"] = 'def x : Nat := "hello"\n' }, "Scratch.lean")

    wait_attached(bufnr)
    wait_diagnostic(bufnr, "mismatch")
  end)
end)
