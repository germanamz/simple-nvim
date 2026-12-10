-- Pins the one property biome's narrowed filetype list exists to hold: no
-- filetype gets two language servers claiming it.
--
-- biome's own default list covers json/jsonc/css/graphql on top of js/jsx/ts/tsx,
-- and lua/plugins/lsp.lua narrows it off those four because jsonls, cssls and
-- the graphql server already own them. Restoring biome's defaults — the obvious
-- "why are we fighting the plugin's own config" edit — silently reinstates two
-- servers and duplicate diagnostics on every .json and .css file in a biome
-- repo, with nothing else in the suite to notice.
local nvim_env = require("tests.helpers.nvim_env")

describe("smoke: language server filetype ownership", function()
  local root

  before_each(function()
    root = nvim_env.setup_isolated_env()
    -- The LSP stack is deferred to BufReadPre/BufNewFile; loading
    -- mason-lspconfig stands in for opening the first real file.
    require("lazy").load({ plugins = { "mason-lspconfig.nvim" } })
  end)

  after_each(function()
    nvim_env.teardown(root)
  end)

  local function filetypes(server)
    local cfg = vim.lsp.config[server]
    return (cfg and cfg.filetypes) or {}
  end

  local function set_of(server)
    local out = {}
    for _, ft in ipairs(filetypes(server)) do
      out[ft] = true
    end
    return out
  end

  it("registers biome for the four JS/TS filetypes", function()
    assert.are.same(
      { "javascript", "javascriptreact", "typescript", "typescriptreact" },
      filetypes("biome")
    )
  end)

  -- The list above is the decision; this is the reason for it. Asserted as a
  -- property rather than a second copy of the list, so it keeps holding if the
  -- JS/TS set is ever revised for some unrelated reason.
  for _, other in ipairs({ "jsonls", "cssls", "graphql" }) do
    it("gives biome no filetype that " .. other .. " already claims", function()
      local theirs = set_of(other)
      assert.is_true(next(theirs) ~= nil, other .. " has no filetypes; the check would be vacuous")
      for _, ft in ipairs(filetypes("biome")) do
        assert.is_nil(theirs[ft], ("biome and %s both claim %q"):format(other, ft))
      end
    end)
  end

  -- Tiltfiles: tilt's own language server (`tilt lsp start`, embedded in the
  -- tilt binary) is enabled for the tiltfile filetype and is the only server
  -- that claims it — pyright must not be widened onto Starlark, say, without
  -- this noticing the double attach.
  it("enables tilt_ls as the sole owner of tiltfile", function()
    assert.are.same({ "tiltfile" }, filetypes("tilt_ls"))
    assert.is_not_nil(vim.lsp._enabled_configs["tilt_ls"], "tilt_ls is registered but not enabled")
    for name in pairs(vim.lsp._enabled_configs) do
      if name ~= "tilt_ls" then
        assert.is_nil(set_of(name)["tiltfile"], name .. " also claims tiltfile")
      end
    end
  end)

  -- Zig: zls is the only server claiming the `zig` filetype, and it claims
  -- exactly that one. Two things are pinned here.
  --
  -- The list is narrowed from lspconfig's own { "zig", "zir" }: Neovim's
  -- filetype detection has no `zir` entry at all, so the second name can never
  -- match a buffer — restoring lspconfig's default (the obvious "stop fighting
  -- the plugin" edit) puts a dead filetype back with nothing else to notice.
  --
  -- Sole ownership matters more than it looks, because Neovim maps BOTH .zig
  -- and .zon to ft=zig: this single row is also what serves build.zig.zon, and
  -- a second server widened onto zig would double every diagnostic in both.
  it("enables zls as the sole owner of zig", function()
    assert.are.same({ "zig" }, filetypes("zls"))
    assert.is_not_nil(vim.lsp._enabled_configs["zls"], "zls is registered but not enabled")
    for name in pairs(vim.lsp._enabled_configs) do
      if name ~= "zls" then
        assert.is_nil(set_of(name)["zig"], name .. " also claims zig")
      end
    end
  end)

  -- Lean 4: the server's config is split across two owners. lean.nvim ships the
  -- half that knows Lean (command, root detection, handlers, on_init) as
  -- `lsp/leanls.lua` on ITS runtimepath entry; the `leanls` row in
  -- lua/plugins/lsp.lua adds this config's half (completion capabilities, the
  -- shared keymaps). Neovim merges the two by replacement and caches the result,
  -- and the plugin is lazy — so each example below is a way the merge has
  -- already gone wrong once. See docs/lean.md.
  --
  -- ORDER MATTERS in this block: the examples share one nvim, and the third one
  -- needs lean.nvim to be still unloaded when it starts.
  describe("lean", function()
    local function watches(server)
      return vim.lsp.config[server].capabilities.workspace.didChangeWatchedFiles.dynamicRegistration
    end

    it("enables leanls as the sole owner of lean", function()
      assert.are.same({ "lean" }, filetypes("leanls"))
      assert.is_not_nil(vim.lsp._enabled_configs["leanls"], "leanls is registered but not enabled")
      for name in pairs(vim.lsp._enabled_configs) do
        if name ~= "leanls" then
          assert.is_nil(set_of(name)["lean"], name .. " also claims lean")
        end
      end
    end)

    -- Every other server has file watching turned off (the loop in lsp.lua says
    -- why). Lean is the exception: the server learns that an imported module
    -- changed, and that `lake build` rewrote its reference data, only through
    -- watched-file events — without them a file goes on showing errors against
    -- a version of its import that no longer exists.
    it("keeps file watching on for leanls, and off for the rest", function()
      assert.is_true(watches("leanls"))
      assert.is_false(watches("zls"))
    end)

    -- Neovim resolves EVERY enabled config on each FileType event and caches
    -- it. Open a Lua file first and `leanls` is resolved while lean.nvim is
    -- still off the runtimepath: a config with filetypes and capabilities but
    -- no `cmd`. What saves the Lean file opened next is that lean.nvim calls
    -- vim.lsp.enable("leanls") as it loads, and enabling discards the cached
    -- resolution. Nothing in this config does that, so this fails the day the
    -- plugin stops enabling its own server (its `lsp.enable = false` setting,
    -- say) and the row has to start doing it instead.
    it("picks up the plugin's half even when it was resolved before the plugin loaded", function()
      assert.is_nil(
        package.loaded["lean"],
        "lean.nvim is already loaded; this example must run before any that loads it"
      )
      assert.is_nil(vim.lsp.config.leanls.cmd, "leanls has a cmd without lean.nvim; who set it?")
      require("lazy").load({ plugins = { "lean.nvim" } })
      assert.is_function(vim.lsp.config.leanls.cmd, "leanls kept its stale, cmd-less resolution")
    end)

    -- The plugin's on_init is what marks each didOpen as "do not build this
    -- file's dependencies"; with the field absent the server's own default is
    -- to build. The loop in lsp.lua wraps on_init for every row, and Neovim's
    -- merge replaces functions rather than chaining them, so the row opts out.
    it("leaves the plugin's on_init in place", function()
      require("lazy").load({ plugins = { "lean.nvim" } })
      local on_init = vim.lsp.config.leanls.on_init
      assert.is_function(on_init)
      local source = debug.getinfo(on_init, "S").source
      assert.is_truthy(
        source:find("lsp/leanls.lua", 1, true),
        "leanls on_init comes from " .. source .. ", not from lean.nvim"
      )
    end)

    -- The registration loop runs again if its spec's config does (`:Lazy
    -- reload`). The row's opt-out has to still be on the row the second time:
    -- clearing the flag in place meant the next pass wrapped on_init after all,
    -- and opening a file went back to compiling its imports.
    it("keeps the plugin's on_init when the servers are registered again", function()
      require("lazy").load({ plugins = { "lean.nvim" } })
      require("lazy.core.config").plugins["mason-lspconfig.nvim"].config()
      local source = debug.getinfo(vim.lsp.config.leanls.on_init, "S").source
      assert.is_truthy(
        source:find("lsp/leanls.lua", 1, true),
        "after a second registration leanls on_init comes from " .. source
      )
    end)
  end)

  -- Python: exactly one TYPE server. Neovim merges definition, implementation
  -- and reference results from every attached client, so a second one turns
  -- every `gd` into a list of the same place twice. ruff (diagnostics, fixes)
  -- also attaches to Python and is fine: it answers none of those requests.
  -- pyright is the one that would sneak back — it stays installed on machines
  -- that ran the old pin, and mason-lspconfig enables every installed server
  -- unless told otherwise. (The harness's data dir is empty, so the exclusion
  -- itself is what can be checked here, not its effect.)
  describe("python", function()
    it("enables basedpyright as the Python type server", function()
      assert.are.same({ "python" }, filetypes("basedpyright"))
      assert.is_not_nil(vim.lsp._enabled_configs["basedpyright"])
    end)

    it("keeps pyright out of mason-lspconfig's automatic enable", function()
      local auto = require("mason-lspconfig.settings").current.automatic_enable
      assert.is_table(auto)
      assert.is_true(vim.list_contains(auto.exclude or {}, "pyright"))
      assert.is_nil(vim.lsp._enabled_configs["pyright"])
    end)

    it("roots it at the workspace and hands it the interpreter", function()
      local cfg = vim.lsp.config.basedpyright
      assert.are.equal(require("config.python_root").root_dir, cfg.root_dir)
      assert.are.equal(require("config.python_lsp").before_init, cfg.before_init)
    end)

    it("keeps pyright's checking level rather than basedpyright's stricter default", function()
      local analysis = vim.lsp.config.basedpyright.settings.basedpyright.analysis
      assert.are.equal("standard", analysis.typeCheckingMode)
      -- lspconfig's own defaults survive the merge.
      assert.are.equal("openFilesOnly", analysis.diagnosticMode)
    end)

    -- A project config discards that "standard" and brings basedpyright's
    -- "recommended" back; :PythonQuiet is the local way out (config.pyright_mode).
    it("offers :PythonQuiet for projects whose own config is louder", function()
      assert.is_not_nil(vim.api.nvim_get_commands({})["PythonQuiet"])
    end)
  end)
end)
