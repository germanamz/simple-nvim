local nvim_env = require("tests.helpers.nvim_env")
local git_fixture = require("tests.helpers.git_fixture")

-- Lean 4 buffers without a language server: what lean.nvim and this config's
-- own ftplugin/lean.lua give a `.lean` file before (or without) `lake serve`.
-- The real server is the slow lane's job (tests/spec/e2e-lsp/leanls_spec.lua),
-- so every example here runs with the elan bin dir stripped from PATH. That
-- also makes "no toolchain installed" the default condition under test rather
-- than a special case.
--
-- Most of these pin one property from two sides: that lean.nvim's ftplugin ran
-- (it owns the comment string, the indent, the mappings, the abbreviations and
-- the read-only rule), and that this config's ftplugin, which is sourced FIRST
-- because the config dir leads the runtimepath, did not shut it out. See
-- docs/lean.md.
describe("e2e: lean", function()
  local root, prev_cwd, prev_path, prev_notify, notes

  before_each(function()
    root = nvim_env.setup_isolated_env()
    prev_cwd = vim.fn.getcwd()
    prev_path = vim.env.PATH
    local kept = {}
    for _, dir in ipairs(vim.split(prev_path, ":", { plain = true })) do
      if not dir:find(".elan", 1, true) then
        kept[#kept + 1] = dir
      end
    end
    vim.env.PATH = table.concat(kept, ":")
    -- Collected rather than printed: a missing toolchain makes the client
    -- report that it could not spawn, which is correct and would otherwise
    -- scroll through every example's output.
    notes = {}
    prev_notify = vim.notify
    vim.notify = function(msg, level)
      notes[#notes + 1] = { msg = tostring(msg), level = level }
    end
  end)

  after_each(function()
    vim.notify = prev_notify
    vim.cmd("silent! tabonly!")
    vim.cmd("silent! %bwipeout!")
    vim.env.PATH = prev_path
    pcall(vim.fn.chdir, prev_cwd)
    nvim_env.teardown(root)
  end)

  -- Opens `path` from a fresh git repo holding `files`, and returns the buffer.
  local function open(files, path)
    local repo = git_fixture.repo({ commits = { { files = files, message = "init" } } })
    local canonical = vim.uv.fs_realpath(repo) or repo
    vim.fn.chdir(canonical)
    vim.cmd("edit " .. canonical .. "/" .. path)
    return vim.api.nvim_get_current_buf()
  end

  local MAIN = { ["Main.lean"] = 'def main : IO Unit :=\n  IO.println "hi"\n' }

  it("loads lean.nvim and applies its filetype settings", function()
    local bufnr = open(MAIN, "Main.lean")
    assert.are.equal("lean", vim.bo[bufnr].filetype)
    assert.is_not_nil(package.loaded["lean"], "lean.nvim did not load for a .lean buffer")
    assert.are.equal("-- %s", vim.bo[bufnr].commentstring)
    assert.are.equal(2, vim.bo[bufnr].shiftwidth)
    assert.is_true(vim.bo[bufnr].expandtab)
  end)

  -- The goal view is a proof-assistant cockpit; programs here are run from a
  -- terminal. lean.nvim's own default is to open it beside every Lean buffer.
  --
  -- In a tab of its own, like every goal-view example below: lean.nvim keeps
  -- one goal view per tabpage for the life of the process. It never auto-opens
  -- a second, so in a tab an earlier example used this would pass whatever the
  -- setting is; and the teardown's bwipeout takes that view's buffer with it,
  -- so reopening it in the same tab fails inside the plugin.
  it("keeps the goal view closed until asked for", function()
    vim.cmd("tabnew")
    open(MAIN, "Main.lean")
    local opened = vim.wait(500, function()
      return #vim.api.nvim_tabpage_list_wins(0) > 1
    end, 20)
    assert.is_false(opened, "a second window opened beside the Lean buffer")
  end)

  -- The goal view is rendered output, not code: `⊢ double n = 2 * n`. The
  -- config's global 'list' draws every space in it as a dot.
  it("shows the goal view without whitespace markers", function()
    vim.cmd("tabnew") -- a goal view of its own; see the example above
    open(MAIN, "Main.lean")
    assert.is_true(vim.wo.list, "the Lean buffer itself keeps the whitespace markers")
    local goal_view = require("lean.infoview").open()
    assert.is_false(vim.wo[goal_view.window.id].list)
  end)

  -- A session saved with the goal view open records its window, and restoring
  -- brings that window back as an empty split nothing will ever fill: the
  -- buffer in it is the plugin's, not a file. persistence.nvim saves on exit
  -- and announces it first, which is the moment to shut the view.
  it("closes the goal view before a session is saved", function()
    vim.cmd("tabnew") -- a goal view of its own; see the first goal-view example
    open(MAIN, "Main.lean")
    require("lean.infoview").open()
    assert.are.equal(2, #vim.api.nvim_tabpage_list_wins(0))
    vim.api.nvim_exec_autocmds("User", { pattern = "PersistenceSavePre" })
    assert.are.equal(
      1,
      #vim.api.nvim_tabpage_list_wins(0),
      "the goal view survived into the session"
    )
  end)

  -- Inlay hints are opt-in in every other filetype here (`<leader>uh`, see the
  -- LspAttach block in lua/plugins/lsp.lua). lean.nvim's default is to switch
  -- them on for each Lean buffer from its ftplugin.
  it("leaves inlay hints off until toggled", function()
    local bufnr = open(MAIN, "Main.lean")
    assert.is_false(vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }))
  end)

  it("installs the plugin's mappings under <LocalLeader>", function()
    open(MAIN, "Main.lean")
    local toggle = vim.fn.maparg("\\i", "n", false, true)
    assert.are.equal(1, toggle.buffer, "`\\i` is not mapped in the Lean buffer")
    local restart = vim.fn.maparg("\\r", "n", false, true)
    assert.are.equal(1, restart.buffer, "`\\r` is not mapped in the Lean buffer")
  end)

  -- `'` is an identifier character in Lean (`x'`, `foo'`), so mini.pairs
  -- doubling it is wrong far more often than right. mini.pairs is loaded here
  -- because its global map is what the buffer-local one has to beat.
  it("does not auto-pair the prime", function()
    require("lazy").load({ plugins = { "mini.pairs" } })
    assert.are.equal(1, vim.fn.maparg("'", "i", false, true).expr, "mini.pairs did not map `'`")
    open(MAIN, "Main.lean")
    local map = vim.fn.maparg("'", "i", false, true)
    assert.are.equal(1, map.buffer, "`'` still resolves to the global pairing map")
    assert.are.equal("'", map.rhs)
  end)

  -- Typing `\to` for `→` is an InsertCharPre handler lean.nvim registers per
  -- buffer. Headless nvim cannot enter insert mode, so this pins that the
  -- handler is armed and knows the table; the keystrokes themselves were
  -- checked in a real terminal.
  it("arms unicode abbreviations in the buffer", function()
    local bufnr = open(MAIN, "Main.lean")
    local armed = vim.api.nvim_get_autocmds({ event = "InsertCharPre", buffer = bufnr })
    assert.is_true(#armed > 0, "no InsertCharPre handler on the Lean buffer")
    assert.are.equal("→", require("lean.abbreviations").load()["to"])
  end)

  it("opens cleanly with no Lean toolchain on PATH", function()
    if vim.fn.executable("lean") == 1 then
      pending("a lean outside the elan bin dir is on PATH")
      return
    end
    local ok, err = pcall(open, MAIN, "Main.lean")
    assert.is_true(ok, "opening a .lean buffer raised: " .. tostring(err))
    vim.wait(300)
    for _, note in ipairs(notes) do
      assert.is_nil(
        note.msg:find("stack traceback", 1, true),
        "a Lua error surfaced while opening: " .. note.msg
      )
    end
    local bufnr = vim.api.nvim_get_current_buf()
    assert.are.equal("-- %s", vim.bo[bufnr].commentstring)
    assert.are.equal(1, vim.fn.maparg("\\i", "n", false, true).buffer)
  end)

  -- `gd` into a dependency lands under .lake/packages. lean.nvim makes those
  -- buffers read-only so a stray edit cannot desynchronise a package from its
  -- manifest; nothing here (format on save, the reload sweep) may object.
  it("opens a package file read-only", function()
    local files = { ["Main.lean"] = MAIN["Main.lean"] }
    files[".lake/packages/dep/Dep.lean"] = "def dep := 1\n"
    local ok, err = pcall(open, files, ".lake/packages/dep/Dep.lean")
    assert.is_true(ok, "opening a package file raised: " .. tostring(err))
    assert.is_false(vim.bo[vim.api.nvim_get_current_buf()].modifiable)
  end)
end)
