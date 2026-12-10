local nvim_env = require("tests.helpers.nvim_env")
local wait = require("tests.helpers.wait")
local git_fixture = require("tests.helpers.git_fixture")

describe("e2e: treesitter", function()
  local root, prev_cwd

  before_each(function()
    root = nvim_env.setup_isolated_env()
    prev_cwd = vim.fn.getcwd()
  end)

  after_each(function()
    vim.cmd("silent! %bwipeout!")
    pcall(vim.fn.chdir, prev_cwd)
    nvim_env.teardown(root)
  end)

  local cases = {
    {
      label = "lua",
      path = "sample.lua",
      content = "local x = 1\n",
      capture_col = 6,
    },
    {
      label = "typescript",
      path = "sample.ts",
      content = "const x: number = 1;\n",
      capture_col = 6,
    },
    {
      -- .tf → ft terraform (pinned by extension in init.lua, bypassing core's
      -- detect.tf content heuristic), parsed by the terraform parser. col 0 =
      -- the `resource` keyword.
      label = "terraform",
      path = "main.tf",
      content = 'resource "aws_instance" "web" {\n  ami = "ami-123"\n}\n',
      capture_col = 0,
    },
    {
      -- .graphql → ft graphql, same-named parser. col 0 = the `type` keyword.
      label = "graphql",
      path = "schema.graphql",
      content = "type Query {\n  hello: String\n}\n",
      capture_col = 0,
    },
    {
      -- .fga → ft fga (pinned by extension in init.lua), parsed by the
      -- out-of-tree fga parser config.ts_pinned registers (matoous/
      -- tree-sitter-fga is not in nvim-treesitter's registry). col 0 = the
      -- `model` keyword.
      label = "fga",
      path = "model.fga",
      content = "model\n  schema 1.1\n\ntype user\n",
      capture_col = 0,
    },
    {
      -- Tiltfile → ft tiltfile (core detects the name), parsed by the starlark
      -- parser lua/plugins/treesitter.lua registers for that ft — there is no
      -- `tiltfile` grammar. col 0 = the `load` call.
      label = "tiltfile",
      path = "Tiltfile",
      content = "load('ext://restart_process', 'docker_build_with_restart')\n",
      capture_col = 0,
    },
    {
      -- .zig → ft zig (core detection), same-named parser, so no
      -- language.register alias is needed. col 0 = the `pub` keyword.
      label = "zig",
      path = "sample.zig",
      content = "pub fn main() void {\n    return;\n}\n",
      capture_col = 0,
    },
  }

  for _, case in ipairs(cases) do
    it("attaches highlighter and sets foldexpr for " .. case.label, function()
      local repo = git_fixture.repo({
        commits = { { files = { [case.path] = case.content } }, message = "init" },
      })
      local canonical = vim.uv.fs_realpath(repo) or repo
      vim.fn.chdir(canonical)
      vim.cmd("edit " .. canonical .. "/" .. case.path)
      local bufnr = vim.api.nvim_get_current_buf()

      wait.wait_for(function()
        return vim.treesitter.highlighter.active[bufnr] ~= nil
      end, 5000, "treesitter highlighter never attached")

      assert.is_not_nil(
        vim.treesitter.highlighter.active[bufnr],
        "treesitter highlighter not active"
      )

      local captures = vim.treesitter.get_captures_at_pos(bufnr, 0, case.capture_col)
      assert.is_true(
        #captures >= 1,
        "expected ≥1 capture at row 0 col " .. case.capture_col .. ", got " .. #captures
      )

      assert.are.equal(
        "v:lua.vim.treesitter.foldexpr()",
        vim.wo.foldexpr,
        "foldexpr not set to treesitter foldexpr"
      )
    end)
  end

  -- Go html templates parse with the gotmpl parser (so `{{ ... }}` actions
  -- highlight) and inject the surrounding markup back as html (so tags
  -- highlight). Assert BOTH language trees produce captures — this is the pair
  -- that a naive single-parser setup would miss.
  it("highlights gotmpl actions and injected html in a gohtmltmpl buffer", function()
    local repo = git_fixture.repo({
      commits = { { files = { ["page.tmpl"] = "<div>{{ .Name }}</div>\n" } }, message = "init" },
    })
    local canonical = vim.uv.fs_realpath(repo) or repo
    vim.fn.chdir(canonical)
    vim.cmd("edit " .. canonical .. "/page.tmpl")
    local bufnr = vim.api.nvim_get_current_buf()

    assert.are.equal("gohtmltmpl", vim.bo[bufnr].filetype)

    wait.wait_for(function()
      return vim.treesitter.highlighter.active[bufnr] ~= nil
    end, 5000, "treesitter highlighter never attached")
    -- Force a full parse so the injected html tree is materialized before we
    -- probe captures (injections parse lazily).
    vim.treesitter.get_parser(bufnr):parse(true)

    local function langs_at(col)
      local seen = {}
      for _, c in ipairs(vim.treesitter.get_captures_at_pos(bufnr, 0, col)) do
        seen[c.lang] = true
      end
      return seen
    end

    -- col 1 = the `div` tag name, highlighted by the injected html tree.
    assert.is_true(langs_at(1).html == true, "expected an injected html capture on the <div> tag")
    -- col 9 = `.Name` inside the action, highlighted by the primary gotmpl tree.
    assert.is_true(langs_at(9).gotmpl == true, "expected a gotmpl capture inside the {{ }} action")
  end)

  -- Zig object notation. Neovim maps .zon to ft=zig (core's own extension
  -- table; nothing in init.lua overrides it), and there is no `zon` grammar —
  -- so build.zig.zon is parsed by the ZIG grammar, whose root expects container
  -- members and not a top-level `.{ ... }` tuple.
  --
  -- That mismatch is real: the tree comes back with has_error() true, and the
  -- file is misread as one `container_field` holding a range_expression. This
  -- test exists because the OBVIOUS conclusion from that — give .zon its own
  -- filetype, or skip treesitter for it — makes things worse. The error node
  -- lands on the closing brace and nothing else; every token that matters still
  -- gets the capture it should, which is what is pinned here. Losing ft=zig
  -- would also silently take zls and zigfmt away from the manifest, since both
  -- are keyed on that filetype. See docs/zig.md.
  it("highlights a build.zig.zon through the zig grammar despite the top-level tuple", function()
    local repo = git_fixture.repo({
      commits = {
        {
          files = {
            ["build.zig.zon"] = '.{\n    .name = .myproject,\n    .version = "0.1.0",\n}\n',
          },
        },
        message = "init",
      },
    })
    local canonical = vim.uv.fs_realpath(repo) or repo
    vim.fn.chdir(canonical)
    vim.cmd("edit " .. canonical .. "/build.zig.zon")
    local bufnr = vim.api.nvim_get_current_buf()

    assert.are.equal("zig", vim.bo[bufnr].filetype)

    wait.wait_for(function()
      return vim.treesitter.highlighter.active[bufnr] ~= nil
    end, 5000, "treesitter highlighter never attached")

    local function captures_at(row, col)
      local seen = {}
      for _, c in ipairs(vim.treesitter.get_captures_at_pos(bufnr, row, col)) do
        seen[c.capture] = true
      end
      return seen
    end

    -- row 1 col 6 = the `n` of `.name`: the field name of the manifest entry.
    assert.is_true(
      captures_at(1, 6)["variable.member"] == true,
      "expected .name to highlight as a struct member"
    )
    -- row 2 col 16 = inside "0.1.0": the value must read as a string, not as
    -- whatever the misparsed range_expression above it would suggest.
    assert.is_true(
      captures_at(2, 16)["string"] == true,
      "expected the version value to be a string"
    )
  end)

  -- OpenFGA models: the queries are vendored in queries/fga/ (upstream's use a
  -- predicate core Neovim has no handler for), so exercise each of them —
  -- highlights, indents, folds — against a representative model rather than
  -- trusting the parser alone.
  describe("fga (OpenFGA)", function()
    local MODEL = {
      "model", -- 0
      "  schema 1.1", -- 1
      "", -- 2
      "type user", -- 3
      "", -- 4
      "type group", -- 5
      "  relations", -- 6
      "    define member: [user]", -- 7
      "", -- 8
      "# folders nest", -- 9
      "type folder", -- 10
      "  relations", -- 11
      "    define parent: [folder]", -- 12
      "    define viewer: [user, user:*, group#member with non_expired] or viewer from parent", -- 13
      "", -- 14
      "condition non_expired(current_time: timestamp, grant_time: timestamp) {", -- 15
      "  current_time < grant_time && grant_time.getFullYear() > 2000", -- 16
      "}", -- 17
    }

    local bufnr

    local function open_model()
      local repo = git_fixture.repo({
        commits = {
          { files = { ["model.fga"] = table.concat(MODEL, "\n") .. "\n" } },
          message = "init",
        },
      })
      local canonical = vim.uv.fs_realpath(repo) or repo
      vim.fn.chdir(canonical)
      vim.cmd("edit " .. canonical .. "/model.fga")
      bufnr = vim.api.nvim_get_current_buf()
      wait.wait_for(function()
        return vim.treesitter.highlighter.active[bufnr] ~= nil
      end, 5000, "treesitter highlighter never attached to the fga buffer")
      vim.treesitter.get_parser(bufnr):parse(true)
    end

    local function captures_at(row, col)
      local names = {}
      for _, c in ipairs(vim.treesitter.get_captures_at_pos(bufnr, row, col)) do
        names[c.capture] = true
      end
      return names
    end

    it("parses the whole model without error nodes", function()
      open_model()
      assert.is_false(
        vim.treesitter.get_parser(bufnr):parse(true)[1]:root():has_error(),
        "grammar produced ERROR nodes for a valid model"
      )
    end)

    it("highlights keywords, types, relations, refs, conditions and comments", function()
      open_model()
      assert.is_true(captures_at(0, 0)["keyword"] == true, "`model` should be @keyword")
      assert.is_true(captures_at(5, 0)["keyword.type"] == true, "`type` should be @keyword.type")
      assert.is_true(captures_at(5, 5)["type"] == true, "type name should be @type")
      assert.is_true(captures_at(7, 4)["keyword"] == true, "`define` should be @keyword")
      assert.is_true(captures_at(7, 11)["property"] == true, "relation name should be @property")
      assert.is_true(captures_at(7, 20)["type"] == true, "`[user]` restriction should be @type")
      -- line 13: `    define viewer: [user, user:*, group#member with non_expired] or viewer from parent`
      assert.is_true(captures_at(13, 34)["type"] == true, "`group#member` ref should be @type")
      assert.is_true(
        captures_at(13, 47)["keyword.operator"] == true,
        "`with` should be @keyword.operator"
      )
      assert.is_true(
        captures_at(13, 52)["function.call"] == true,
        "condition reference should be @function.call"
      )
      assert.is_true(
        captures_at(13, 65)["keyword.operator"] == true,
        "`or` should be @keyword.operator"
      )
      assert.is_true(
        captures_at(13, 75)["keyword.operator"] == true,
        "`from` should be @keyword.operator"
      )
      assert.is_true(captures_at(9, 0)["comment"] == true, "`# …` should be @comment")
      assert.is_true(
        captures_at(15, 0)["keyword.function"] == true,
        "`condition` should be @keyword.function"
      )
      assert.is_true(captures_at(15, 10)["function"] == true, "condition name should be @function")
      assert.is_true(
        captures_at(15, 22)["variable.parameter"] == true,
        "condition param should be @variable.parameter"
      )
      assert.is_true(
        captures_at(15, 36)["type.builtin"] == true,
        "`timestamp` should be @type.builtin"
      )
      assert.is_true(captures_at(16, 15)["operator"] == true, "CEL `<` should be @operator")
      -- `grant_time.getFullYear()`: the call pattern and the generic
      -- @variable pattern both match the identifier; the LAST capture is the
      -- one the highlighter paints, so it has to be the call.
      local call = vim.treesitter.get_captures_at_pos(bufnr, 16, 42)
      assert.are.equal(
        "function.call",
        call[#call].capture,
        "CEL call should paint as @function.call"
      )
    end)

    it("indents relations under type, define under relations, and CEL under condition", function()
      open_model()
      vim.api.nvim_set_current_buf(bufnr)
      local indent = require("nvim-treesitter.indent").get_indent
      -- 1-indexed lines
      assert.are.equal(0, indent(6), "`type group` should sit at column 0")
      assert.are.equal(2, indent(7), "`relations` should be indented under its type")
      assert.are.equal(4, indent(8), "`define` should be indented under relations")
      assert.are.equal(4, indent(14), "a second `define` keeps the relations indent")
      assert.are.equal(2, indent(17), "a CEL line is indented inside the condition body")
      assert.are.equal(0, indent(18), "the closing `}` returns to column 0")
    end)

    -- What `o` / <CR> compute: the blank line's indent comes from the last node
    -- of the line above. Built through the API rather than a git fixture; the
    -- interesting rows are the empty ones.
    it("indents a new blank line from the structure above it", function()
      -- A file without the `model` / `schema` header is one ERROR node, and
      -- (ERROR) @indent.auto hands every line back to autoindent (-1); the
      -- header keeps this a valid model so the structure rules are what's
      -- measured.
      local lines = {
        "model", -- 1
        "  schema 1.1", -- 2
        "type user", -- 3
        "", -- 4  after a relation-less type: stay at 0 for the next `type`
        "type folder", -- 5
        "  relations", -- 6
        "", -- 7  after relations: the first define goes to 4
        "    define parent: [folder]", -- 8
        "", -- 9  after a define: the next define stays at 4
        "condition c(x: int) {", -- 10
        "", -- 11 inside the body
        "  x > 1", -- 12
        "}", -- 13
        "", -- 14 after the body: back to 0
      }
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
      vim.bo[buf].filetype = "fga"
      vim.bo[buf].shiftwidth = 2
      vim.api.nvim_set_current_buf(buf)
      vim.treesitter.start(buf, "fga")
      vim.treesitter.get_parser(buf):parse(true)
      local indent = require("nvim-treesitter.indent").get_indent
      assert.are.equal(0, indent(4))
      assert.are.equal(4, indent(7))
      assert.are.equal(4, indent(9))
      assert.are.equal(2, indent(11))
      assert.are.equal(0, indent(14))
    end)

    -- Mid-typing: `relations` with no define yet is an ERROR node *beside*
    -- the type declaration, not inside it. Kept in its own buffer because an
    -- ERROR anywhere makes nvim-treesitter treat every top-level node as
    -- "in error" (parent:has_error() is transitive), which shifts the
    -- error-free expectations above.
    it("indents the first define under a bare `relations` while it is still being typed", function()
      local lines = { "model", "  schema 1.1", "type doc", "  relations", "" }
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
      vim.bo[buf].filetype = "fga"
      vim.bo[buf].shiftwidth = 2
      vim.api.nvim_set_current_buf(buf)
      vim.treesitter.start(buf, "fga")
      vim.treesitter.get_parser(buf):parse(true)
      assert.are.equal(4, require("nvim-treesitter.indent").get_indent(5))
    end)

    -- A `#` comment after the LAST define of a relations block is a trailing
    -- extra that tree-sitter hangs off source_file, so nvim-treesitter's
    -- indentexpr would put it — and the line opened under it — at column 0.
    -- config.fga_indent hands comment lines and the line after one back to
    -- autoindent; that is what the buffer's indentexpr points at.
    it("keeps a trailing comment, and the line after it, at the block's indent", function()
      open_model()
      vim.api.nvim_set_current_buf(bufnr)
      assert.are.equal("v:lua.require'config.fga_indent'.indentexpr()", vim.bo[bufnr].indentexpr)
      vim.api.nvim_buf_set_lines(bufnr, 14, 14, false, { "    # trailing note", "" })
      vim.treesitter.get_parser(bufnr):parse(true)
      local function indentexpr(lnum)
        vim.v.lnum = lnum
        return vim.fn.eval(vim.bo[bufnr].indentexpr)
      end
      -- -1 = keep the current indent / autoindent from the previous line
      assert.are.equal(-1, indentexpr(15), "the comment line itself")
      assert.are.equal(-1, indentexpr(16), "the blank line opened under it")
      -- everything else still goes through treesitter
      assert.are.equal(4, indentexpr(14), "`define viewer` above the comment")
    end)

    it("folds a type declaration and a condition, not a lone `type user`", function()
      open_model()
      vim.api.nvim_set_current_buf(bufnr)
      -- foldexpr(lnum) reads its argument (v:lnum is only the fallback when
      -- called from 'foldexpr' with no args), so pass the line directly.
      local function level(lnum)
        return vim.treesitter.foldexpr(lnum)
      end
      assert.are.equal(">1", level(6), "`type group` opens a fold")
      assert.are.equal(">1", level(16), "`condition …` opens a fold")
      assert.are.equal("0", level(4), "`type user` (one line) is not a fold")
    end)
  end)

  -- Tiltfiles are Starlark. Core detects the filetype but ships neither a
  -- parser mapping (it would look for a `tiltfile` grammar) nor an ftplugin
  -- (no commentstring, no indent), so pin what this config layers on top: the
  -- starlark parser via language.register, and ftplugin/starlark.lua's options.
  describe("tiltfile (Starlark)", function()
    local TILTFILE = {
      "# dev loop", -- 0
      "load('ext://restart_process', 'docker_build_with_restart')", -- 1
      "", -- 2
      "def deploy(name):", -- 3
      "    k8s_yaml('k8s/%s.yaml' % name)", -- 4
      "    return True", -- 5
      "", -- 6
      "deploy('web')", -- 7
    }

    local bufnr

    local function open_tiltfile()
      local repo = git_fixture.repo({
        commits = {
          { files = { ["Tiltfile"] = table.concat(TILTFILE, "\n") .. "\n" } },
          message = "init",
        },
      })
      local canonical = vim.uv.fs_realpath(repo) or repo
      vim.fn.chdir(canonical)
      vim.cmd("edit " .. canonical .. "/Tiltfile")
      bufnr = vim.api.nvim_get_current_buf()
      wait.wait_for(function()
        return vim.treesitter.highlighter.active[bufnr] ~= nil
      end, 5000, "treesitter highlighter never attached to the Tiltfile buffer")
      vim.treesitter.get_parser(bufnr):parse(true)
    end

    local function captures_at(row, col)
      local names = {}
      for _, c in ipairs(vim.treesitter.get_captures_at_pos(bufnr, row, col)) do
        names[c.capture] = true
      end
      return names
    end

    it("parses a Tiltfile with the starlark grammar, without error nodes", function()
      open_tiltfile()
      assert.are.equal("tiltfile", vim.bo[bufnr].filetype)
      assert.are.equal("starlark", vim.treesitter.language.get_lang("tiltfile"))
      assert.are.equal("starlark", vim.treesitter.get_parser(bufnr):lang())
      assert.is_false(
        vim.treesitter.get_parser(bufnr):parse(true)[1]:root():has_error(),
        "grammar produced ERROR nodes for a valid Tiltfile"
      )
    end)

    it("highlights comments, calls, defs, strings and booleans", function()
      open_tiltfile()
      assert.is_true(captures_at(0, 0)["comment"] == true, "`# dev loop` should be @comment")
      assert.is_true(captures_at(1, 0)["function.call"] == true, "`load` should be @function.call")
      assert.is_true(captures_at(1, 5)["string"] == true, "the extension path should be @string")
      assert.is_true(
        captures_at(3, 0)["keyword.function"] == true,
        "`def` should be @keyword.function"
      )
      assert.is_true(captures_at(3, 4)["function"] == true, "`deploy` should be @function")
      assert.is_true(captures_at(5, 11)["boolean"] == true, "`True` should be @boolean")
    end)

    -- ftplugin/tiltfile.lua → ftplugin/starlark.lua: `#` comments (so gcc
    -- works — the runtime has no ftplugin for either ft) and the 4-space indent
    -- Starlark shares with Python (buildifier's output, and what the runtime's
    -- python ftplugin gives python buffers here), over the config's global 2.
    it("gets a `#` commentstring and 4-space indent from the ftplugin", function()
      open_tiltfile()
      assert.are.equal("# %s", vim.bo[bufnr].commentstring)
      assert.are.equal(4, vim.bo[bufnr].shiftwidth)
      assert.are.equal(4, vim.bo[bufnr].softtabstop)
      assert.is_true(vim.bo[bufnr].expandtab)
    end)

    it("indents a def body one shiftwidth and folds the def", function()
      open_tiltfile()
      vim.api.nvim_set_current_buf(bufnr)
      assert.are.equal("v:lua.require'nvim-treesitter'.indentexpr()", vim.bo[bufnr].indentexpr)
      -- line 5 (1-based) = `    k8s_yaml(...)`, the first body line under `def`
      assert.are.equal(4, require("nvim-treesitter.indent").get_indent(5))
      -- foldexpr(lnum) reads its argument (v:lnum is only the fallback when
      -- called from 'foldexpr' with no args), so pass the line directly.
      assert.are.equal(">1", vim.treesitter.foldexpr(4), "`def deploy` opens a fold")
      assert.are.equal("0", vim.treesitter.foldexpr(2), "a top-level call is not a fold")
    end)
  end)

  -- Lean 4 through the out-of-tree tree-sitter-lean grammar. The grammar is on
  -- trial (docs/lean.md): it parses a subset of Lean, and where it fails it
  -- loses the structure of the rest of the file. So this block pins two things
  -- separately — what the grammar buys on a file it parses, and that a file it
  -- cannot parse is still a usable buffer.
  --
  -- The elan bin dir is stripped from PATH for the block: these are parser
  -- examples and must not start a real `lake serve` behind them.
  describe("lean", function()
    local CLEAN = {
      "structure Point where", -- 0
      "  x : Nat", -- 1
      "  y : Nat := 0", -- 2
      "  deriving Repr", -- 3
      "", -- 4
      "def norm (p : Point) : Nat :=", -- 5
      "  match p.x with", -- 6
      "  | 0 => p.y", -- 7
      "  | k + 1 => k + p.y", -- 8
      "", -- 9
      "def main : IO Unit := do", -- 10
      "  let s ← IO.getStdin", -- 11
      "  let l ← s.getLine", -- 12
      "  IO.println l", -- 13
    }
    -- Valid Lean that the grammar does not cover: an `if` with no `else`
    -- inside a `do` block.
    local BROKEN = {
      "def first (n : Nat) : Nat :=", -- 0
      "  n + 1", -- 1
      "", -- 2
      "def greet (b : Bool) : IO Unit := do", -- 3
      "  if b then", -- 4
      '    IO.println "y"', -- 5
      '  IO.println "done"', -- 6
      "", -- 7
      "def last (n : Nat) : Nat :=", -- 8
      "  n + 2", -- 9
    }

    local bufnr, prev_path

    before_each(function()
      prev_path = vim.env.PATH
      local kept = {}
      for _, dir in ipairs(vim.split(prev_path, ":", { plain = true })) do
        if not dir:find(".elan", 1, true) then
          kept[#kept + 1] = dir
        end
      end
      vim.env.PATH = table.concat(kept, ":")
    end)

    after_each(function()
      vim.env.PATH = prev_path
    end)

    local function open_lean(lines)
      local repo = git_fixture.repo({
        commits = {
          { files = { ["Main.lean"] = table.concat(lines, "\n") .. "\n" } },
          message = "init",
        },
      })
      local canonical = vim.uv.fs_realpath(repo) or repo
      vim.fn.chdir(canonical)
      vim.cmd("edit " .. canonical .. "/Main.lean")
      bufnr = vim.api.nvim_get_current_buf()
      wait.wait_for(function()
        return vim.treesitter.highlighter.active[bufnr] ~= nil
      end, 5000, "treesitter highlighter never attached to the Lean buffer")
      return vim.treesitter.get_parser(bufnr):parse(true)[1]:root()
    end

    local function captures_at(row, col)
      local names = {}
      for _, c in ipairs(vim.treesitter.get_captures_at_pos(bufnr, row, col)) do
        names[c.capture] = true
      end
      return names
    end

    it("parses a program with the lean grammar, without error nodes", function()
      local root = open_lean(CLEAN)
      assert.are.equal("lean", vim.bo[bufnr].filetype)
      assert.are.equal("lean", vim.treesitter.get_parser(bufnr):lang())
      assert.is_false(root:has_error(), "grammar produced ERROR nodes for the clean sample")
      assert.is_true(captures_at(5, 4)["function"] == true, "`norm` should be @function")
    end)

    it("folds a structure and a def", function()
      open_lean(CLEAN)
      vim.api.nvim_set_current_buf(bufnr)
      assert.are.equal("v:lua.vim.treesitter.foldexpr()", vim.wo.foldexpr)
      assert.are.equal(">1", vim.treesitter.foldexpr(1), "`structure Point` opens a fold")
      assert.are.equal(">1", vim.treesitter.foldexpr(6), "`def norm` opens a fold")
      -- Line 10, between the two defs. (Not line 5: the grammar ends a
      -- structure that has a `deriving` clause at the start of the next
      -- declaration, so that fold runs through the blank line after it.)
      assert.are.equal(
        "0",
        vim.treesitter.foldexpr(10),
        "the blank line between defs is not folded"
      )
    end)

    -- `]]` / `[[` (config.ts_sections) start from the grammar's locals query,
    -- which marks only def-like names as functions — but the motion then stops
    -- at every node of the type those resolve to, and this grammar wraps each
    -- top-level command in the same `declaration` node. So the structure is a
    -- stop too, which is what you want from a section motion in Lean.
    it("gives ]] one stop per top-level declaration", function()
      open_lean(CLEAN)
      local rows = {}
      for _, t in ipairs(require("config.ts_sections").targets(bufnr)) do
        rows[#rows + 1] = t.row
      end
      assert.are.same({ 0, 5, 10 }, rows)
    end)

    -- queries/lean/context.scm is the one query file vendored here: the grammar
    -- ships none for nvim-treesitter-context.
    it("names the enclosing definition for the context header", function()
      local root = open_lean(CLEAN)
      local query = vim.treesitter.query.get("lean", "context")
      assert.is_not_nil(query, "no context query for lean")
      local innermost
      for id, node in query:iter_captures(root, bufnr, 0, -1) do
        local s, _, e = node:range()
        if query.captures[id] == "context" and s <= 7 and e >= 7 then
          if not innermost or s >= innermost then
            innermost = s
          end
        end
      end
      assert.are.equal(5, innermost, "row 7 sits inside `def norm`, which starts on row 5")
    end)

    -- Every other filetype in this handler gets nvim-treesitter's indent. Lean
    -- keeps lean.nvim's: it is written for the language, and the grammar's
    -- 23-line indent query stops answering inside a region it failed to parse.
    --
    -- Keeping the option string is not enough, which is why this asks for
    -- indents rather than comparing strings. lean.nvim's expression decides by
    -- reading the REGEX syntax groups under the cursor (is this inside a
    -- bracket, a comment, a declaration's arguments), and starting the
    -- treesitter highlighter switches regex syntax off. With it off every one
    -- of those questions answers "no": the line after an opening `[` came back
    -- at column 0 and the line after an indented comment at column 4.
    it("still indents the way lean.nvim does", function()
      open_lean({
        "def xs : List Nat := [", -- 0
        "", -- 1: continuing the list
        "]", -- 2
        "", -- 3
        "def f : Nat :=", -- 4
        "  -- copied from the paper", -- 5
        "", -- 6: the body, after its comment
      })
      assert.are.equal("v:lua.require('lean.indent').indentexpr()", vim.bo[bufnr].indentexpr)
      local function indent(lnum)
        return vim.api.nvim_buf_call(bufnr, function()
          return require("lean.indent").indentexpr(lnum)
        end)
      end
      assert.are.equal(2, indent(2), "the line after an opening bracket")
      assert.are.equal(2, indent(7), "the line after an indented comment")
    end)

    it("leaves a file the grammar cannot parse usable", function()
      local root = open_lean(BROKEN)
      assert.is_true(
        root:has_error(),
        "the grammar now parses `if` without `else` in a do block; pick another gap or drop this example"
      )
      assert.is_true(next(captures_at(0, 0)) ~= nil, "no highlighting on the first line")

      local ok, targets = pcall(require("config.ts_sections").targets, bufnr)
      assert.is_true(ok, "ts_sections raised: " .. tostring(targets))
      local ok_blocks, blocks = pcall(require("config.block_guides").blocks_for, bufnr)
      assert.is_true(ok_blocks, "block_guides raised: " .. tostring(blocks))
      local ok_rules, rules = pcall(require("config.decl_rules").rows_for, bufnr)
      assert.is_true(ok_rules, "decl_rules raised: " .. tostring(rules))
    end)

    -- config.decl_rules underlines the row above every named child of the tree
    -- root. When this grammar gives up on a file the root itself becomes an
    -- error node and its children are fragments of function bodies, so on a
    -- real 100-line program the rules landed inside `loop` and `main`. They
    -- are off for Lean altogether, clean files included: a rule that is only
    -- sometimes in the right place is worse than none.
    it("draws no declaration rules in a Lean buffer", function()
      open_lean(CLEAN)
      local decl_rules = require("config.decl_rules")
      assert.are.same({ 4, 9 }, decl_rules.rows_for(bufnr), "the sample has two rule-worthy rows")
      decl_rules.paint(bufnr)
      local ns = vim.api.nvim_get_namespaces().decl_rules
      assert.are.same({}, vim.api.nvim_buf_get_extmarks(bufnr, ns, 0, -1, {}))
    end)
  end)

  it("treats fga.mod (the module manifest) as an fga buffer", function()
    local repo = git_fixture.repo({
      commits = {
        { files = { ["fga.mod"] = "schema: '1.2'\ncontents:\n  - core.fga\n" } },
        message = "init",
      },
    })
    local canonical = vim.uv.fs_realpath(repo) or repo
    vim.fn.chdir(canonical)
    vim.cmd("edit " .. canonical .. "/fga.mod")
    local bufnr = vim.api.nvim_get_current_buf()
    assert.are.equal("fga", vim.bo[bufnr].filetype)
    wait.wait_for(function()
      return vim.treesitter.highlighter.active[bufnr] ~= nil
    end, 5000, "treesitter highlighter never attached to fga.mod")
    assert.is_false(vim.treesitter.get_parser(bufnr):parse(true)[1]:root():has_error())
    -- the `- file` entries indent under `contents:`
    vim.api.nvim_set_current_buf(bufnr)
    local indent = require("nvim-treesitter.indent").get_indent
    assert.are.equal(2, indent(3), "`- core.fga` sits under contents:")
    vim.api.nvim_buf_set_lines(bufnr, 3, 3, false, { "" })
    vim.treesitter.get_parser(bufnr):parse(true)
    assert.are.equal(2, indent(4), "a new entry line lands under contents:")
  end)
end)
