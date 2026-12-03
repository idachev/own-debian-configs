#!/bin/bash
# Alert logic of mac_battery_alert.sh: feeds a sequence of battery levels to
# `tick` and checks which ticks show a dialog. Does not touch launchd.

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="${ROOT}/mac_battery_alert.sh"
WORK="$(mktemp -d)"
trap 'command rm -rf "${WORK}"' EXIT

PASS=0
FAIL=0

export BATTERY_ALERT_STATE="${WORK}/state"
export BATTERY_ALERT_DIALOG_CMD="printf '%s\n' \"\$1\" | head -n 1 >> '${WORK}/dialogs'"

# Runs one tick per level; prints the levels that got a dialog.
# A level may carry a power state: 54:charging (default discharging).
run_levels() {
  local item pct state
  command rm -f "${BATTERY_ALERT_STATE}" "${WORK}/dialogs"
  touch "${WORK}/dialogs"
  for item in "$@"; do
    pct="${item%%:*}"
    state="discharging"
    [ "${item}" != "${pct}" ] && state="${item#*:}"
    BATTERY_ALERT_PMSET_CMD="printf \"Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t${pct}%%; ${state}; 3:00 remaining present: true\n\"" \
      "${SCRIPT}" tick >/dev/null 2>&1 || echo "tick-failed:${pct}"
  done
  sed -n 's/^Батерията е \([0-9?]*\)%.*/\1/p' "${WORK}/dialogs" | tr '\n' ' ' | sed 's/ $//'
}

check() {
  local name="$1" expected="$2" actual
  shift 2
  actual="$(run_levels "$@")"
  if [ "${actual}" = "${expected}" ]; then
    PASS=$((PASS + 1))
    echo "PASS  ${name}"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL  ${name}: got [${actual}], expected [${expected}]"
  fi
}

echo "=== mac_battery_alert ==="

if bash -n "${SCRIPT}"; then PASS=$((PASS + 1)); echo "PASS  bash -n"; else FAIL=$((FAIL + 1)); echo "FAIL  bash -n"; fi

check "above threshold: no dialog" "" 80 70 61 60
check "first tick only records" "" 55
check "steps 59 55 50 45" "59 55 50 45" 62 61 60 59 58 57 56 55 54 53 52 51 50 49 48 47 46 45 44
check "one dialog per step" "57 54" 61 57 56 54 53
check "sleep gap jumps steps: one dialog" "48 30" 62 48 30
check "1% jitter does not re-arm" "54" 56 54 55 54 55 54
check "rise of 2 re-arms, new drop starts the steps again" "54 57 55" 56 54 56 57 58 57 56 55 54 53 52 51
check "charging up: no dialog" "" 40:charging 41:charging 42:charging 45:charging
check "unplug below threshold alerts on first drop" "44" 40:charging 45:charging 45 44 43
check "drop on AC power still alerts" "57 54" 61:charging 57:charging 54:charging
check "no battery line: no dialog, no crash" "" none

# Garbage output must not break the tick.
BATTERY_ALERT_PMSET_CMD="echo garbage" "${SCRIPT}" tick >/dev/null 2>&1
if [ $? -eq 0 ]; then PASS=$((PASS + 1)); echo "PASS  garbage output exits 0"; else FAIL=$((FAIL + 1)); echo "FAIL  garbage output exits 0"; fi

BATTERY_ALERT_PMSET_CMD="false" "${SCRIPT}" tick >/dev/null 2>&1
if [ $? -eq 0 ]; then PASS=$((PASS + 1)); echo "PASS  failing pmset exits 0"; else FAIL=$((FAIL + 1)); echo "FAIL  failing pmset exits 0"; fi

"${SCRIPT}" print-plist | plutil -lint - >/dev/null
if [ $? -eq 0 ]; then PASS=$((PASS + 1)); echo "PASS  plist is valid"; else FAIL=$((FAIL + 1)); echo "FAIL  plist is valid"; fi

"${SCRIPT}" bogus >/dev/null 2>&1
if [ $? -eq 2 ]; then PASS=$((PASS + 1)); echo "PASS  unknown command exits 2"; else FAIL=$((FAIL + 1)); echo "FAIL  unknown command exits 2"; fi

echo "=== ${PASS} passed, ${FAIL} failed ==="
[ "${FAIL}" -eq 0 ]
