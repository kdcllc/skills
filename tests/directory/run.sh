#!/usr/bin/env bash
# Tests for scripts/directory/build.sh, the Claude plugin directory build.
#
# Builds the real repository into a temp directory and checks the layout and
# limits, then checks the refusals on a scratch git repository. Everything lives
# under one mktemp -d directory removed on exit; the repository is never
# modified. Offline. `claude plugin validate` runs only when claude is on PATH.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
BUILD_REL="scripts/directory/build.sh"
LIMIT=5242880

PASS=0
FAIL=0

TMP="$(mktemp -d "${TMPDIR:-/tmp}/directory-tests.XXXXXX")"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
# build.sh makes its own temp files; keep those inside ours too.
export TMPDIR="$TMP"

pass() { echo "PASS $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL $1${2:+ ($2)}"; FAIL=$((FAIL + 1)); }
# check <name> <command...>
check() {
  local name="$1"
  shift
  if "$@"; then pass "$name"; else fail "$name"; fi
}

# run_build <repo> <out-dir>: sets RC, OUT and ERR.
run_build() {
  RC=0
  OUT="$(bash "$1/$BUILD_REL" "$2" 2>"$TMP/err")" || RC=$?
  ERR="$(cat "$TMP/err")"
}

# --- build of the real repository ---
OUTDIR="$TMP/plugin"
run_build "$REPO" "$OUTDIR"
if [[ "$RC" -eq 0 && "$OUT" == "$OUTDIR" ]]; then
  pass "build succeeds and prints the out-dir"
else
  fail "build succeeds and prints the out-dir" "rc=$RC out=$OUT err=$ERR"
fi

same() { [[ -f "$OUTDIR/$2" ]] && cmp -s "$REPO/$1" "$OUTDIR/$2"; }
# build.sh stamps the version, so that one line is compared on its own.
unversioned() { grep -v '^[[:space:]]*"version"[[:space:]]*:' "$1"; }
built="$OUTDIR/.claude-plugin/plugin.json"
if [[ -f "$built" ]] && cmp -s <(unversioned "$REPO/scripts/directory/plugin.json") <(unversioned "$built"); then
  pass "layout: .claude-plugin/plugin.json (apart from version)"
else
  fail "layout: .claude-plugin/plugin.json (apart from version)"
fi
want="1.0.$(git -C "$REPO" rev-list --count HEAD)"
got="$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$built" 2>/dev/null || true)"
check "plugin.json version is $want (got '$got')" test "$got" = "$want"
check "layout: README.md" same scripts/directory/README.md README.md
check "layout: LICENSE" same LICENSE LICENSE
check "layout: PRIVACY.md" same PRIVACY.md PRIVACY.md
check "layout: assets/icon.png" same docs/assets/kdcllc-skills-icon.png assets/icon.png

words="$(wc -w < "$OUTDIR/README.md" 2>/dev/null || echo 0)"
check "README.md has at least 40 words ($words)" test "$words" -ge 40

top="$(cd "$OUTDIR" && ls -A | LC_ALL=C sort | tr '\n' ' ')"
if [[ "$top" == ".claude-plugin LICENSE PRIVACY.md README.md assets skills " ]]; then
  pass "top level holds only the plugin entries (no tests, docs, _memory)"
else
  fail "top level holds only the plugin entries (no tests, docs, _memory)" "$top"
fi

# Skills may carry their own tests/ and docs/ folders; agent files and memory never ship.
banned="$(find "$OUTDIR" \( -name CLAUDE.md -o -name AGENTS.md -o -name _memory \) -print)"
check "no CLAUDE.md, AGENTS.md or _memory at any depth" test -z "$banned"

big="$(find "$OUTDIR" -type f -size +"${LIMIT}"c -print)"
check "no file over 5 MiB" test -z "$big"

