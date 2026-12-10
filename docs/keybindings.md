# Keybindings & Navigation Cheatsheet

A flat, searchable reference for this config plus the Neovim built-ins that
are easy to forget. Use `Ctrl-F` (or `/` inside Neovim) to jump to a section.

Leader = `<Space>` · Local leader = `\`

> **Jumping to a section:** put the cursor on a TOC entry and press `gd`
> (marksman LSP follows the markdown link), or just type `/## N` where `N`
> is the section number (e.g. `/## 13` → Telescope). `]]` / `[[` step
> between headings; `gg` returns to the top.

## Table of contents

1. [Forget-me-not: top 20](#1-forget-me-not-top-20)
2. [Discover keymaps live](#2-discover-keymaps-live)
3. [Moving inside a buffer](#3-moving-inside-a-buffer)
4. [Windows (splits)](#4-windows-splits)
5. [Buffers](#5-buffers)
6. [Tabs](#6-tabs)
7. [Marks & jumps](#7-marks--jumps)
8. [Search & replace](#8-search--replace)
9. [Editing](#9-editing)
10. [Visual mode & text objects](#10-visual-mode--text-objects)
11. [Registers (yank / paste)](#11-registers-yank--paste)
12. [Folds](#12-folds)
13. [Telescope (find)](#13-telescope-find)
14. [LSP](#14-lsp)
15. [Diagnostics](#15-diagnostics)
16. [Git: gitsigns hunks](#16-git-gitsigns-hunks)
17. [Git: review base](#17-git-review-base)
18. [Markdown / MDX](#18-markdown--mdx)
19. [Formatting](#19-formatting)
20. [Sticky context](#20-sticky-context)
21. [Reading density](#21-reading-density)
22. [Command-line tricks](#22-command-line-tricks)
23. [Sessions](#23-sessions)
24. [Known conflicts](#24-known-conflicts)
25. [Files changed outside nvim](#25-files-changed-outside-nvim)

---

## 1. Forget-me-not: top 20

| Keys              | Action                                                |
| ----------------- | ----------------------------------------------------- |
| `<Space><Space>`  | Files picker (changed-first ordering)                 |
| `<Space>ff`       | Find files                                            |
| `<Space>fg`       | Live grep (from project/git root)                     |
| `<Space>fG`       | Live grep in one folder (prompts, pre-filled)         |
| `<Space>fb`       | Buffer list                                           |
| `<Space>f/`       | Fuzzy find inside current buffer                      |
| `<Space>?`        | Telescope keymaps (searchable list of *everything*)   |
| `<Space>K`        | which-key popup (live, grouped)                       |
| `<Space>k?`       | Open *this* cheatsheet                                |
| `<Space>e`        | nvim-tree file tree (reveals current file)            |
| `<Space>E`        | Open netrw file tree in current window                |
| `gd`              | Go to definition (LSP)                                |
| `<C-t>`           | Back one `gd` hop (skips everything you read there)   |
| `K`               | Hover docs (LSP default)                              |
| `gK`              | Open the *real* docs for the thing under the cursor   |
| `]c` / `[c`       | Next / previous git hunk                              |
| `]d` / `[d`       | Next / previous diagnostic (Nvim 0.11 default)        |
| `]r` / `[r`       | Next / previous LSP reference in current buffer       |
| `<Space>gB`       | Pick a review base branch                             |
| `<Space>F`        | Format buffer (or selection)                          |
| `<C-w>` then `hjkl` | Move between split windows                          |
| `:q` / `:wq` / `ZZ` | Close / save+close / save+close                     |

---

## 2. Discover keymaps live

Use these when you forget anything else in this doc.

| Keys           | Action                                                        |
| -------------- | ------------------------------------------------------------- |
| `<Space>?`     | Telescope `keymaps`: fuzzy-searchable list of every binding  |
| `<Space>k?`    | Open `docs/keybindings.md` (this file) from anywhere          |
| `<Space>K`     | which-key global popup (browse by prefix)                     |
| `<Space>fc`    | Telescope `commands`: all `:Ex` commands                     |
| `<Space>fh`    | Telescope `help_tags`: fuzzy across `:help`                  |
| `:map`         | Raw list of every mapping (no filter)                         |
| `:verbose map <lhs>` | Show *where* a mapping was defined                      |
| `:WhichKey`    | which-key for current prefix                                  |

Inside which-key: just keep typing the prefix; pause and the menu appears.
`<BS>` goes back one level.

---

## 3. Moving inside a buffer

### Per-character

| Keys        | Action                                  |
| ----------- | --------------------------------------- |
| `h j k l`   | left / down / up / right                |
| `0`         | first column                            |
| `^`         | first non-blank                         |
| `$`         | end of line                             |
| `g_`        | last non-blank                          |

### Per-word

| Keys        | Action                                  |
| ----------- | --------------------------------------- |
| `w` / `W`   | next word start (small / WORD)          |
| `e` / `E`   | next word end                           |
| `b` / `B`   | previous word start                     |
| `ge` / `gE` | previous word end                       |

(`W/E/B` use whitespace-only boundaries, useful for paths, URLs.)

### Per-line / find-char

| Keys           | Action                                       |
| -------------- | -------------------------------------------- |
| `f{c}` / `F{c}`| jump to next/prev `{c}` on this line         |
| `t{c}` / `T{c}`| jump *before* next/prev `{c}` on this line   |
| `;` / `,`      | repeat last `fFtT` forward / backward        |

### Per-paragraph / section

| Keys      | Action                                  |
| --------- | --------------------------------------- |
| `{` / `}` | previous / next blank-line paragraph    |
| `[[` `]]` | previous / next section (treesitter)    |
| `%`       | matching bracket `(` `[` `{`            |

`[[` and `]]` are driven by the syntax tree in every buffer with a parser, so
they step between function definitions rather than between braces in column 1 —
see [section-motion.md](section-motion.md). They take a count, work as operator
motions (`d]]`), and push the jump list, so `<C-o>` comes back.

### Per-screen / per-file

| Keys              | Action                                  |
| ----------------- | --------------------------------------- |
| `<C-d>` / `<C-u>` | half-page down / up                     |
| `<C-f>` / `<C-b>` | full-page forward / back                |
| `<C-e>` / `<C-y>` | scroll view down / up by one line       |
| `H` / `M` / `L`   | top / middle / bottom of visible window |
| `zz` / `zt` / `zb`| recenter view (cursor middle/top/bot)   |
| `gg` / `G`        | first / last line                       |
| `{N}gg` / `:{N}`  | jump to line N                          |
| `%`               | (in normal) percent-of-file → see `:h N%` |

### Scrolloff

`scrolloff = 8` and `sidescrolloff = 8`: the cursor never reaches the
last 8 lines / columns. Adjust with `:set scrolloff=0` if you want.

---

## 4. Windows (splits)

All window commands start with `<C-w>` (Ctrl-W). `splitbelow` and
`splitright` are on, so new splits open below / to the right.

### Create

| Keys              | Action                       |
| ----------------- | ---------------------------- |
| `:split`  / `<C-w>s` | horizontal split          |
| `:vsplit` / `<C-w>v` | vertical split            |
| `:new`    / `<C-w>n` | new horizontal empty buf  |
| `:vnew`              | new vertical empty buf    |

### Move focus

| Keys             | Action                              |
| ---------------- | ----------------------------------- |
| `<C-w>h/j/k/l`   | move to left / down / up / right    |
| `<C-w>w`         | cycle to next window                |
| `<C-w>p`         | go to previous (last-focused)       |
| `<C-w>t` / `<C-w>b` | top-left / bottom-right window   |

### Move / resize

| Keys              | Action                                 |
| ----------------- | -------------------------------------- |
| `<C-w>H/J/K/L`    | move window to far left/bottom/top/right |
| `<C-w>r` / `<C-w>R` | rotate windows                       |
| `<C-w>x`          | swap with next                         |
| `<C-w>=`          | equalize sizes                         |
| `<C-w>_`          | maximize height                        |
| `<C-w>|`          | maximize width                         |
| `<C-w>+` / `<C-w>-` | grow / shrink height                 |
| `<C-w>>` / `<C-w><` | grow / shrink width                  |
| `<C-w>o`          | close all *other* windows (only-one)   |
| `<C-w>c` / `:close` | close current window                 |
| `<C-w>q` / `:q`   | quit window (last → quit Nvim)         |

### Terminal here (cmux)

| Keys        | Action                                               |
| ----------- | ---------------------------------------------------- |
| `<Space>tt` | new cmux terminal **tab** in Neovim's pane           |
| `<Space>tv` | new cmux terminal **split to the right** (`:vsplit`) |
| `<Space>th` | new cmux terminal **split below** (`:split`)         |

The terminal starts in the current buffer's folder and takes focus. These are
cmux tabs and splits of the surrounding terminal, not Neovim windows, so
`<C-w>` does not reach them. A buffer with no file behind it (unnamed, `help`,
a `fugitive://` view) opens in Neovim's cwd instead, and an unsaved file in a
folder that doesn't exist yet opens in the nearest folder that does. In
nvim-tree the same keys open in the folder under the cursor, or a file's
parent (§5). Outside cmux they warn once and do nothing.

---

## 5. Buffers

`clipboard=unnamedplus`: yanks go to the system clipboard automatically.

| Keys / cmd                     | Action                                |
| ------------------------------ | ------------------------------------- |
| `<Space>fb`                    | Telescope buffer list                 |
| `:bn` / `:bp`                  | next / previous buffer                |
| `:b {n}` or `:b name<Tab>`     | jump to buffer by number / fuzzy name |
| `<C-^>` (`<C-6>`)              | swap with alternate (last) buffer     |
| `:bd`                          | close (delete) current buffer         |
| `:bd!`                         | force close, discard changes          |
| `<Space>bd`                    | close current buffer, keep the window |
| `<Space>bo`                    | close other buffers (unsaved kept)    |
| `<Space>bad`                   | close all saved buffers               |
| `:bufdo {cmd}`                 | run cmd in every loaded buffer        |
| `:ls`                          | list buffers                          |

Tip: `<Space>fb` is faster than `:ls` and lets you `<C-d>` in insert mode to
delete the buffer under the cursor. A legend floats under the picker decoding
the indicator column: `+` modified, `%` current window, `#` alternate
(`<C-^>`), `a` active, `h` hidden, `=` read-only. (Unlike `:ls`, the picker
never shows `-`/`u`/`x`/`R`/`F`: telescope doesn't render those.)

`<Space>e` opens nvim-tree and reveals the current file, expanding the whole
ancestry from the project root down to it (and tracking the focused buffer as
you switch). Press `<Space>e` again to close it. Inside the tree: `<CR>` opens
a file / toggles a folder, `a` creates a file (type `foo/bar.lua` to make the
intermediate dirs too; trailing `/` makes a directory), `d` deletes, `r`
renames, `H` toggles dotfiles, `I` toggles gitignored files, `C` shows only
files with git changes and the folders holding them (press again for the full
tree; see [nvim-tree-git.md](nvim-tree-git.md)), `g?` shows all mappings. `<Space>mp` on a markdown node previews it in a cmux markdown panel
without opening the file first (§18); on a folder or any other filetype it says
so and does nothing. `<Space>tt` / `tv` / `th` open a cmux terminal tab / split
right / split below in the folder under the cursor, or in a file's parent
folder (§4).

Opening an **image** from the tree (`<CR>`, `o`, `<C-v>`, `<Tab>` or any other
open key, on a png, jpg, gif, webp, heic, …) shows it in a cmux pane beside the
editor instead of reading its bytes into a buffer. If a pane is already open
next to Neovim (a terminal, an agent, a preview), the image opens as a tab
there, in the biggest one if there are several. Only when Neovim is alone does
it split a new pane off to the right. The cursor stays in the tree, which stays
open, so you can keep walking it: each image opens as a tab of that same pane,
and opening one again replaces its tab rather than adding a second. Closing the
pane's last tab closes the pane; the next image looks for a pane again. SVG is
not on the list (it is text you may want to
edit), so it opens as text; `s` shows it in the system viewer. Outside cmux,
images go to the system viewer too. The code lives in
`lua/config/image_preview.lua`.

`<Space>E` opens netrw (`:Explore`) in the current window using the tree
listing style (`g:netrw_liststyle = 3`) with the banner hidden. The previous
buffer stays loaded. `<C-^>` or `:b#` returns to it. Inside netrw: `<CR>` on
a folder expands/collapses it in place, `<CR>` on a file opens it, `-` goes
up, `D` deletes, `R` renames, `%` creates a file, `d` makes a directory.

---

## 6. Tabs

Tabs in Vim are *layout pages*, not browser tabs. Use sparingly.

| Cmd                | Action                       |
| ------------------ | ---------------------------- |
| `:tabnew {file}`   | new tab                      |
| `:tabclose`        | close current tab            |
| `:tabonly`         | close all other tabs         |
| `gt` / `gT`        | next / previous tab          |
| `{N}gt`            | jump to tab N                |
| `:tabs`            | list tabs                    |

---

## 7. Marks & jumps

### Marks

| Keys           | Action                                              |
| -------------- | --------------------------------------------------- |
| `m{a-z}`       | set buffer-local mark `a` to `z`                       |
| `m{A-Z}`       | set global mark (persists across files / restarts)  |
| `` `{mark} ``  | jump to mark (exact row+col)                        |
| `'{mark}`      | jump to start of mark's line                        |
| `:marks`       | list all marks                                      |
| `:delmarks a b`| delete specific marks                               |

Useful auto-marks: `` `. `` = last edit, `` `^ `` = last insert, `` `[ `` /
`` `] `` = start/end of last change or yank.

### Jump list (file-position history)

| Keys     | Action                                  |
| -------- | --------------------------------------- |
| `<C-o>`  | jump *back* in jumplist                 |
| `<C-i>`  | jump *forward* (same as `<Tab>`)        |
| `:jumps` | list                                    |

### Definition stack (`gd` history)

There are **two** back-histories and they answer different questions. The
jumplist above records *every* far motion — each `/`, `}`, `G` — so after `gd`
into a definition, reading around inside it means `<C-o>` walks you back out
through everything you read. The definition stack records only the hops
themselves.

| Keys        | Action                                                     |
| ----------- | ---------------------------------------------------------- |
| `<C-t>`     | pop one hop — straight back to where you pressed `gd`      |
| `3<C-t>`    | unwind three hops at once                                  |
| `<Space>j`  | picker over the whole chain: `<CR>` pops to a level, `<C-x>` drops a frame |
| `:tags`     | list                                                       |

`gd`, `grr`, `gri`, `grt`, `grc`/`grC` and Python's `gD` all push a frame, so
`<C-t>` means the same thing after any of them. Nothing else does — file pickers and the tree stay
jumplist-only, deliberately, so the stack stays coarse. See
[navigation-stack.md](navigation-stack.md).

### Change list

| Keys   | Action                            |
| ------ | --------------------------------- |
| `g;`   | older change                      |
| `g,`   | newer change                      |

---

## 8. Search & replace

`ignorecase` + `smartcase`: lowercase pattern = case-insensitive; any
uppercase = case-sensitive. `incsearch` + `hlsearch` are on.

### Search

| Keys             | Action                                       |
| ---------------- | -------------------------------------------- |
| `/pattern`       | search forward                               |
| `?pattern`       | search backward                              |
| `n` / `N`        | next / previous match                        |
| `*` / `#`        | search word under cursor forward / backward  |
| `g*` / `g#`      | …without word boundaries                     |
| `:noh`           | clear current highlight                      |
| `<Esc>`          | clear search highlight + pattern (normal mode) |
| `<Space>fs`      | Telescope grep-string of word under cursor   |
| `<Space>fg`      | Telescope live grep across project           |
| `<Space>fG`      | Telescope live grep in one folder            |
| `<Space>f/`      | Fuzzy find within current buffer             |

### Replace

| Cmd                          | Action                                       |
| ---------------------------- | -------------------------------------------- |
| `:s/old/new/`                | replace first on current line                |
| `:s/old/new/g`               | replace all on current line                  |
| `:%s/old/new/g`              | replace all in buffer                        |
| `:%s/old/new/gc`             | …with confirm                                |
| `:%s/\<word\>/new/g`         | whole-word only                              |
| `:'<,'>s/old/new/g`          | in visual selection                          |
| `:cdo s/old/new/g | update`  | replace across quickfix entries              |
| `:argdo %s/old/new/ge | up`  | replace across `:args` files                 |
| `*` then `cgn`               | change the next match of the word under the cursor; `.` repeats it, `n` skips one |

`cgn` + `.` is the no-plugin way to rename a handful of occurrences one at a
time; §9 has multiple cursors for when you want to see and edit them all at
once.

---

## 9. Editing

`smartindent` is on; indent = 2 spaces; tabs become spaces.

### Entering insert

| Keys        | Action                                |
| ----------- | ------------------------------------- |
| `i` / `a`   | insert before / after cursor          |
| `I` / `A`   | insert at line start (non-blank) / end|
| `o` / `O`   | new line below / above                |
| `s` / `S`   | delete char / line then insert        |
| `c{motion}` | change over motion (e.g. `ciw`, `c$`) |
| `C`         | change to end of line                 |
| `R`         | replace mode                          |
| `gi`        | insert at last insert position        |

### Deleting

| Keys       | Action                            |
| ---------- | --------------------------------- |
| `x` / `X`  | delete char under / before cursor |
| `d{motion}`| delete over motion                |
| `dd`       | delete line                       |
| `D`        | delete to end of line             |

### Misc

| Keys          | Action                                            |
| ------------- | ------------------------------------------------- |
| `u` / `<C-r>` | undo / redo                                       |
| `.`           | repeat last change                                |
| `J`           | join line below into current                      |
| `gJ`          | join without inserting a space                    |
| `~`           | toggle case of char under cursor                  |
| `g~{motion}`  | toggle case over motion                           |
| `gu` / `gU`   | lowercase / uppercase over motion                 |
| `>>` / `<<`   | indent / dedent line                              |
| `==`          | re-indent line                                    |
| `gq{motion}`  | reformat (formatexpr → conform; comment-only ranges → Neovim's own) |
| `gqc`         | reflow the comment block under the cursor         |
| `gcc` / `gc{motion}` | toggle line comments (builtin)             |
| `<Space>F`    | format buffer or visual selection (conform)       |

In insert mode: `<C-w>` deletes last word, `<C-u>` deletes to start of line,
`<C-h>` is backspace, `<C-o>` runs one normal-mode command then returns.

`<CR>` inside a comment continues it with the same leader, in every code
filetype. On the empty leader it just inserted (`// `), `<CR>` ends the comment
instead and leaves a code line at that indent; a bare `//` you typed keeps
going, since that is Go's paragraph separator, and the next line gets a fresh
`// `. `o` / `O` never add a leader. Comments wrap as you type only where the
project's editorconfig sets `max_line_length`. See [comments.md](comments.md).

### Surround (mini.surround)

`mini.surround` adds / changes / removes the brackets, quotes, or tags *around*
a text object. All maps share the `gs` prefix so they don't shadow the built-in
`s` (substitute) or any single-key motion.

| Keys          | Action                                            |
| ------------- | ------------------------------------------------- |
| `gsa` (n / x) | add surround around a motion / selection          |
| `gsd`         | delete the surrounding pair                       |
| `gsr`         | replace the surrounding pair                      |
| `gsf` / `gsF` | find next / previous surround                     |
| `gsh`         | highlight the surrounding pair                    |
| `gsn`         | update the `n_lines` search range                 |

### Multiple cursors (multicursor.nvim)

Put a cursor on every occurrence of a symbol (or straight down a column), then
use Vim normally — `ciwNewName<Esc>`, `A;<Esc>`, `~`, a macro — and every cursor
does the same thing. `<Esc>` collapses back to one cursor.

| Keys                  | Action                                           |
| --------------------- | ------------------------------------------------ |
| `<C-n>` (n / x)       | add cursor at next match of word / selection     |
| `<Space>cN` (n / x)   | add cursor at *previous* match                   |
| `<Space>cs` / `<Space>cS` | skip this match forward / backward           |
| `<S-Down>` / `<S-Up>` (n / x) | add cursor on the line below / above      |
| `<Space>cA` (n / x)   | add a cursor at **every** match in the buffer    |
| `<Space>ca{motion}`   | one cursor per line over a motion (`<Space>caip`) |
| `<Space>cr`           | restore cursors you just cleared                 |

While more than one cursor exists, these extra maps apply (they are
buffer-local and disappear the moment you collapse back to one):

| Keys              | Action                                               |
| ----------------- | ---------------------------------------------------- |
| `<Esc>`           | collapse back to a single cursor                     |
| `<Left>` / `<Right>` | make the previous / next cursor the main one      |
| `<Space>cx`       | delete the cursor under the main one                  |

Two things that surprise people:

- **`<S-Up>` is not an undo for `<S-Down>`.** Each press clones a cursor where
  the main one stands and then moves the main one along; reversing direction
  drops a clone and walks the main cursor back onto an existing one, so the
  stack keeps its size. To actually remove a cursor, use `<Space>cx`.
- **Cursors survive until you collapse them.** If they vanish by accident,
  `<Space>cr` brings them back.
- **Brackets and quotes do not auto-close while cursors are alive.** Typing `(`
  `[` `{` `"` `'` or `` ` `` inserts that one character at every cursor; you
  type the closing half yourself. mini.pairs supplies its closing half through
  a mapping that moves the cursor, which breaks the mechanism multicursor uses
  to replay an insert (the `.` register) as soon as you press Enter inside the
  pair — the brackets would go missing at every cursor but the main one. The
  auto-pairing comes straight back when you collapse to one cursor.

For a one-off rename with no plugin involved, `*` then `cgn` and `.` (§8) is
often faster than setting up cursors at all.

---

## 10. Visual mode & text objects

### Enter visual

| Keys      | Action                  |
| --------- | ----------------------- |
| `v`       | char-wise               |
| `V`       | line-wise               |
| `<C-v>`   | block-wise              |
| `gv`      | re-select last visual   |

### Operations on selection

| Keys     | Action                                     |
| -------- | ------------------------------------------ |
| `d` / `x`| delete                                     |
| `y`      | yank                                       |
| `c`      | change                                     |
| `>` / `<`| indent / dedent                            |
| `=`      | re-indent                                  |
| `u` / `U`| lowercase / uppercase                      |
| `~`      | toggle case                                |
| `o`      | move to other end of selection             |
| `:`      | run an Ex command on the selection         |

### Text objects (use after `d`, `c`, `y`, `v`)

`i` = inner (no surrounding chars), `a` = around (with chars).

| Object | Examples                                  |
| ------ | ----------------------------------------- |
| `iw` / `aw` | word                                 |
| `iW` / `aW` | WORD (whitespace-delimited)          |
| `is` / `as` | sentence                             |
| `ip` / `ap` | paragraph                            |
| `i"` / `a"` | inside / around double quotes        |
| `i'` `a'` `` i` `` `` a` `` | quotes / backticks   |
| `i(` `i)` `ib` | inside parentheses                |
| `i{` `i}` `iB` | inside braces                     |
| `i[` `i]`      | inside brackets                   |
| `it` / `at`    | inside / around xml/html tag      |

### Block-wise tricks (`<C-v>`)

- `<C-v>` then `j` to select column → `I{text}<Esc>` inserts on every line.
- `<C-v>` → `$A{text}<Esc>` appends at end of every selected line.
- `<C-v>` then `c` to replace, `<Esc>` propagates the change.

---

## 11. Registers (yank / paste)

`clipboard=unnamedplus` means default yank/paste uses `+` (system).

| Keys             | Action                                        |
| ---------------- | --------------------------------------------- |
| `y{motion}` `yy` | yank                                          |
| `p` / `P`        | paste after / before cursor                   |
| `"{r}y` / `"{r}p`| use register `r`                              |
| `"0p`            | paste from yank register (not from delete)    |
| `"+y` / `"+p`    | system clipboard explicitly                   |
| `"*y` / `"*p`    | primary selection (X11)                       |
| `"_d`            | "black hole" delete: does not pollute reg    |
| `:reg` / `:reg a`| list registers / show register `a`            |
| (insert) `<C-r>{r}` | paste register `r` while in insert mode    |
| `<Space>yl`      | yank `path:line` reference for the cursor line |
| (visual) `<Space>yl` | yank `path:line-line` for the selection    |

OSC52: in containers / SSH sessions the config installs an OSC52 clipboard
provider so `"+y` works through your terminal.

`<Space>yl` copies a reference you can paste into a chat, a commit message or
an AI prompt: the path is relative to the project root (the *superproject*
root when the file is in a submodule, so `child/a.lua:42` says which one), and
a multi-line visual selection becomes `a.lua:10-20`.

---

## 12. Folds

Treesitter-driven folds (`foldmethod=expr`, `foldexpr=v:lua.vim.treesitter.foldexpr()`).
File opens fully unfolded (`foldlevelstart=99`). `foldcolumn=1` shows fold markers.

| Keys      | Action                                  |
| --------- | --------------------------------------- |
| `za`      | toggle fold under cursor                |
| `zA`      | toggle fold recursively                 |
| `zo` / `zc` | open / close fold                     |
| `zO` / `zC` | open / close recursively              |
| `zR` / `zM` | open all / close all                  |
| `zj` / `zk` | jump to next / previous fold start    |

---

## 13. Telescope (find)

All under `<Space>f` (group: "find").

| Keys           | Action                                          |
| -------------- | ----------------------------------------------- |
| `<Space><Space>` | Smart files picker (changed-first ordering)   |
| `<Space>ff`    | Find files (respects `.gitignore`)              |
| `<Space>fi`    | Find files *including* gitignored / hidden      |
| `<Space>fg`    | Live grep (from project/git root)               |
| `<Space>fG`    | Live grep in one folder (see below)             |
| `<Space>fs`    | Grep word under cursor (from project/git root)  |
| `<Space>fb`    | Buffers                                         |
| `<Space>fr`    | Recent files (`oldfiles`)                       |
| `<Space>fR`    | Resume last picker                              |
| `<Space>fh`    | Help tags                                       |
| `<Space>fd`    | Diagnostics across project                      |
| `<Space>fo`    | Document symbols (LSP)                          |
| `<Space>fS`    | Workspace symbols (LSP)                         |
| `<Space>?`     | Keymaps                                         |
| `<Space>fc`    | Commands                                        |
| `<Space>f/`    | Fuzzy find inside current buffer                |

### Grep in one folder (`<Space>fG`)

`<Space>fg` always searches the whole project. `<Space>fG` is the same picker
narrowed to one directory: it asks for the folder first, pre-filled with

- the node under the cursor when pressed **in nvim-tree** (a file node seeds its
  parent folder), or
- the current buffer's own folder anywhere else (the cwd for an unnamed buffer).

So the common case is one `<CR>`. The path is editable: backspace a component to
widen, `<Tab>` completes directories, or type somewhere else entirely (`~` and
`$VAR` expand, relative paths resolve against the cwd). The picker title carries
the scope — `Live Grep (lua/util)` — so a scoped search never looks like a
project-wide one that found nothing. Hidden files are searched and `.git` pruned,
exactly as in `<Space>fg`.

### Inside the picker (insert mode)

| Keys           | Action                              |
| -------------- | ----------------------------------- |
| `<C-j>` / `<C-k>` | next / previous selection        |
| `<C-n>` / `<C-p>` | next / previous **history**      |
| `<C-u>` / `<C-d>` | scroll preview up / down         |
| `<C-/>`           | show available picker mappings   |
| `<Tab>` / `<S-Tab>` | toggle multi-select            |
| `<C-q>`           | send selection to quickfix       |
| `<CR>`            | open in current window           |
| `<C-x>` / `<C-v>` / `<C-t>` | open in split / vsplit / tab |
| `<Esc>`           | close picker (single-press)      |

---

## 14. LSP

Buffer-local: these only exist in buffers with an attached LSP client.

| Keys         | Action                                                  |
| ------------ | ------------------------------------------------------- |
| `gd`         | go to definition (ts_ls: source via `_typescript.goToSourceDefinition`) |
| `<C-t>`      | back one hop; `<Space>j` picks a level out of the whole chain |
| `gD`         | **Python only:** go to **declaration**, the `.pyi` stub (elsewhere Vim's own `gD`) |
| `grr`        | references (always opens quickfix; pushes one definition-stack frame when pressed) |
| `gri`        | implementations: overrides, subclasses, Protocol implementers |
| `grc` / `grC`| **callers** / **callees** of the function under the cursor (where the server supports call hierarchy) |
| `grt`        | type definition                                         |
| `grn`        | rename symbol (Nvim 0.11 default)                       |
| `gra`        | code action (Nvim 0.11 default)                         |
| `K`          | hover docs; in C/C++/Python adds a DevDocs excerpt when the server has none |
| `<C-s>` (insert) | signature help (Nvim 0.11 default)                  |
| `]r` / `[r`  | next / previous LSP **reference** in this buffer        |
| `]d` / `[d`  | next / previous **diagnostic** (Nvim 0.11 default)      |
| `<C-w>d`     | show diagnostic float (Nvim 0.11 default)               |
| `<Space>uh`  | Toggle inlay hints (off; only when server supports them)|
| `<Space>lr`  | restart the LSP client(s) on this buffer (also re-resolves ts_ls's TypeScript from this package) |
| `<Space>ld`  | **Python only:** per-project pyright rule severities (`:PyrightRules`) |

Python has its own page on how these keys find the right implementation, which
interpreter the server uses, and what to check when a jump looks wrong:
[python-navigation.md](python-navigation.md).

`<Space>ld` opens a picker over the pyright rules (basedpyright is the server)
firing in this project and cycles each one's severity for that project alone,
live — the answer to a Pydantic-style codebase whose annotations are not
followed by the letter. See [python-diagnostics.md](python-diagnostics.md).
A project whose own pyright config sets no `typeCheckingMode` runs basedpyright
in its much louder "recommended" mode; you are warned once, and `:PythonQuiet`
holds it at "standard" with a git-excluded `pyrightconfig.json`.

Global (not buffer-local):

| Keys         | Action                                                  |
| ------------ | ------------------------------------------------------- |
| `<Space>lR`  | restart **every** LSP server and re-attach every open buffer (`:LspRestartAll`) |
| `<Space>ll`  | picker over active LSP clients (`:LspList`)              |
| `<Space>lk`  | stop LSP servers left serving no buffer (`:LspReapIdle`) |
| `gK`         | **documentation** for the symbol / import under the cursor |
| `<Space>kd`  | picker over this project's declared dependencies         |

`<Space>lR` is the blunt one, for when the servers are wedged and `<Space>lr` is
not enough. It reaches two things the per-buffer restart cannot. A superproject
runs one client per root, so `<Space>lr` fixes the file you are standing in and
leaves every sibling package answering from state it read before the branch
switch. And a buffer whose server *died* has no client left to walk back from —
`<Space>lr` says "no LSP clients on this buffer" and the picker cannot see it
either — so reopening the file used to be the only way back. `<Space>lR` takes
its list from the open **file buffers** instead: every one of them is re-read
from disk, every client is stopped, and every buffer is re-attached, with the
buffer you are in resolved last so ts_ls picks up the TypeScript *this* package
pins. It is global, not buffer-local, precisely because the buffer that needs it
most is the one with nothing attached.

`gK` is the docs counterpart to `K`: where `K` shows the hover blurb, `gK` opens
the actual documentation. It asks the running server first — gopls hands back a
version-pinned, symbol-anchored `pkg.go.dev` link, and rust-analyzer resolves
re-exports to the crate that really defines the symbol — then falls back to the
language adapter, and finally to a web search so the key is never a no-op.

`K` in C, C++ and Python fills the gap `gK` would otherwise be needed for. clangd
hovers libc and libc++ with a signature and nothing else (the macOS SDK headers
have no doc comments), and a Python server can do the same for builtins written
in C (basedpyright bundles docstrings for most of them; plain pyright has none).
When the server's hover has no documentation, `K` appends
a short excerpt from an offline DevDocs bundle: cppreference for `realloc` and
`std::vector::push_back`, the POSIX/Linux man pages for `read` or `tcsetattr`,
the Python library reference for `len`. A hover that already carries docs, and
any symbol your project declares, is left exactly as the server sent it.

Bundles are downloaded once and never on a keypress. Until one is installed,
the float says which to get:

| Command                   | Installs                                            |
| ------------------------- | --------------------------------------------------- |
| `:DocsInstall c cpp`      | cppreference, C and C++ (5 MB + 45 MB)              |
| `:DocsInstall man`        | Linux man-pages + POSIX spec pages (143 MB)         |
| `:DocsInstall python~3.12`| the Python library reference for that version (~20 MB) |
| `:DocsInstall`            | lists what is installed                             |

Re-running an install refreshes the bundle. With a bundle installed, `gK` on a
symbol it covers opens the exact hosted page (cppreference, man7.org,
docs.python.org) instead of falling back to a web search.

Where a language has a good offline docs command (`go doc`, `pydoc`, `man 3`)
the docs open in a **two-pane reader** instead of the browser — a symbol outline
beside the page — and `o` still gets you the web page. Neovim's own API skips
all of it and goes to `:help`. **Both keys** honor this: picking a Go module
from `<Space>kd` opens the same reader as `gK`.

### The docs reader

The whole package is rendered at once (`go doc -all`, `pydoc <module>`, the man
page), so every type, method and constant is already in the buffer. Picking a
symbol in the outline scrolls to it rather than running another command, and `/`
searches the entire package.

Press `?` in either pane for these keys without leaving the reader; the section
for the pane you are in is marked. `?`, `q` or `<Esc>` dismisses it.

| Keys      | In the outline pane (left)                    |
| --------- | --------------------------------------------- |
| `j` / `k` | move — the content pane follows as you go      |
| `<CR>`    | same, then jump the cursor into the content    |
| `f`       | fuzzy-filter the outline (`clientdo` → `Client.Do`) |
| `<Esc>`   | clear the filter                               |

| Keys              | In the content pane (right)                     |
| ----------------- | ----------------------------------------------- |
| `/`, `n`, `<C-d>` | ordinary search and scroll, over the whole package |
| `<CR>`            | follow the name under the cursor                 |
| `gd`              | open the **real source**, closing the reader      |
| `<C-o>` / `<C-t>` | back; `<C-i>` forward                            |
| `o`               | the hosted page, in the cmux browser pane        |

| Keys | In either pane           |
| ---- | ------------------------ |
| `?`  | the key panel            |
| `q`  | close both panes         |

`<CR>` resolves cheapest-first: a name already on this page just scrolls there,
a qualified name into another package renders that package and pushes history
(`url.Values` in `net/http` → `net/url`), and anything else says so rather than
guessing. `gd` opens the declaration in the window you came from and **closes
the reader** — GOROOT or `GOMODCACHE` for Go, so the file lands read-only with
gopls attached and its own `gd`/`gr`/`K` take over from there. A `gd` that finds
nothing leaves the reader up, since it cost you nothing. Man pages have no
source to jump to and say so.

The panes take a vertical split beside your code. Below ~157 columns there isn't
room for all three, so the reader opens in its own tab instead.

**Not implemented:** searching symbols across *all* your dependencies at once
("find `Marshal` anywhere in this project's modules"). `f` filters the package
you are currently reading, and nothing here builds a cross-dependency symbol
index — that needs a different mechanism than rendering one page at a time.

Pages opened from the picker are pinned to the version your manifest declares
(`pkg.go.dev/…@v1.3.0`, `docs.rs/serde/1.0/serde/`) rather than to latest. That
version is read straight from `go.mod` / `Cargo.toml` — no lockfile is parsed
and nothing is resolved, so a manifest stating a range still yields a range,
which docs.rs accepts.

Web pages open in a **cmux browser pane** beside Neovim rather than raising the
system browser. Repeated lookups re-navigate the same pane. `gx` and anything
else that opens a URL go the same way (see `lua/config/open_url.lua`); outside
cmux it degrades to `vim.ui.open`.

In the `<Space>ll` picker: `j`/`k` move, `<CR>` restarts the client under the
cursor (re-attaching its buffers), `<C-k>` stops it after a confirm, `<esc>`
closes. `<C-k>` rather than bare `k` because the picker opens in normal mode,
where `k` moves the selection. It's the surgical counterpart to `<Space>lk`, and
the only way to restart a client rooted somewhere other than the current buffer
(`<Space>lr` only reaches this buffer's clients).

Statusline shows `⇄N` when the cursor is on a symbol with `N` references in
the current buffer. In a Python buffer it also names the interpreter the type
server runs, ` py:.venv ` or ` py:PATH ` (see
[python-navigation.md](python-navigation.md#interpreter)).

Neovim never reaps LSP clients: close every buffer of a repo and its server keeps
running (~0.7 GiB and 3 node processes for a warm ts_ls). `<Space>lk` reclaims
them on demand, and `<Space>bad` / `<Space>bo` sweep automatically since they
close buffers wholesale anyway. The sweep is deliberately manual — see
[lsp-typescript-version.md](lsp-typescript-version.md).

Inlay hints are off by default; `<Space>uh` toggles them per buffer and is only
mapped when the attached server advertises `textDocument/inlayHint`.

### Lean (`\` is the local leader)

Buffer-local to Lean files, from lean.nvim. `\` then a pause lists them all in
which-key under `+lean`. See [lean.md](lean.md).

| Key | Mode | Action |
| --- | ---- | ------ |
| `\i` | n | toggle the goal view (closed by default) |
| `\r` | n | restart the server's state for this file; rebuilds stale imports |
| `\<Tab>` | n | jump into the goal view |
| `\\` | n | show how to type the unicode character under the cursor |
| `\to`, `\lam`, … | i | unicode abbreviations: `→`, `λ`, … |
| `K` | n | the plugin's interactive hover |

### Servers configured

ts_ls, basedpyright, gopls, rust_analyzer, clangd, zls, leanls, lua_ls, bashls,
jsonls, yamlls, taplo, terraformls, html, cssls, graphql, marksman, tilt_ls,
mdx_analyzer, biome, oxlint. Each attaches only on its `filetypes`. ruff and
dprint attach through mason-lspconfig's `automatic_enable`, which is on for
every installed server except pyright.

### Useful commands

| Cmd                | Purpose                                |
| ------------------ | -------------------------------------- |
| `:LspInfo`         | which clients are attached & their state |
| `:LspLog`          | tail the LSP log                       |
| `:LspRestart`      | restart attached clients               |
| `:LspReapIdle`     | stop clients with no attached buffers  |
| `:LspList`         | pick a client to stop or restart       |
| `:LspRestartAll`   | stop every client, re-attach every buffer |
| `:PythonQuiet`     | hold basedpyright at "standard" in a project whose config makes it louder |
| `:Mason`           | manage server binaries                 |
| `:checkhealth lsp` | diagnose attach problems               |

---

## 15. Diagnostics

| Keys          | Action                                  |
| ------------- | --------------------------------------- |
| `]d` / `[d`   | next / previous diagnostic              |
| `<C-w>d`      | show diagnostic float at cursor          |
| `<Space>fd`   | Telescope: all diagnostics              |
| `:diagnostic` | core API; see also `vim.diagnostic.*`    |

Gutter signs are themed nerd-font glyphs keyed by severity (error / warn / info
/ hint), with the highest severity winning a shared line. Inline virtual text
stays off on purpose: the full message surfaces in a float when the cursor
rests on a diagnostic (after `updatetime`), keeping the UI quiet.

---

## 16. Git: gitsigns hunks

Active on every loaded buffer. Word-level inline diff is rendered with
background highlights (no sign column: `signcolumn=false`).

| Keys         | Action                                       |
| ------------ | -------------------------------------------- |
| `]c` / `[c`  | next / previous hunk                         |
| `<Space>hp`  | preview hunk (popup)                         |
| `<Space>hi`  | preview hunk **inline**                      |
| `<Space>hs`  | stage hunk                                   |
| `<Space>hr`  | reset hunk                                   |
| `<Space>hb`  | full blame for current line                  |
| `<Space>hB`  | toggle the always-on line blame virtual text |
| `<Space>hd`  | diff against index                           |
| `<Space>ht`  | toggle deleted-lines display                 |
| `<Space>gR`  | refresh git hunks & status (manual)          |

Blame names whoever wrote the line, not whoever last touched the file. It follows
lines back through moves and copies (`-C -C`), so code lifted out of one file into
another keeps its original author instead of being credited to the extraction. And
it answers from the file's own history even when a review base is set (see below):
a line you committed on your branch is named by its real commit, not reported as
uncommitted, and never attributed to a ref belonging to another repo.

All git displays auto-refresh when nvim regains focus (so an external
commit/stage shows up on return): gitsigns hunks, the statusline branch/base
and hunk counts, and the file-tree's git decorations. `<Space>gR` forces the
same refresh for terminals that don't forward focus events.

A commit or a stage moves `.git/index`, which is what most of those displays
watch. A bare **working-tree** write does not — see
[section 25](#25-files-changed-outside-nvim) for what covers that case.

Statusline: ` +A ~C -D ↑above ↓below ` summary.

---

## 17. Git: review base

Per-repo "review base" ref: gitsigns diffs against it (instead of HEAD), and
the smart files picker surfaces files changed since it.

| Keys         | Action                                              |
| ------------ | --------------------------------------------------- |
| `<Space>gB`  | pick a base branch (auto-opens Telescope files)     |
| `<Space>gX`  | clear the review base                               |

Stored per repo on disk; auto-applies on buffer attach — to buffers in **that**
repo only. A superproject's base never follows you into a submodule (or any other
repo), which each keep their own base, or none. The base drives the diff — hunks,
signs, `<Space>hd` — but not blame.

### Git pickers (Telescope)

Telescope-backed git pickers (also under `<Space>g`):

| Keys         | Action                                              |
| ------------ | --------------------------------------------------- |
| `<Space>gc`  | Git commits (repo log)                              |
| `<Space>gC`  | Git commits for the current file                    |
| `<Space>gt`  | Git status (changed files)                          |
| `<Space>gv`  | Diff changed files vs the review base               |

### Review comments for an agent

Annotate lines while reading a change, then hand the whole batch to a coding
agent in one paste. The queue lives in memory and dies with the session.

| Keys | Action |
| --- | --- |
| `<Space>ac` | Comment on the cursor line, or the visual selection's span |
| `<Space>al` | List queued comments — jump to one, edit it, drop it, or clear them all |
| `<Space>as` | Copy the batch to the clipboard |
| `<Space>ax` | Discard the batch (asks first) |

Each comment is written as `@path/to/file.lua#L39-41` followed by your text —
the spelling Claude Code's own at-mention produces, so a pasted batch resolves
as real file mentions rather than prose. Line numbers follow the code: edit
above a queued comment and its range moves with the lines it named.

The clipboard is the destination on purpose. An earlier version typed the batch
straight into a sibling terminal pane, which could deliver a review into the
wrong session — and injected text lands wherever focus is over there, so a
permission prompt would swallow it. Pasting costs one keystroke and always
lands where you are looking. In Claude Code, a mod shows the count above the
prompt and `/nvim-review` pulls the batch into the draft instead.
`:ClaudeModInstall` installs that mod into the current project and
`:ClaudeModUninstall` removes it (see `docs/agent-review-comments.md`).

---

## 18. Markdown / MDX

Active in `markdown` and `mdx` buffers. Prose is never auto-hard-wrapped
(`formatoptions` has `t` removed), and long lines scroll horizontally rather than
soft-wrapping. The gutter shows section / paragraph numbers (see below).

Spellcheck is on by default in these buffers (`spelllang=en`, `spelloptions=camel`
so CamelCase identifiers split into checkable words). Move between misspellings
with `]s` / `[s`, and `z=` lists suggestions for the word under the cursor.

| Keys         | Action                                                  |
| ------------ | ------------------------------------------------------- |
| `gq{motion}` | reflow one motion's worth (via `formatexpr`)            |
| `<Space>F`   | run conform's markdown formatter                        |
| `<Space>mp`  | preview in a cmux markdown panel (also from nvim-tree)  |
| `gd`         | follow wiki/standard link under cursor (else LSP definition) |

`<Space>mp` hands the file to a **cmux markdown panel**: a surface of the
terminal Neovim itself runs inside, which renders markdown with real formatting
and re-renders it whenever the file changes on disk. None of it is Neovim — no
split, no terminal buffer, no window to `<C-w>` into — so the panel scrolls on
its own and never follows your cursor.

It works from the buffer and **from nvim-tree**, on the node under the cursor, so
you can read a file without opening it first; a directory or a non-markdown node
says so instead. The toggle is keyed on the file's path rather than on a buffer,
so a preview opened from the tree closes from the buffer and the other way
around.

Previews stack as **tabs in one pane**, not as new splits. The first one takes a
pane beside your editor; every later file becomes another tab in that same pane.
Press `<Space>mp` again on a file to close its tab. Opening the second and later
files flickers: cmux can only create a panel by splitting some pane in two, so
the panel is split off the preview pane itself and then moved back into it —
three round-trips, with a brief intermediate pane on the way. Splitting the
preview pane rather than the editor's is what keeps your own windows from
resizing on every preview.

cmux renders what is **on disk**, so previewing a modified buffer shows its last
saved state and warns you that it did. The config never writes your file for you.
Every later `:w` re-renders the panel by itself, with nothing scheduled from
Neovim's side.

Outside a cmux session — a plain terminal, a bare `ssh` — the keymap notifies
once and then does nothing. There is no in-Neovim renderer to fall back to.

`gd` follows the link under the cursor (wiki or standard), falling back to LSP
go-to-definition when the cursor isn't on one. It runs in the source buffer only:
the preview is a terminal pane, not a Neovim buffer, so there is no cursor of
ours in it to read. Wikilinks are project-scoped: `[[a/b/c]]` opens
`<project root>/a/b/c.md`, where the root is found by walking up for a `.git` /
`.marksman.toml` / `tusk.toml` / `.tusk` marker. `[[target|alias]]`
and `[[target#heading]]` work too (alias/heading are ignored for resolution).
Standard `[text](dest)` links follow their destination: a relative or absolute
file path opens the file (resolved against the current file's directory), and an
external URL (`http(s):`, `mailto:`, …) opens via the system handler. `<C-^>`
returns to the previous file.

The gutter shows section / paragraph numbers (`§1.2¶3` style). Headings
H2 to H6 form the dotted path; H1 is ignored. Scratchpad blockquotes
(`> Mental Note`, `> TODO`, `> Note to self`, `> Draft note`) and HTML
comments are not numbered.

---

## 19. Formatting

`conform.nvim` drives formatting. `formatexpr` is `config.comments`' wrapper
around conform's, set globally: `gq{motion}` uses the configured formatter,
except over a range that is only comment lines, which Neovim's internal
formatter reflows at `textwidth` (gofmt, stylua and friends never rewrap a
comment, so `gq` on one used to be a silent no-op). Falls back to LSP for
filetypes without a conform entry.

| Keys         | Action                                          |
| ------------ | ----------------------------------------------- |
| `<Space>F`   | format buffer (or visual selection) on demand   |
| `gq{motion}` | format one motion's worth via `formatexpr`      |
| `gqc`        | reflow the comment block under the cursor ([comments.md](comments.md)) |
| `:ConformInfo` | which formatter applies to current buffer     |

Format-on-save is on: `BufWritePre` runs conform synchronously (1000 ms cap, LSP
fallback), skipped on very large files (see `lua/util/largefile.lua`). `<Space>F`
and `gq{motion}` remain the on-demand paths.

---

## 20. Sticky context

Headers pinned to the top of a window so you keep the enclosing context while
scrolling: the function / class / heading in a code buffer, and the ancestor
folders in nvim-tree. Both pin only what has scrolled out of view, so the header
disappears when you can already see where you are.

| Keys         | Action                       |
| ------------ | ---------------------------- |
| `<Space>ut`  | toggle treesitter context    |
| `<Space>uT`  | toggle tree sticky folders   |

---

## 21. Reading density

How much of the screen each kind of text is allowed to claim. Comments are dimmed
to two tiers — an inline `// why` note stays legible, the doc block above a
declaration (and a Python docstring) recedes further — while declaration *names*
go bold and call sites stay plain. A hairline sits above each top-level declaration group so you can see
where one ends and the next begins. Together they matter most in comment-heavy
languages like Go. See [superpowers/token-emphasis.md](superpowers/token-emphasis.md).

| Keys         | Action                                             |
| ------------ | -------------------------------------------------- |
| `<Space>ur`  | toggle the declaration hairlines                   |
| `<Space>ub`  | toggle block scope guides (the vertical indent bars)|

Nothing else here is a toggle: the comment tiers and the bold declaration names
are highlight groups, retuned in `lua/config/syntax_emphasis.lua`.

**Long lines unfold on their own.** Soft-wrap is off, so a line wider than the
window is cut at the right edge with a `›` marker (see §3 for scrolling to the
rest of it by hand). Rest the cursor on such a line for a couple of seconds and it
unfolds in place — wrapped across the rows below, which are pushed down rather
than covered — then folds back the moment you move, scroll, type, or leave normal
mode. There is no key for it, and nothing to dismiss. It stays quiet where it
would have nothing to add or nothing correct to draw: a soft-wrapped window, a
closed fold, or a window you have already scrolled sideways. See
[superpowers/long-line-peek.md](superpowers/long-line-peek.md).

---

## 22. Command-line tricks

In `:` command-line mode:

| Keys                | Action                                       |
| ------------------- | -------------------------------------------- |
| `<Tab>` / `<S-Tab>` | complete next / previous                     |
| `<C-d>`             | list all completions                         |
| `<C-r>{r}`          | insert register `r` (e.g. `<C-r>"` = yank)   |
| `<C-r><C-w>`        | insert word under cursor                     |
| `<C-f>`             | open command-line window (full editor)       |
| `q:` (normal)       | open command history window                  |
| `q/` `q?` (normal)  | open search history window                   |

In the command-line window: `<CR>` runs the line; `:q` to close.

Other helpful Ex bits:

| Cmd                       | Action                                  |
| ------------------------- | --------------------------------------- |
| `:%y+`                    | yank whole buffer into system clipboard |
| `:g/pattern/d`            | delete every line matching              |
| `:g!/pattern/d` / `:v/p/d`| delete every *non*-matching line        |
| `:sort` / `:sort u`       | sort buffer (unique)                    |
| `:earlier 5m` / `:later`  | time-travel undo                        |

---

## 23. Sessions

`persistence.nvim` auto-saves a session per working directory (window layout,
open buffers, cwd). Nothing is restored automatically. Pick a restore on demand.

| Keys         | Action                          |
| ------------ | ------------------------------- |
| `<Space>ql`  | restore the session for the cwd |
| `<Space>qL`  | restore the last saved session  |

---

## 24. Known conflicts

### `gd`: depends on filetype

- **LSP buffers (non-ts_ls):** `vim.lsp.buf.definition`.
- **TypeScript buffers (ts_ls):** custom "go to source definition" that
  follows imports through, falling back to standard `definition` if the
  command returns nothing.
- **Markdown / MDX buffers:** follows the link under the cursor: a
  `[[wikilink]]` (project-root path), or a standard `[text](dest)` link (file
  opened relative to the current file, external URL opened via the system
  handler), falling back to `vim.lsp.buf.definition` when the cursor isn't on a
  link.

### `<Esc>` in Telescope

Single press closes the picker (not "go to normal mode inside the picker").

### Multiple cursors shadow three defaults

- `<C-n>` (normal mode) was Vim's alias for `j`. Telescope's `<C-n>` (prompt
  history) and blink's `<C-n>` (completion menu) are unaffected — those are
  insert-mode and picker-local.
- `<S-Down>` / `<S-Up>` were aliases for `<C-f>` / `<C-b>` (page forward /
  back). Those two, plus `<C-d>` / `<C-u>`, still scroll as usual. They are
  bound here because macOS reserves `<C-Up>` and `<C-Down>` system-wide for
  Mission Control and App Exposé, so those keys never reach the terminal.
- `<Esc>` normally clears the search highlight. While multiple cursors exist it
  collapses them instead, and goes back to clearing the highlight as soon as
  you are down to one cursor.

---

## 25. Files changed outside nvim

An agent, a CLI formatter or a `git checkout` rewriting a file you have open.

| Keys        | Action                                              |
| ----------- | --------------------------------------------------- |
| `<Space>r`  | re-read every open buffer from disk and re-resolve git |
| `<Space>lR` | the same re-read, plus a restart of every LSP server ([section 14](#14-lsp)) |

Buffers follow the file on their own: every open file buffer is re-stat'd when
nvim regains focus, when you enter a buffer, and when you pause (`CursorHold`).
Reloading a buffer is also what refreshes everything computed *from* it — gitsigns
diffs buffer text, and the LSP is sent buffer text, never the file — so the hunk
signs and the diagnostics follow along.

`CursorHold` fires once per idle period and does not re-arm until you move, so an
nvim you have not touched at all since the rewrite catches up on your next
keypress rather than on a timer.

`<Space>r` is the hatch for what the automatic sweep cannot see: a file created or
deleted on disk changes `git status` without touching any open buffer, and a
terminal that doesn't forward focus events gets no `FocusGained`.

If a file changes on disk **while you have unsaved edits in it**, nothing is
reloaded and nothing is lost — you get a warning naming the file. `:e!` takes the
disk copy, `:w` keeps yours.

`<Space>r` leaves the servers running: a re-read is enough, because reloading a
buffer re-sends it. Reach for `<Space>lR` when a server is not merely behind but
wedged — no diagnostics at all, or diagnostics that survive the re-read.

Details, and why `<Space>lr` alone never fixed stale diagnostics:
[external-changes.md](external-changes.md).

---

## See also

- [external-changes.md](external-changes.md): what refreshes when a file is
  rewritten outside nvim, and what does not.
- [smart-files.md](smart-files.md): the `<leader><leader>` file picker in depth.
- [dotted-chain-textobject.md](dotted-chain-textobject.md): the `ao` / `io`
  textobject from section 10.
- [nvim-tree-git.md](nvim-tree-git.md): the file tree's git branch and status
  display.
- `:help quickref`: Vim's own one-page cheatsheet.
- `:help index`: every default mapping by mode.
- `:help lua-guide`: Nvim Lua API.
- `lua/plugins/*.lua`: the source of truth for plugin keymaps in this config.
- `lua/config/options.lua`: editor options and markdown autocommands.
