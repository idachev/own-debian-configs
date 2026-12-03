#!/bin/bash
# Warn about a low Mac battery with a dialog. A user LaunchAgent reads
# `pmset -g batt` every minute. Below 60% it shows a dialog, then one more at
# each 5% step down (55, 50, 45 ...), until the level starts to go up again.
#
# Usage:
#   mac_battery_alert.sh install
#   mac_battery_alert.sh uninstall
#   mac_battery_alert.sh status
#   mac_battery_alert.sh print-plist
#   mac_battery_alert.sh test-dialog   (shows one dialog now)
#   mac_battery_alert.sh tick          (one check, for tests)
#   mac_battery_alert.sh run           (the agent loop, started by launchd)
#
# Rules:
# - A dialog comes only on a tick where the level is lower than on the tick
#   before. A sleep gap (62% -> 48%) gives one dialog, not three.
# - Steps: below THRESHOLD (59%), then at 55, 50, 45 ... (each multiple of
#   STEP). The step is that of the lowest level, so 54% counts as step 55.
# - Re-arm: when the level is RISE_PCT (2) or more above the lowest level of
#   this drop, the steps start again. A 1% jitter does not re-arm. This works
#   also on a weak charger: when the level drops on AC power, dialogs come.
# - A new dialog closes the one before, so they do not stack.

[ "$1" = -x ] && shift && set -x
set -euo pipefail

LABEL="${BATTERY_ALERT_LABEL:-com.idachev.battery-alert}"
PLIST="${BATTERY_ALERT_PLIST:-${HOME}/Library/LaunchAgents/${LABEL}.plist}"
LOG_FILE="${BATTERY_ALERT_LOG:-${HOME}/Library/Logs/battery-alert.log}"
STATE_FILE="${BATTERY_ALERT_STATE:-${HOME}/Library/Application Support/battery-alert/state}"

THRESHOLD="${BATTERY_ALERT_THRESHOLD:-60}"
STEP="${BATTERY_ALERT_STEP:-5}"
RISE_PCT="${BATTERY_ALERT_RISE_PCT:-2}"
CHECK_SECS="${BATTERY_ALERT_CHECK_SECS:-60}"

# Test hooks: a command that prints `pmset -g batt` output, and a command
# that gets the dialog text as $1 instead of osascript.
PMSET_CMD="${BATTERY_ALERT_PMSET_CMD:-/usr/bin/pmset -g batt}"
DIALOG_CMD="${BATTERY_ALERT_DIALOG_CMD:-}"

NO_STEP=999

# State of the current drop, kept in STATE_FILE across restarts.
prev_pct=""
lowest_pct=""
alerted_step="${NO_STEP}"
dialog_pid=""

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') battery-alert: $*"
}

require_macos() {
  if [ "$(uname -s)" != Darwin ]; then
    echo "This script is for macOS." >&2
    exit 1
  fi
}

is_number() {
  case "$1" in
    ''|*[!0-9]*) return 1 ;;
    *) return 0 ;;
  esac
}

# Prints the internal battery level (0-100), or nothing when there is none.
battery_pct() {
  local out line
  out="$(bash -c "${PMSET_CMD}" 2>/dev/null)" || return 0
  line="$(printf '%s\n' "${out}" | command grep -m 1 'InternalBattery' || true)"
  printf '%s\n' "${line}" | sed -n 's/.*[[:space:]]\([0-9][0-9]*\)%.*/\1/p'
}

# Rounds a level up to its step: 59 -> 60, 55 -> 55, 54 -> 55.
step_of() {
  echo $(( ($1 + STEP - 1) / STEP * STEP ))
}

load_state() {
  local key value
  [ -f "${STATE_FILE}" ] || return 0
  while IFS='=' read -r key value; do
    is_number "${value}" || continue
    case "${key}" in
      prev_pct) prev_pct="${value}" ;;
      lowest_pct) lowest_pct="${value}" ;;
      alerted_step) alerted_step="${value}" ;;
    esac
  done < "${STATE_FILE}"
}

save_state() {
  command mkdir -p "$(dirname "${STATE_FILE}")"
  # The loop calls this under `||`, where set -e is off: check each step.
  printf 'prev_pct=%s\nlowest_pct=%s\nalerted_step=%s\n' \
    "${prev_pct}" "${lowest_pct}" "${alerted_step}" > "${STATE_FILE}.tmp" &&
    command mv -f "${STATE_FILE}.tmp" "${STATE_FILE}"
}

close_dialog() {
  if [ -n "${dialog_pid}" ] && kill -0 "${dialog_pid}" 2>/dev/null; then
    kill "${dialog_pid}" 2>/dev/null || true
  fi
  dialog_pid=""
}

# Starts the dialog in the background, so the loop keeps running.
show_dialog() {
  local text="$1"
  close_dialog
  if [ -n "${DIALOG_CMD}" ]; then
    bash -c "${DIALOG_CMD}" _ "${text}" || log "dialog command failed"
    return 0
  fi
  # Its output (the button, or an error) goes to the launchd log.
  /usr/bin/osascript - "${text}" <<'EOF' &
on run argv
  display dialog (item 1 of argv) with title "Battery" buttons {"OK"} default button "OK" with icon caution
end run
EOF
  dialog_pid=$!
}

