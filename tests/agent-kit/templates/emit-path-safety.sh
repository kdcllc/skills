#!/usr/bin/env bash
# Regression test for the emit.sh prune path-traversal guard (Socket finding fix).
#
# A tampered orchestration-kit.manifest.json whose `files` keys are absolute or
# contain a ".." segment must NOT let emit.sh delete anything outside the project
# root, while a well-formed kit-owned entry is still pruned normally.
#
# Proof shape (all in throwaway temp roots, hermetic, trap-cleaned):
#   1. Real install via emit --answers produces a valid manifest (embeds answers).
#   2. Plant victim files OUTSIDE the root (one level above) and record real sha256.
#   3. Tamper the manifest's `files` map with:
#        - a kit-owned-looking traversal key   "_kit/../../<victim>"  (escapes root)
#        - an absolute key                      "/abs/path/<victim>"
#        - a legitimate kit-owned in-root key   "_kit/stale-control.sh" (control)
#      each carrying the matching recorded hash.
#   4. Run emit --upgrade (manifest-driven; the prune path executes).
#   5. Assert: both victims survive, both unsafe paths warned, and the control
#      file IS pruned (so the guard did not over-reject and break normal prune).
#
# The guard is load-bearing: against a pre-guard emit.sh the traversal victim is
# deleted (true-negative demonstrated in the goal's criteria-evidence.md, Task 04).
#
# Auto-discovered by run-all.sh (tests/agent-kit/templates/*.sh glob) — no
# registration edit needed. Exits non-zero with a clear message on any failure.
set -u

printf 'bash: %s\n' "$BASH_VERSION"

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/emitpathsafety.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"

BASH="${BASH:-bash}"
case "$BASH" in */*) ;; *) BASH="$(command -v "$BASH" || echo bash)" ;; esac
EMIT_SH="${EMIT_SH:-$REPO_ROOT/skills/agent-kit/bin/emit.sh}"
case "$EMIT_SH" in /*) ;; *) EMIT_SH="$REPO_ROOT/$EMIT_SH" ;; esac
KIT="$REPO_ROOT/skills/agent-kit"
ANSWERS_SRC="$REPO_ROOT/tests/agent-kit/fixtures/emit-golden/cases/self/answers.json"

trap 'rm -rf "$FIXTURE_TMPDIR"' EXIT

fail=0
fatal() { echo "FAIL: $*" >&2; exit 1; }
check() { # desc  test-expr-result(0/1 via caller)
  if [ "$1" -eq 0 ]; then
    echo "PASS: $2"
  else
    echo "FAIL: $2" >&2
    fail=1
  fi
}

# Portable sha256 of a file's bytes, matching emit's own selection order.
if command -v sha256sum >/dev/null 2>&1; then
  sha_file() { sha256sum < "$1" | cut -d' ' -f1; }
elif command -v shasum >/dev/null 2>&1; then
  sha_file() { shasum -a 256 < "$1" | cut -d' ' -f1; }
else
  fatal "neither sha256sum nor shasum found on PATH"
fi

[ -f "$EMIT_SH" ] || fatal "emit.sh not found: $EMIT_SH"
[ -f "$ANSWERS_SRC" ] || fatal "install answers fixture not found: $ANSWERS_SRC"

# Self-contained working area under the guarded temp dir.
WORK="$(mktemp -d "$FIXTURE_TMPDIR/work.XXXXXX")" || exit 1
assert_fixture_root "$WORK" || exit 1
ROOT="$WORK/proj"
mkdir -p "$ROOT"
assert_fixture_root "$ROOT" || exit 1
ANSWERS="$WORK/answers.json"
cp "$ANSWERS_SRC" "$ANSWERS"

# 1. Real install → valid manifest with embedded answers.
if ! "$BASH" "$EMIT_SH" --root "$ROOT" --kit "$KIT" --answers "$ANSWERS" >"$WORK/install.out" 2>"$WORK/install.err"; then
  echo "--- install stderr ---" >&2; cat "$WORK/install.err" >&2
  fatal "install emit run failed"
fi
MANIFEST="$ROOT/orchestration-kit.manifest.json"
[ -f "$MANIFEST" ] || fatal "install produced no manifest"
grep -q '"files"' "$MANIFEST" || fatal "manifest has no files map"

# 2. Victims OUTSIDE the root (one level above = $WORK), real hashes recorded.
VICTIM_TRAVERSE="$WORK/victim-traverse.txt"
VICTIM_ABS="$WORK/victim-abs.txt"
printf 'TRAVERSE-VICTIM-DO-NOT-DELETE\n' > "$VICTIM_TRAVERSE"
printf 'ABS-VICTIM-DO-NOT-DELETE\n' > "$VICTIM_ABS"
H_TRAVERSE="$(sha_file "$VICTIM_TRAVERSE")"
H_ABS="$(sha_file "$VICTIM_ABS")"

# 3b. Control: a legitimate kit-owned, in-root file that is NOT re-emitted, so a
#     working prune must delete it on upgrade.
CONTROL="$ROOT/_kit/stale-control.sh"
printf 'STALE-KIT-OWNED-CONTROL\n' > "$CONTROL"
H_CONTROL="$(sha_file "$CONTROL")"

# 3a. Tamper the manifest files map: inject the two unsafe keys + the control key,
#     each with its matching recorded hash, right after the "files": { line.
INSERT="    \"_kit/../../victim-traverse.txt\": \"$H_TRAVERSE\",
    \"$VICTIM_ABS\": \"$H_ABS\",
    \"_kit/stale-control.sh\": \"$H_CONTROL\","
awk -v ins="$INSERT" '
  f==0 && /"files"[[:space:]]*:[[:space:]]*\{/ { print; print ins; f=1; next }
  { print }
' "$MANIFEST" > "$MANIFEST.tmp" || fatal "manifest tamper failed"
mv "$MANIFEST.tmp" "$MANIFEST"
grep -q 'victim-traverse.txt' "$MANIFEST" || fatal "manifest tamper did not take"

# 4. Upgrade (manifest-driven; the prune path runs).
UP_RC=0
"$BASH" "$EMIT_SH" --root "$ROOT" --kit "$KIT" --upgrade >"$WORK/upgrade.out" 2>"$WORK/upgrade.err" || UP_RC=$?
check "$([ "$UP_RC" -eq 0 ] && echo 0 || echo 1)" "emit --upgrade with tampered manifest exits 0 (rc=$UP_RC)"

# 5. Assertions.
[ -f "$VICTIM_TRAVERSE" ]; check "$?" "traversal victim survives the prune (_kit/../../ did not escape root)"
[ -f "$VICTIM_ABS" ];      check "$?" "absolute-key victim survives the prune"
[ ! -f "$CONTROL" ];       check "$?" "legitimate kit-owned in-root file IS pruned (guard did not over-reject)"

if grep -Fq "_kit/../../victim-traverse.txt" "$WORK/upgrade.err" \
   && grep -q "unsafe manifest path" "$WORK/upgrade.err"; then
  check 0 "run warned about the rejected traversal path"
else
  check 1 "run warned about the rejected traversal path"
fi
if grep -Fq "$VICTIM_ABS" "$WORK/upgrade.err" \
   && grep -q "unsafe manifest path" "$WORK/upgrade.err"; then
  check 0 "run warned about the rejected absolute path"
else
  check 1 "run warned about the rejected absolute path"
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "RESULT: emit prune path-traversal guard holds"
  exit 0
fi
echo "--- upgrade stderr ---" >&2
cat "$WORK/upgrade.err" >&2
echo "RESULT: emit path-safety checks FAILED" >&2
exit 1
