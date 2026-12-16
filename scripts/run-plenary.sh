#!/bin/bash
# run-plenary.sh — run plenary specs and leave no process behind.
#
#   scripts/run-plenary.sh <spec-dir-or-file>
#   scripts/run-plenary.sh <init.lua> <spec-dir-or-file>
#
# With one argument the init follows from the path: tests/minimal_init.lua for
# tests/spec/unit, tests/full_init.lua for everything else. A single spec file
# is run the same way as its lane. NVIM_TEST_TIMEOUT_MS overrides how long the
# harness waits for the specs (plenary's 50 s).
#
# PlenaryBustedDirectory starts one child nvim per spec file and quits without
# ending the ones still running, and a headless nvim does not exit when its
# parent does. So the run is fenced in twice:
#
#   * The runner starts under job control and leads its own process group; the
#     plenary children stay in it. On the way out, however this script got
#     there, scripts/reap-test-run.sh ends that group.
#   * Every process of the run inherits NVIM_TEST_RUN. The sweep finds by it
#     what left the group: jobstart() gives each child a session of its own.
#
# SIGKILL of this script skips all of that. tests/helpers/containment.lua, which
# both tests inits load, covers it from inside the run: each nvim exits once its
# parent is gone, and the runner leaves a guard that then sweeps the rest.
#
# Other runs have other groups and other NVIM_TEST_RUN values and are left
# alone. stdin is /dev/null so the backgrounded nvim cannot be stopped by
# SIGTTIN when this is run from a terminal.

set -u

usage() {
  echo "usage: $0 [<init.lua>] <spec-dir-or-file>" >&2
  exit 2
}

case $# in
  1)
    target=$1
    case $target in
      tests/spec/unit | tests/spec/unit/* | */tests/spec/unit | */tests/spec/unit/*)
        init=tests/minimal_init.lua
        ;;
      *)
        init=tests/full_init.lua
        ;;
    esac
    ;;
  2)
    init=$1
    target=$2
    ;;
  *) usage ;;
esac

# PlenaryBustedDirectory finds nothing under a path that is not there and
# exits 0 having run nothing.
if [ ! -e "$target" ]; then
  echo "$0: no such spec file or directory: $target" >&2
  exit 2
fi
if [ ! -f "$init" ]; then
  echo "$0: no such init: $init (run from the repository root)" >&2
  exit 2
fi

reap=$(dirname "$0")/reap-test-run.sh
# Nested in another run's value when started from inside one, so that run's
# sweep takes this one too.
run="${NVIM_TEST_RUN:+$NVIM_TEST_RUN.}$$-$(date +%s)"

# Trapped, so an interrupt or a closed terminal ends the wait below and not
# this script: the sweep still has to run.
trap : INT TERM HUP

set -m
NVIM_TEST_RUN=$run NVIM_TEST_OWN_GROUP=1 nvim --headless -u "$init" \
  -c "PlenaryBustedDirectory $target { minimal_init = '$init' }" </dev/null &
pid=$!
set +m

wait "$pid"
status=$?
/bin/bash "$reap" sweep "$run" "$pid"
exit "$status"
