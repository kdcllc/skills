#!/usr/bin/env bash
# Guard: emit.sh never adds _kit/ to .gitignore when the target repo tracks it (issue #43).
# All fixtures under a private TMPDIR; no network.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/emittrackkit.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"
trap 'rm -rf "$FIXTURE_TMPDIR"' EXIT

EMIT_SH="${EMIT_SH:-$REPO_ROOT/skills/agent-kit/bin/emit.sh}"
KIT="$REPO_ROOT/skills/agent-kit"
ANSWERS="$REPO_ROOT/tests/agent-kit/fixtures/self-answers.json"
ALL_ANSWERS="$REPO_ROOT/tests/agent-kit/fixtures/emit-golden/cases/harness-all-four/answers.json"
KG_ANSWERS="$FIXTURE_TMPDIR/kit-guard-answers.json"
sed 's/"models_pinned": true/"models_pinned": true, "kit_guard": true/' "$ALL_ANSWERS" > "$KG_ANSWERS"

pass=0; fail=0; skip=0

check() { # name command...
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    pass=$((pass + 1)); echo "PASS: $name"
  else
    fail=$((fail + 1)); echo "FAIL: $name" >&2
  fi
}

new_root() { # outvar
  local d
  d="$(mktemp -d "$FIXTURE_TMPDIR/root.XXXXXX")" || exit 1
  assert_fixture_root "$d" || exit 1
  printf -v "$1" '%s' "$d"
}

git_fixture() { # root git-args...
  [ "$2" = init ] || assert_fixture_repo "$1" || exit 1
  git -C "$1" "${@:2}"
}

new_repo() { # outvar track_kit(0|1) — user .gitignore committed; optionally a tracked _kit/ file
  local repo
  new_root repo
  git_fixture "$repo" init -q || exit 1
  printf 'node_modules/\n' > "$repo/.gitignore"
  if [ "$2" -eq 1 ]; then
    mkdir -p "$repo/_kit"
    echo kept > "$repo/_kit/keep.txt"
  fi
  git_fixture "$repo" add -A || exit 1
  git_fixture "$repo" commit -q -m base || exit 1
  printf -v "$1" '%s' "$repo"
}

run_emit() { # root args... → $OUT, $ERR
  local root="$1"; shift
  assert_fixture_root "$root" || exit 1
  OUT="$FIXTURE_TMPDIR/out"; ERR="$FIXTURE_TMPDIR/err"
  bash "$EMIT_SH" --root "$root" --kit "$KIT" "$@" >"$OUT" 2>"$ERR"
}

has_line() { grep -qxF -- "$2" "$1"; }
lacks_line() { ! grep -qxF -- "$2" "$1"; }

# (a) tracked _kit/
new_repo root 1
check "tracked: install succeeds" run_emit "$root" --answers "$ANSWERS"
check "tracked: install does not add _kit/" lacks_line "$root/.gitignore" '_kit/'
check "tracked: install still adds _memory/work/" has_line "$root/.gitignore" '_memory/work/'
# issue #43: the user removed _kit/ from .gitignore; --upgrade must not bring it back
grep -vxF '_kit/' "$root/.gitignore" > "$FIXTURE_TMPDIR/gi.before"
cp "$FIXTURE_TMPDIR/gi.before" "$root/.gitignore"
check "tracked: dry run succeeds" run_emit "$root" --upgrade --dry-run
check "tracked: dry run reports keep .gitignore" has_line "$OUT" 'keep .gitignore'
check "tracked: upgrade succeeds" run_emit "$root" --upgrade
check "tracked: upgrade leaves .gitignore byte-identical" cmp "$FIXTURE_TMPDIR/gi.before" "$root/.gitignore"

# an existing _kit/ line is never removed
printf '_kit/\n' >> "$root/.gitignore"
cp "$root/.gitignore" "$FIXTURE_TMPDIR/gi.before"
check "tracked: upgrade with existing _kit/ line succeeds" run_emit "$root" --upgrade
check "tracked: existing _kit/ line is kept" cmp "$FIXTURE_TMPDIR/gi.before" "$root/.gitignore"

# (b) untracked _kit/: repo and non-repo both still get the line
new_repo root 0
check "untracked: install succeeds" run_emit "$root" --answers "$ANSWERS"
check "untracked: _kit/ added" has_line "$root/.gitignore" '_kit/'
new_root root
check "non-repo: install succeeds" run_emit "$root" --answers "$ANSWERS"
check "non-repo: _kit/ added" has_line "$root/.gitignore" '_kit/'

# (c) kit-guard partial warnings
WARN='emit: warning: flags.kit_guard is partial on'
TAIL='no edit-blocking hook; run emit.sh --check in CI'
for tracked in 1 0; do
  if [ "$tracked" -eq 1 ]; then state=tracked; else state=gitignored; fi
  new_repo root "$tracked"
  check "$state: kit_guard install succeeds" run_emit "$root" --answers "$KG_ANSWERS"
  for h in copilot codex; do
    check "$state: $h warning says _kit/ is $state" has_line "$ERR" "$WARN $h: $TAIL (_kit/ is $state)"
  done
done

echo
echo "PASS: $pass   FAIL: $fail   SKIP: $skip"
[ "$fail" -eq 0 ]
