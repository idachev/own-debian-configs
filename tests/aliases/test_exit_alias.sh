#!/bin/bash
# Test the confirm-on-exit alias in the osx and linux aliases files, in
# interactive zsh and bash. A file sourced after the aliases must still parse
# when it contains `exit 1` (nvm.sh does), and a subshell must not ask.
#
# Needs bash 4+ first on PATH: macOS /bin/bash 3.2 cannot parse the aliases files.
#
# Usage:
#   ~/bin/tests/aliases/test_exit_alias.sh

set -u

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

cat > "$TMP/sourced.sh" <<'S'
subshell_exit() {
  (
    false || {
      exit 7
    }
    echo after-exit
  )
}
subshell_bare_exit() {
  (
    false
    exit
    echo after-exit
  )
}
S

# Run code in an interactive $shell after sourcing $aliases. $1 code, $2 stdin
run() {
  local norc=--norc
  [ "$shell" = zsh ] && norc=-f
  printf '%s\n' "$1" > "$TMP/code.sh"
  printf '%s' "$2" | env -i HOME="$TMP" PATH="$PATH" TERM=dumb \
    "$shell" "$norc" -i -c ". '$aliases'; . '$TMP/sourced.sh'; . '$TMP/code.sh'" 2>&1
}

pass() {
  PASS=$((PASS + 1))
  echo "ok   $os $shell: $1"
}

fail() {
  FAIL=$((FAIL + 1))
  echo "FAIL $os $shell: $1, output: $2"
}

# $1 name, $2 expected text, $3 output
expect() {
  if [[ "$3" == *"$2"* ]]; then pass "$1"; else fail "$1" "$3"; fi
}

# $1 name, $2 forbidden text, $3 output
refute() {
  if [[ "$3" == *"$2"* ]]; then fail "$1" "$3"; else pass "$1"; fi
}

test_subshell_exits_at_once() {
  local out
  out="$(run 'subshell_exit; echo "rc=$?."' '')"
  expect 'exit N in a sourced file parses and returns N' 'rc=7.' "$out"
  refute 'nothing runs after exit N in a subshell' 'after-exit' "$out"
  refute 'exit in a subshell does not ask' 'confirm' "$out"

  out="$(run 'subshell_bare_exit; echo "rc=$?."' '')"
  expect 'bare exit in a subshell keeps the last status' 'rc=1.' "$out"
  refute 'nothing runs after a bare exit in a subshell' 'after-exit' "$out"
  refute 'bare exit in a subshell does not ask' 'confirm' "$out"
}

test_top_level_exit_asks() {
  local out
  out="$(run $'exit\necho still-here' $'n\n')"
  expect 'exit asks' 'Please confirm' "$out"
  expect 'answer n stays in the shell' 'still-here' "$out"

  out="$(run $'exit\necho still-here' $'y\n')"
  refute 'answer y leaves the shell' 'still-here' "$out"

  out="$(run $'exit 3\necho still-here' $'y\n'; echo "rc=$?.")"
  expect 'exit N after y keeps N' 'rc=3.' "$out"
  refute 'answer y leaves the shell with exit N' 'still-here' "$out"
}

for os in osx linux; do
  aliases="$DIR/settings/$os/home/aliases"
  for shell in zsh bash; do
    test_subshell_exits_at_once
    test_top_level_exit_asks
  done
done

echo
echo "passed: $PASS, failed: $FAIL"
[ "$FAIL" -eq 0 ]
