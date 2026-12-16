#!/bin/bash
# reap-test-run.sh — end everything a test run started.
#
#   reap-test-run.sh sweep <run> <group>
#   reap-test-run.sh watch <run> <group> <runner-pid>
#
# A test run is the nvim that runs plenary's harness (the runner), one child
# nvim per spec file, and whatever those start. The run's processes are found
# two ways:
#
#   <group>  the process group the runner leads when run-plenary.sh started it,
#            0 when it leads none. The kernel keeps that list, and a pid cannot
#            be reused while its group has members.
#   <run>    the value of NVIM_TEST_RUN in the environment each process of the
#            run was started with. Unlike the group it follows a process into a
#            session of its own, which is where jobstart() puts its children,
#            and it outlives the parent. A nested run's value is its parent's
#            plus a dot and more, so sweeping a run takes the runs inside it.
#            test-run-members.lua finds them, without `ps`, which a command
#            sandbox denies. Where it cannot (it knows macOS and Linux) the
#            sweep covers the group only.
#
# `sweep` ends them now: SIGTERM first, so each nvim runs its exit hooks, then
# SIGKILL after 2 s for what is stuck in Lua and never acts on the first.
#
# `watch` is the guard a runner leaves behind (tests/helpers/containment.lua
# starts it in a session of its own, where nothing aimed at the run reaches
# it). It waits for the runner to be gone, however that happened, then sweeps.

set -u

# Whatever ended the run must not end this.
trap '' INT TERM HUP QUIT

if [ $# -lt 3 ]; then
  echo "usage: $0 sweep <run> <group> | watch <run> <group> <runner-pid>" >&2
  exit 2
fi
mode=$1 run=$2 group=$3
shift 3

members_script=$(dirname "$0")/test-run-members.lua

# "<pid> <command line>" for each process of the run; given a signal, sends it
# to each as well. The runner names its own nvim for the guard it leaves, since
# a run need not have been started from PATH.
members() {
  NVIM_LOG_FILE=/dev/null "${REAP_NVIM:-nvim}" -u NONE -i NONE -n \
    -l "$members_script" "$run" "$group" "$@" 2>/dev/null
}

signal() {
  [ "$group" != 0 ] && kill "-$1" -- "-$group" 2>/dev/null
  members "$1" >/dev/null
  return 0
}

left() {
  [ "$group" != 0 ] && kill -0 -- "-$group" 2>/dev/null && return 0
  [ -n "$(members)" ]
}

sweep() {
  left || return 0
  signal TERM
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    sleep 0.1
    left || return 0
  done
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    signal KILL
    sleep 0.1
    left || return 0
  done
  return 1
}

case $mode in
  sweep)
    # An nvim alive this late is a spec or a harness bug worth knowing about;
    # the daemons and servers a run leaves are swept without comment.
    stray=$(members | awk '$2 ~ /(^|\/)nvim$/' | cut -c1-400)
    sweep
    status=$?
    if [ -n "$stray" ]; then
      {
        echo "reap-test-run: nvim processes that outlived the run, now stopped:"
        printf '%s\n' "$stray" | sed 's/^/  /'
      } >&2
    fi
    exit "$status"
    ;;
  watch)
    runner=${1:?watch needs the pid of the runner}
    while kill -0 "$runner" 2>/dev/null; do
      sleep 0.25
    done
    sweep
    ;;
  *)
    echo "$0: unknown mode: $mode" >&2
    exit 2
    ;;
esac