skills=0
missing=""
for dir in "$REPO"/skills/*/; do
  name="$(basename "$dir")"
  [[ -n "$(git -C "$REPO" ls-files "skills/$name")" ]] || continue
  skills=$((skills + 1))
  [[ -f "$OUTDIR/skills/$name/SKILL.md" ]] || missing+=" $name"
done
if [[ "$skills" -gt 0 && -z "$missing" ]]; then
  pass "every skill has its SKILL.md ($skills skills)"
else
  fail "every skill has its SKILL.md" "skills=$skills missing:$missing"
fi

# The shipped skill files are exactly the tracked ones present in the tree.
(cd "$REPO" && git ls-files skills/ | while IFS= read -r f; do
  if [[ -f "$f" ]]; then printf '%s\n' "$f"; fi
done) | LC_ALL=C sort > "$TMP/expected"
(cd "$OUTDIR" && find skills -type f) | LC_ALL=C sort > "$TMP/actual"
check "skills/ holds exactly the tracked, present files" cmp -s "$TMP/expected" "$TMP/actual"

if command -v claude >/dev/null 2>&1; then
  if vout="$(claude plugin validate --profile directory --strict "$OUTDIR" 2>&1)"; then
    pass "claude plugin validate --profile directory --strict"
  else
    fail "claude plugin validate --profile directory --strict" "$vout"
  fi
else
  echo "note: claude not on PATH; skipping 'claude plugin validate'"
fi

# --- refusals, on a scratch git repository holding the build inputs ---
SCRATCH="$TMP/scratch"
mkdir -p "$SCRATCH"
(cd "$REPO" && git ls-files -z --cached --others --exclude-standard -- \
  skills scripts/directory LICENSE PRIVACY.md docs/assets/kdcllc-skills-icon.png \
  | while IFS= read -r -d '' f; do
    if [[ -f "$f" ]]; then cp --parents -t "$SCRATCH" "$f"; fi
  done)
commit() {
  git -C "$SCRATCH" add -A
  git -C "$SCRATCH" -c user.name=test -c user.email=test@example.invalid \
    -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q -m "$1"
}
git -C "$SCRATCH" init -q
commit base

run_build "$SCRATCH" "$TMP/scratch-clean"
if [[ "$RC" -eq 0 ]]; then
  pass "control: scratch repository builds"
else
  fail "control: scratch repository builds" "rc=$RC err=$ERR"
fi

# A file of exactly the limit is allowed; 6 MiB is not.
skill="$(basename "$(find "$SCRATCH/skills" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort | head -n 1)")"
head -c "$LIMIT" /dev/zero > "$SCRATCH/skills/$skill/limit.bin"
commit limit
run_build "$SCRATCH" "$TMP/scratch-limit"
if [[ "$RC" -eq 0 && -f "$TMP/scratch-limit/skills/$skill/limit.bin" ]]; then
  pass "a file of exactly 5 MiB builds"
else
  fail "a file of exactly 5 MiB builds" "rc=$RC err=$ERR"
fi

head -c 6291456 /dev/zero > "$SCRATCH/skills/$skill/huge.bin"
commit huge
run_build "$SCRATCH" "$TMP/scratch-huge"
if [[ "$RC" -eq 1 && "$ERR" == *"files over 5 MiB"* && "$ERR" == *"skills/$skill/huge.bin"* \
  && "$ERR" != *limit.bin* && -z "$OUT" ]]; then
  pass "a committed 6 MiB file fails the build by name"
else
  fail "a committed 6 MiB file fails the build by name" "rc=$RC out=$OUT err=$ERR"
fi

# An existing non-empty out-dir is refused and left untouched.
mkdir -p "$TMP/occupied"
echo keep > "$TMP/occupied/marker"
run_build "$REPO" "$TMP/occupied"
if [[ "$RC" -eq 1 && "$ERR" == *"out-dir is not an empty directory"* && -z "$OUT" \
  && "$(ls -A "$TMP/occupied")" == marker && "$(cat "$TMP/occupied/marker")" == keep ]]; then
  pass "a non-empty out-dir is refused and untouched"
else
  fail "a non-empty out-dir is refused and untouched" "rc=$RC out=$OUT err=$ERR"
fi

echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
