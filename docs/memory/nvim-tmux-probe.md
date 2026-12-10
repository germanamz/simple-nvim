---
type: memory
title: "Nvim tmux probe"
kind: reference
description: "Drive a real nvim TUI through a private tmux server: send-keys one key at a time, capture-pane to read the screen; isolate state and cache dirs. Simpler than the pty recipe."
---

# Nvim tmux probe

A lighter way to do what [[nvim-pty-probe-for-blink]] does, used 2026-12-10 to
check insert-mode typing, a which-key popup, a diagnostic float and a session
round trip that the headless harness cannot reach.

- Start nvim in a **private tmux server** so no existing session is touched:
  `tmux -L <name> new-session -d -x 150 -y 40 -c <dir> env K=V … nvim <file>`.
  Kill it with `tmux -L <name> kill-server` when the case ends.
- Type with `tmux -L <name> send-keys -l <char>`, one character per call with a
  pause between them; the timing rule from [[nvim-pty-probe-key-timing]] still
  holds. Named keys (`Enter`, `Escape`) go without `-l`.
- Read the screen with `tmux -L <name> capture-pane -p`. tmux drains the pty
  itself, so there is no reader thread to write and nothing deadlocks.
- For results, prefer keys-in / file-out: end with `:wq` and read the file.
- Pass `XDG_STATE_HOME` and `XDG_CACHE_HOME` pointing at a scratch dir. The
  probe then cannot touch real shada, sessions or logs, while plugins, parsers
  and mason tools still come from the real data dir.
- One case per process, as with the pty recipe.
- `zt` does not put the cursor line at the top: `scrolloff` keeps lines above
  it. Account for that when a probe needs a line scrolled off screen.

The command sandbox has to be off, as for every nvim run here
([[nvim-tests-need-sandbox-disabled]]).
