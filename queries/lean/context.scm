; nvim-treesitter-context: keep a declaration's first line visible while
; scrolled inside its body. tree-sitter-lean ships no context query, so this is
; the one Lean query file vendored here; the rest are installed from the pinned
; grammar tarball (see lua/plugins/treesitter.lua).
;
; `namespace` and `section` are deliberately absent: the grammar parses them as
; flat commands with no body (its README says why), so they never enclose the
; cursor.
[
  (def)
  (theorem)
  (abbrev)
  (instance)
  (structure)
  (inductive)
  (example)
] @context
