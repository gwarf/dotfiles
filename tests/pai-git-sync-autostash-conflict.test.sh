#!/usr/bin/env bash
# A write that lands between the sync's commit and its merge, on lines the
# remote also changed, must be reported and never committed with its markers.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
TARGET="$SCRIPT_DIR/../home/private_dot_local/bin/executable_pai-git-sync"

TMPROOT=$(mktemp -d)
trap 'rm -rf "$TMPROOT"' EXIT

# shellcheck source=/dev/null
PAI_GIT_SYNC_SOURCED=1 HOME="$TMPROOT" XDG_STATE_HOME="$TMPROOT/state" . "$TARGET"
set +e

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

PASS=0
FAIL=0
check() {
	if [ "$2" = "$3" ]; then PASS=$((PASS + 1)); else
		FAIL=$((FAIL + 1))
		printf 'FAIL: %s: expected [%s] got [%s]\n' "$1" "$3" "$2"
	fi
}

git init -q --bare -b main "$TMPROOT/origin.git"
git clone -q "$TMPROOT/origin.git" "$TMPROOT/host" 2>/dev/null
git clone -q "$TMPROOT/origin.git" "$TMPROOT/other" 2>/dev/null
cd "$TMPROOT/host" || exit 1
printf 'one\ntwo\n' >f.txt && printf 'keep\n' >g.txt && git add . && git commit -qm base && git push -q origin main
git -C "$TMPROOT/other" pull -q origin main

check "a clean repo is not mid-operation" "$(repo_mid_operation)" ""

# The remote changes a line; a live writer changes the same line, uncommitted.
printf 'one\nREMOTE\n' >"$TMPROOT/other/f.txt"
git -C "$TMPROOT/other" commit -qam remote && git -C "$TMPROOT/other" push -q origin main
printf 'one\nLOCAL\n' >f.txt

integrate_upstream host >/dev/null 2>&1
check "a conflicting stash pop is a failure" "$?" "1"
check "the failure names the file" "$(grep -c 'conflicts with it in f.txt' "$FAILURE_LOG")" "1"
check "the remote commit is merged" "$(git merge-base --is-ancestor origin/main HEAD && echo yes)" "yes"
check "the edit is kept in the stash" "$(git stash list | wc -l | tr -d ' ')" "1"
check "the repo reads as mid-operation" "$(repo_mid_operation)" "an unresolved conflict"
check "the untouched file is intact" "$(<g.txt)" "keep"

# The next tick must not stage the markers.
head_before=$(git rev-parse HEAD)
rm -f "$FAILURE_LOG"
(sync_repo "$TMPROOT/host") >/dev/null 2>&1
check "the next tick fails" "$?" "1"
check "the next tick commits nothing" "$(git rev-parse HEAD)" "$head_before"
check "the next tick says why" "$(grep -c 'an unresolved conflict, sync skipped and nothing touched' "$FAILURE_LOG")" "1"
check "no marker reached a commit" "$(git show HEAD:f.txt | grep -c '^<<<<<<<')" "0"

# Resolved by hand, the sync runs again.
printf 'one\nLOCAL\n' >f.txt && git add f.txt && git stash drop -q
rm -f "$FAILURE_LOG"
(sync_repo "$TMPROOT/host") >/dev/null 2>&1
check "after resolution the tick succeeds" "$?" "0"
check "the resolved edit is on the remote" "$(git -C "$TMPROOT/origin.git" show main:f.txt | tail -n1)" "LOCAL"

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
