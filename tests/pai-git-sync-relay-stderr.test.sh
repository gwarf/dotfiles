#!/usr/bin/env bash
# relay_to_stderr prints a file to stderr from the shell itself, spawning no
# process, so the journal attributes the lines to the unit.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
TARGET="$SCRIPT_DIR/../home/private_dot_local/bin/executable_pai-git-sync"

TMPROOT=$(mktemp -d)
trap 'rm -rf "$TMPROOT"' EXIT

# shellcheck source=/dev/null
PAI_GIT_SYNC_SOURCED=1 HOME="$TMPROOT" XDG_STATE_HOME="$TMPROOT/state" . "$TARGET"
set +e

PASS=0
FAIL=0
check() {
	if [ "$2" = "$3" ]; then PASS=$((PASS + 1)); else
		FAIL=$((FAIL + 1))
		printf 'FAIL: %s: expected [%s] got [%s]\n' "$1" "$3" "$2"
	fi
}

printf 'first line\n  indented \\ backslash\nno newline at end' >"$TMPROOT/err"
want=$(<"$TMPROOT/err")

relay_to_stderr "$TMPROOT/err" 2>"$TMPROOT/got" >"$TMPROOT/stdout"
check "every line reaches stderr unchanged" "$(<"$TMPROOT/got")" "$want"
check "nothing on stdout" "$(wc -c <"$TMPROOT/stdout" | tr -d ' ')" "0"

# An empty PATH proves no external command runs: cat would fail to resolve.
(
	# shellcheck disable=SC2123
	PATH=''
	relay_to_stderr "$TMPROOT/err" 2>"$TMPROOT/got-nopath"
)
check "works with no external command on PATH" "$(<"$TMPROOT/got-nopath")" "$want"

relay_to_stderr "$TMPROOT/absent" 2>"$TMPROOT/got-absent"
check "missing file returns 0" "$?" "0"
check "missing file prints nothing" "$(wc -c <"$TMPROOT/got-absent" | tr -d ' ')" "0"

# shellcheck disable=SC2016
check "the commit path uses it" "$(grep -c 'relay_to_stderr "\$commit_err"' "$TARGET")" "1"
# shellcheck disable=SC2016
check "the commit path no longer cats the file" "$(grep -c 'cat "\$commit_err"' "$TARGET")" "0"

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
