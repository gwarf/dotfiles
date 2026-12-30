#!/usr/bin/env bash
# commit_subject names staged paths outside the repo's .sync-quiet-paths, and
# keeps the plain timed-sync subject when there are none or no such file.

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

REPO="$TMPROOT/repo"
git init -q "$REPO"
cd "$REPO" || exit 1
git config user.email t@example.invalid
git config user.name t
git config commit.gpgsign false
git commit -q --allow-empty -m init

stage() {
	mkdir -p "$(dirname "$1")"
	printf 'x\n' >>"$1"
	git add -A
}
reset_index() { git commit -q -m step; }

stage "logs/a.jsonl"
check "no quiet file keeps the plain subject" "$(commit_subject STAMP)" "auto: timed sync STAMP"
reset_index

printf '# machine-written\nlogs\n\nstate/cache.json\n' >.sync-quiet-paths
git add -A
git commit -q -m quiet

stage "logs/a.jsonl"
stage "state/cache.json"
check "only quiet paths staged keeps the plain subject" "$(commit_subject STAMP)" "auto: timed sync STAMP"

stage "src/guard.ts"
check "one path outside is named" "$(commit_subject STAMP)" "auto: swept uncommitted work: src/guard.ts"

# A superstring of a quiet path is not quiet.
stage "logs-old/b.txt"
stage "state/cache.json.bak"
check "superstrings of quiet paths are named" "$(commit_subject STAMP)" \
	"auto: swept uncommitted work: logs-old/b.txt, src/guard.ts, state/cache.json.bak"

stage "z/four.txt"
stage "z/five.txt"
check "more than three are counted, not listed" "$(commit_subject STAMP)" \
	"auto: swept uncommitted work: logs-old/b.txt, src/guard.ts, state/cache.json.bak (+2 more)"
reset_index

stage "docs/with space.md"
check "a path with a space is kept whole" "$(commit_subject STAMP)" "auto: swept uncommitted work: docs/with space.md"
reset_index

git rm -q --cached .sync-quiet-paths
rm .sync-quiet-paths
check "with the quiet file gone the plain subject returns" "$(commit_subject STAMP)" "auto: timed sync STAMP"

# shellcheck disable=SC2016
check "the commit path uses it" "$(grep -c 'commit_subject "\$(date' "$TARGET")" "1"

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
