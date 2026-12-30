#!/bin/bash
# Keep the built-in display black while an external display is connected.
# It shows while the mouse pointer is on it.
#
# Usage:
#   mac_builtin_blank.sh start [SECONDS]   (stay visible SECONDS after the
#                                           pointer leaves, default 5)
#   mac_builtin_blank.sh stop
#   mac_builtin_blank.sh status
#
# start builds mac_builtin_blank from mac_builtin_blank.swift when needed. It
# runs until stop, logout or reboot.

[ "$1" = -x ] && shift && set -x
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="${DIR}/mac_builtin_blank.swift"
BIN="${DIR}/mac_builtin_blank"
LOG="${HOME}/Library/Logs/mac-builtin-blank.log"

if [ "$(uname -s)" != Darwin ]; then
  echo "This script is for macOS." >&2
  exit 1
fi

running() {
  pgrep -u "$(id -u)" -x mac_builtin_blank >/dev/null
}

do_stop() {
  running || return 0
  pkill -u "$(id -u)" -x mac_builtin_blank
  local _
  for _ in $(seq 1 20); do
    running || return 0
    sleep 0.1
  done
  echo "mac_builtin_blank did not stop." >&2
  return 1
}

do_status() {
  if running; then
    echo "running"
  else
    echo "not running"
    return 1
  fi
}

do_start() {
  # Checked before do_stop, so a bad argument keeps the running copy.
  if [ "$#" -gt 1 ] || ! [[ "${1-0}" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    echo "SECONDS must be one number >= 0." >&2
    return 2
  fi
  if [ ! -x "${BIN}" ] || [ "${SRC}" -nt "${BIN}" ]; then
    swiftc -O -o "${BIN}.tmp" "${SRC}"
    command mv "${BIN}.tmp" "${BIN}"
  fi
  do_stop
  nohup "${BIN}" "$@" </dev/null >"${LOG}" 2>&1 &
  sleep 1
  if ! do_status; then
    command cat "${LOG}" >&2
    return 1
  fi
}

cmd="${1:-}"
[ "$#" -gt 0 ] && shift

case "${cmd}" in
  start) do_start "$@" ;;
  stop) do_stop ;;
  status) do_status ;;
  *)
    echo "Usage: mac_builtin_blank.sh start [SECONDS] | stop | status" >&2
    exit 2
    ;;
esac
