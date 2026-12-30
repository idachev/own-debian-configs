#!/bin/bash
# Tests the argument checks of mac_builtin_blank.sh with stubs for the process
# tools, so a running mac_builtin_blank is not touched.
# shellcheck disable=SC2016  # the stub bodies expand when the stubs run
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'command rm -rf "${TMP}"' EXIT
export CALLS="${TMP}/calls"
export HOME="${TMP}/home"
mkdir -p "${TMP}/stubs" "${TMP}/bin" "${HOME}/Library/Logs"

command cp "${ROOT}/mac_builtin_blank.sh" "${TMP}/bin/"
touch "${TMP}/bin/mac_builtin_blank.swift"
stub() {
  printf '#!/bin/bash\n%s\n' "$2" > "$1"
  chmod +x "$1"
}
stub "${TMP}/stubs/uname" 'echo Darwin'
# start runs nohup in the background: wait for it, not for a fixed time.
stub "${TMP}/stubs/sleep" 'for _ in {1..100}; do [ -e "${CALLS}.started" ] && exit; /bin/sleep 0.05; done'
stub "${TMP}/stubs/pgrep" '[ ! -e "${CALLS}.stopped" ] || [ -e "${CALLS}.started" ]'
stub "${TMP}/stubs/pkill" 'echo pkill >> "${CALLS}"; touch "${CALLS}.stopped"'
stub "${TMP}/stubs/nohup" 'echo "nohup ${*:2}" >> "${CALLS}"; touch "${CALLS}.started"'
stub "${TMP}/bin/mac_builtin_blank" ':'

fail=0
check() {
  local name="$1" want_rc="$2" want_calls="$3" rc=0 calls
  shift 3
  command rm -f "${CALLS}" "${CALLS}.stopped" "${CALLS}.started"
  touch "${CALLS}"
  PATH="${TMP}/stubs:${PATH}" "${TMP}/bin/mac_builtin_blank.sh" "$@" >/dev/null 2>&1 || rc=$?
  calls="$(paste -sd, "${CALLS}")"
  if [ "${rc}" = "${want_rc}" ] && [ "${calls}" = "${want_calls}" ]; then
    echo "ok   ${name}"
  else
    echo "FAIL ${name}: rc=${rc} calls='${calls}'"
    fail=1
  fi
}

check "start with a bad SECONDS keeps the running copy" 2 "" start abc
check "start with an empty SECONDS keeps the running copy" 2 "" start ""
check "start with a negative SECONDS keeps the running copy" 2 "" start -1
check "start with two arguments keeps the running copy" 2 "" start 1 2
check "start replaces the running copy" 0 "pkill,nohup " start
check "start passes SECONDS on" 0 "pkill,nohup 0.5" start 0.5
check "stop stops the running copy" 0 "pkill" stop
check "an unknown command does nothing" 2 "" foo

exit "${fail}"
