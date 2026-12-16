---
type: memory
title: "A process probe matches its own command line"
kind: reference
description: "ps | grep from an agent's shell command counts the shell itself when the command text contains the pattern; bracket the pattern and capture ps first. In the sandbox use kill -0 on a recorded pid, or the kernel's process table through ffi."
---

# A process probe matches its own command line

Found 2026-12-14, checking for leftover test nvims after runs of the
containment check. Three times a count came back as 1 with nothing left.

- An agent's command runs as `zsh -c '<the whole command text>'`, so every
  literal in it sits on a live process's command line.
  `ps -ax ... | grep -c 'nvim.* --headless'` counts that shell whenever the
  same command also runs `nvim --headless ...`, or spells the pattern anywhere
  else. `ps -E` adds the environment to the haystack.
- `grep -v grep` does not help: the match is the shell, not grep. It can also
  hide a real hit, when the process's environment happens to contain the word.
- Write the pattern so that its own text does not match it
  (`'nvim.* --headles[s]'`), and capture `ps` into a variable before filtering,
  so the helpers started afterwards are not in the listing.
- Inside the command sandbox `ps`, `pgrep` and `nvim_get_proc()` are all
  denied, so a probe there reports nothing at all (see
  [[sandbox-hides-live-nvim-sockets]]). Signals to processes the same command
  started do work: `kill -0` on a pid recorded when the process came up works in
  both places. So does `tests/helpers/process_table.lua`, which reads arguments
  and environments from the kernel. It sees only what the same command started,
  and no environment for the programs macOS ships.
- `$PIPESTATUS` is bash. These commands run in zsh, where it is `$pipestatus`
  and counts from 1.

`tests/containment/check.lua` follows a run both ways, by the pids its fixtures
record and by a marker in the environment, read back with `ps -E` or from the
kernel where `ps` is denied. It looks for that marker as plain text, so a
scenario's directory must never be the beginning of another's: one scenario
once claimed, and killed, the processes of the next. See
[[docs/leak-diagnostics]].