alert_text() {
  printf 'Батерията е %s%%.\nВключи зарядното.' "$1"
}

track_lowest() {
  local pct="$1"
  if [ -z "${lowest_pct}" ] || [ "${pct}" -lt "${lowest_pct}" ]; then
    lowest_pct="${pct}"
  elif [ "${pct}" -ge $((lowest_pct + RISE_PCT)) ]; then
    if [ "${alerted_step}" -ne "${NO_STEP}" ]; then
      log "re-arm, lowest_pct: ${lowest_pct}, pct: ${pct}"
    fi
    lowest_pct="${pct}"
    alerted_step="${NO_STEP}"
  fi
}

alert_if_new_step() {
  local pct="$1" step
  step="$(step_of "${lowest_pct}")"
  if is_number "${prev_pct}" && [ "${pct}" -lt "${prev_pct}" ] &&
    [ "${pct}" -lt "${THRESHOLD}" ] && [ "${step}" -lt "${alerted_step}" ]; then
    log "dialog, step_pct: ${step}, prev_pct: ${prev_pct}, pct: ${pct}"
    alerted_step="${step}"
    show_dialog "$(alert_text "${pct}")"
  fi
}

check_once() {
  local pct
  pct="$(battery_pct)"
  if ! is_number "${pct}"; then
    log "no battery level in pmset output, skip"
    return 0
  fi
  track_lowest "${pct}"
  alert_if_new_step "${pct}"
  prev_pct="${pct}"
  save_state
}

run_loop() {
  log "started, threshold_pct: ${THRESHOLD}, step_pct: ${STEP}, check_secs: ${CHECK_SECS}"
  load_state
  trap 'close_dialog; exit 0' TERM INT
  while true; do
    check_once || log "check failed"
    sleep "${CHECK_SECS}" &
    wait $! || true
  done
}

plist_xml() {
  local self
  self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
  cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>LimitLoadToSessionType</key>
  <string>Aqua</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>${self}</string>
    <string>run</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>LANG</key>
    <string>en_US.UTF-8</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>ThrottleInterval</key>
  <integer>30</integer>
  <key>ProcessType</key>
  <string>Background</string>
  <key>StandardOutPath</key>
  <string>${LOG_FILE}</string>
  <key>StandardErrorPath</key>
  <string>${LOG_FILE}</string>
</dict>
</plist>
EOF
}

target() {
  echo "gui/$(id -u)/${LABEL}"
}

job_loaded() {
  launchctl print "$(target)" >/dev/null 2>&1
}

bootout_if_loaded() {
  local i
  job_loaded || return 0
  launchctl bootout "$(target)" || true
  # bootout returns before the job is gone; bootstrap then fails with exit 5.
  for i in $(seq 1 20); do
    job_loaded || return 0
    sleep 0.5
  done
  echo "WARNING: $(target) still loaded after bootout." >&2
}

do_install() {
  command mkdir -p "$(dirname "${PLIST}")" "$(dirname "${LOG_FILE}")"
  plist_xml > "${PLIST}"
  bootout_if_loaded
  launchctl bootstrap "gui/$(id -u)" "${PLIST}"
  echo "installed ${LABEL}; log: ${LOG_FILE}"
}

do_uninstall() {
  bootout_if_loaded
  command rm -f "${PLIST}"
  echo "uninstalled ${LABEL}; log kept: ${LOG_FILE}"
}

do_status() {
  local ok=0
  if [ -f "${PLIST}" ]; then echo "plist: ${PLIST}"; else echo "plist: missing"; ok=1; fi
  if job_loaded; then echo "job: loaded"; else echo "job: not loaded"; ok=1; fi
  echo "battery: $(battery_pct)%"
  if [ -f "${STATE_FILE}" ]; then
    echo "state (${STATE_FILE}):"
    command cat "${STATE_FILE}"
  fi
  if [ -f "${LOG_FILE}" ]; then
    echo "log tail (${LOG_FILE}):"
    command tail -n 5 "${LOG_FILE}"
  fi
  exit "${ok}"
}

do_test_dialog() {
  local pct
  pct="$(battery_pct)"
  show_dialog "$(alert_text "${pct:-?}") (test)"
  if [ -n "${dialog_pid}" ]; then
    wait "${dialog_pid}" || true
  fi
}

usage() {
  sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
}

main() {
  require_macos
  case "${1:-}" in
    install) do_install ;;
    uninstall) do_uninstall ;;
    status) do_status ;;
    print-plist) plist_xml ;;
    test-dialog) do_test_dialog ;;
    tick) load_state; check_once ;;
    run) run_loop ;;
    -h|--help) usage ;;
    *) usage; exit 2 ;;
  esac
}

main "$@"
