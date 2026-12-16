#!/usr/bin/env bash
# Guard: emit.sh --upgrade warns (warn-only) when a 2.6.x install's stored answers carry
# scaffold.frontier thin (2.6.0's answers template wrote it).
#   positive: 2.6.x manifest + thin, --upgrade -> the one warning line, exit 0
#   negative: kitVersion 2.7.0 / 1.0.0, scaffold absent, frontier full, no --upgrade, fresh emit
#   identity: exit code, emitted tree and manifest match the same upgrade without the warning
# No network, no LLM. Override EMIT_SH for mutation testing. Nothing is written in the live repo.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/upgscaf.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"

EMIT_SH="${EMIT_SH:-$REPO_ROOT/skills/agent-kit/bin/emit.sh}"
KIT="${EMIT_KIT:-$REPO_ROOT/skills/agent-kit}"
FIXTURE="$REPO_ROOT/tests/agent-kit/fixtures/self-answers.json"
WARN="warning: scaffold.frontier is thin from a 2.6.x install; 2.7.0 now emits the short thin prompts (2.6.0's answers template wrote this value) - set scaffold.frontier to full or remove scaffold to keep the full prompts; see reference/freehand.md"

trap 'rm -rf "$FIXTURE_TMPDIR"' EXIT

pass=0; fail=0
report() {
  case "$1" in
    PASS) pass=$((pass + 1)); echo "PASS: $2" ;;
    *)    fail=$((fail + 1)); echo "FAIL: $2${3:+ -- $3}" >&2 ;;
  esac
}

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not on PATH"; exit 0
fi

# answers <thin|full|none> <out>
answers() {
  if [ "$1" = none ]; then jq 'del(.scaffold)' "$FIXTURE" > "$2"
  else jq --arg s "$1" '.scaffold = {"frontier": $s}' "$FIXTURE" > "$2"; fi
}

# seed <root> <answers> <kitVersion>: emit, then rewrite the manifest kitVersion
seed() {
  mkdir -p "$1"; assert_fixture_root "$1" || exit 1
  bash "$EMIT_SH" --root "$1" --kit "$KIT" --answers "$2" >/dev/null 2>&1 || { echo "seed emit failed" >&2; exit 1; }
  jq --arg v "$3" '.kitVersion = $v' "$1/orchestration-kit.manifest.json" > "$1/m.tmp" \
    && mv "$1/m.tmp" "$1/orchestration-kit.manifest.json"
}

# run <root> <errfile> <emit args...> -> RC
run() {
  local root="$1" err="$2"; shift 2
  bash "$EMIT_SH" --root "$root" --kit "$KIT" "$@" >/dev/null 2>"$err"
  RC=$?
}
count() { grep -cxF "emit: $WARN" "$1"; }
any() { grep -cF 'scaffold.frontier is thin from a 2.6.x install' "$1"; }

A_THIN="$FIXTURE_TMPDIR/thin.json"; A_FULL="$FIXTURE_TMPDIR/full.json"; A_NONE="$FIXTURE_TMPDIR/none.json"
answers thin "$A_THIN"; answers full "$A_FULL"; answers none "$A_NONE"
n=0
newroot() { n=$((n + 1)); R="$FIXTURE_TMPDIR/r$n"; }

# positive
newroot; seed "$R" "$A_THIN" 2.6.0; run "$R" "$FIXTURE_TMPDIR/e1" --upgrade
if [ "$RC" -eq 0 ] && [ "$(count "$FIXTURE_TMPDIR/e1")" = 1 ]; then report PASS "positive: 2.6.0 + thin + --upgrade warns once, exit 0"
else report FAIL "positive: 2.6.0 + thin + --upgrade warns once" "rc=$RC count=$(count "$FIXTURE_TMPDIR/e1")"; fi

# negatives
neg() { # name root errfile
  if [ "$RC" -eq 0 ] && [ "$(any "$3")" = 0 ]; then report PASS "$1"; else report FAIL "$1" "rc=$RC"; fi
}
for v in 2.7.0 1.0.0; do
  newroot; seed "$R" "$A_THIN" "$v"; run "$R" "$FIXTURE_TMPDIR/e$n" --upgrade
  neg "negative: kitVersion $v stays silent" "$R" "$FIXTURE_TMPDIR/e$n"
done
newroot; seed "$R" "$A_NONE" 2.6.0; run "$R" "$FIXTURE_TMPDIR/e$n" --upgrade
neg "negative: scaffold absent stays silent" "$R" "$FIXTURE_TMPDIR/e$n"
newroot; seed "$R" "$A_FULL" 2.6.0; run "$R" "$FIXTURE_TMPDIR/e$n" --upgrade
neg "negative: frontier full stays silent" "$R" "$FIXTURE_TMPDIR/e$n"
newroot; seed "$R" "$A_THIN" 2.6.0; run "$R" "$FIXTURE_TMPDIR/e$n" --answers "$A_THIN" --force
neg "negative: 2.6.0 manifest + thin answers without --upgrade stays silent" "$R" "$FIXTURE_TMPDIR/e$n"
newroot; mkdir -p "$R"; assert_fixture_root "$R" || exit 1; run "$R" "$FIXTURE_TMPDIR/e$n" --answers "$A_THIN"
neg "negative: fresh emit with explicit thin stays silent" "$R" "$FIXTURE_TMPDIR/e$n"

# identity: 2.6.0 (warns) vs 2.7.0 (silent), same stored thin answers
newroot; RA="$R"; seed "$RA" "$A_THIN" 2.6.0; run "$RA" "$FIXTURE_TMPDIR/ia" --upgrade; RCA=$RC
newroot; RB="$R"; seed "$RB" "$A_THIN" 2.7.0; run "$RB" "$FIXTURE_TMPDIR/ib" --upgrade; RCB=$RC
if [ "$RCA" -eq "$RCB" ] && diff -r "$RA" "$RB" >/dev/null 2>&1; then
  report PASS "identity: warning run matches silent run (exit code, tree, manifest)"
else
  report FAIL "identity: warning run matches silent run" "rcA=$RCA rcB=$RCB $(diff -r "$RA" "$RB" 2>&1 | head -3)"
fi

echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
