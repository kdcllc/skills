#!/usr/bin/env bash
# Tests for scripts/checks/commercial.sh.
#
# Each case runs on its own scratch copy of the files the guard reads, under one
# mktemp -d directory removed on exit. The repository is never modified. A
# mutation case must exit 1 with exactly the expected number of error lines, so a
# case cannot pass because of an unrelated failure. Offline; bash and coreutils.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
GUARD_REL="scripts/checks/commercial.sh"
HERO="docs/assets/agent-kit-hero.gif"
URL="https://kingdavidconsulting.com/agent-kit"
PLUGIN="scripts/directory/plugin.json"
ICON="docs/assets/kdcllc-skills-icon.png"
LIMIT=5242880

PASS=0
FAIL=0

TMP="$(mktemp -d "${TMPDIR:-/tmp}/commercial-tests.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

pass() { echo "PASS $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL $1${2:+ ($2)}"; FAIL=$((FAIL + 1)); }

WAITLIST_FILES=(
  README.md COMMERCIAL.md SUPPORT.md docs/teams.md docs/case-studies/index.md
  skills/agent-kit/README.md .claude-plugin/marketplace.json
  .cursor-plugin/marketplace.json .cursor-plugin/plugin.json
)

PRISTINE="$TMP/pristine"
mkdir -p "$PRISTINE"
(cd "$REPO" && cp --parents -t "$PRISTINE" "$GUARD_REL" "${WAITLIST_FILES[@]}" \
  .github/FUNDING.yml "$HERO" LICENSE "$PLUGIN" PRIVACY.md "$ICON")
cp "$REPO"/docs/case-studies/*.md "$PRISTINE/docs/case-studies/"

n=0
# run_guard <mutation-function> [args...]: sets RC, OUT and ERR for a fresh copy.
run_guard() {
  n=$((n + 1))
  local d="$TMP/case-$n"
  cp -R "$PRISTINE" "$d"
  (cd "$d" && "$@")
  RC=0
  OUT="$(bash "$d/$GUARD_REL" "$d" 2>"$TMP/err")" || RC=$?
  ERR="$(cat "$TMP/err")"
}

# bad <name> <error-line-count> <expected-substring> <mutation> [args...]
bad() {
  local name="$1" count="$2" expect="$3" lines
  shift 3
  run_guard "$@"
  lines="$(grep -c '^error: commercial: ' "$TMP/err" || true)"
  if [[ "$RC" -ne 1 ]]; then
    fail "$name" "expected exit 1, got $RC"
  elif [[ "$ERR" != *"error: commercial: $expect"* ]]; then
    fail "$name" "stderr lacks '$expect': $ERR"
  elif [[ "$lines" -ne "$count" ]]; then
    fail "$name" "expected $count error line(s), got $lines: $ERR"
  elif [[ "$OUT" == *"commercial: OK"* ]]; then
    fail "$name" "printed OK while failing"
  else
    pass "$name"
  fi
}

# good <name> <mutation> [args...]
good() {
  local name="$1"
  shift
  run_guard "$@"
  if [[ "$RC" -eq 0 && "$OUT" == "commercial: OK" && -z "$ERR" ]]; then
    pass "$name"
  else
    fail "$name" "rc=$RC out=$OUT err=$ERR"
  fi
}

remove() { rm "$1"; }
append() { printf '%s\n' "$2" >> "$1"; }
# Fails the case setup if the edit changed nothing.
edit() {
  cp "$1" "$1.orig"
  sed "$2" "$1.orig" > "$1"
  if cmp -s "$1" "$1.orig"; then echo "vacuous edit: $1 $2" >&2; exit 1; fi
  rm "$1.orig"
}
hero_size() {
  local have
  have="$(wc -c < "$HERO")"
  head -c "$(($1 - have))" /dev/zero >> "$HERO"
  [[ "$(wc -c < "$HERO")" -eq "$1" ]]
}

# sized <path> <bytes>: create a file of exactly that size.
sized() {
  mkdir -p "$(dirname "$1")"
  head -c "$2" /dev/zero > "$1"
  [[ "$(wc -c < "$1")" -eq "$2" ]]
}
# Git-mode setups: the copy becomes a work tree with an over-limit file.
tracked() { git init -q . && sized "$1" "$((LIMIT + 1))" && git add -A; }
untracked() { git init -q . && git add -A && sized "$1" "$((LIMIT + 1))"; }
deleted() {
  tracked "$1" && rm "$1" && git ls-files --error-unmatch "$1" >/dev/null
}

# True negatives.
good "clean copy passes" true
good "non-price dollar and pricing wording passes" append COMMERCIAL.md 'Free. Contact for pricing: $HOME ${1} $ 5'
good "hero of exactly 2097152 bytes passes" hero_size 2097152

# (a) required files
bad "a: GIF deleted" 1 "missing required file: $HERO" remove "$HERO"
bad "a: FUNDING.yml deleted" 1 "missing required file: .github/FUNDING.yml" remove .github/FUNDING.yml
# These four also carry the waitlist URL, so (b) reports them too.
for f in COMMERCIAL.md SUPPORT.md docs/teams.md docs/case-studies/index.md; do
  bad "a: $f deleted" 2 "missing required file: $f" remove "$f"
done

# (b) waitlist URL
for f in "${WAITLIST_FILES[@]}"; do
  bad "b: URL stripped from $f" 1 "$f: waitlist URL not found" edit "$f" "s#$URL##g"
done
bad "b: URL with a longer slug" 1 "docs/teams.md: waitlist URL not found" \
  edit docs/teams.md "s#$URL#$URL-old#g"

# (c) prices
for f in README.md COMMERCIAL.md SUPPORT.md docs/teams.md docs/case-studies/index.md \
  docs/case-studies/fin-app.md docs/case-studies/methodology.md; do
  bad "c: price in $f" 1 "$f: price found" append "$f" 'Sprint: $7,500'
done

# (d) funding sources
bad "d: sponsor name changed" 1 ".github/FUNDING.yml: expected 'github: [kdcllc]'" \
  edit .github/FUNDING.yml 's/^github: \[kdcllc\]/github: [someone-else]/'
bad "d: coffee URL changed" 1 ".github/FUNDING.yml: expected the Buy Me a Coffee custom URL" \
  edit .github/FUNDING.yml 's/vyve0og/someoneelse/'

# (e) hero GIF
bad "e: GIF one byte over the limit" 1 "$HERO: larger than 2097152 bytes" hero_size 2097153
bad "e: GIF87a magic" 1 "$HERO: not a GIF89a file" edit "$HERO" '1s/^GIF89a/GIF87a/'

# (f) license
bad "f: LICENSE first line changed" 1 "LICENSE: first line must be 'MIT License'" \
  edit LICENSE '1s/.*/Proprietary License/'

# (g) 5 MiB file limit, outside a git work tree
good "g: file of exactly $LIMIT bytes passes" sized docs/big.bin "$LIMIT"
bad "g: file one byte over the limit" 1 "docs/big.bin: $((LIMIT + 1)) bytes" \
  sized docs/big.bin "$((LIMIT + 1))"
bad "g: large file in a dot directory" 1 ".github/big.bin: $((LIMIT + 1)) bytes" \
  sized .github/big.bin "$((LIMIT + 1))"
good "g: large file under .git/ is ignored" sized sub/.git/big.bin "$((LIMIT + 1))"

# (g) inside a git work tree: only tracked files that exist are checked
bad "g: tracked large file" 1 "big file.bin: $((LIMIT + 1)) bytes" tracked "big file.bin"
good "g: untracked large file is ignored" untracked big.bin
good "g: large file deleted but still indexed is skipped" deleted big.bin

# (h) plugin directory build sources
bad "h: plugin.json deleted" 1 "missing required file: $PLUGIN" remove "$PLUGIN"
bad "h: license changed" 1 "$PLUGIN: expected \"license\": \"MIT\"" \
  edit "$PLUGIN" 's/"MIT"/"Apache-2.0"/'
bad "h: icon path changed" 1 "$PLUGIN: expected \"icon\"" \
  edit "$PLUGIN" 's#\./assets/icon\.png#./icon.png#'
bad "h: privacyPolicyUrl changed" 1 "$PLUGIN: expected a privacyPolicyUrl" \
  edit "$PLUGIN" 's#/PRIVACY\.md"#/PRIVACY.html"#'
bad "h: PRIVACY.md deleted" 1 "missing required file: PRIVACY.md" remove PRIVACY.md
bad "h: icon deleted" 1 "missing required file: $ICON" remove "$ICON"
bad "h: icon not a PNG" 1 "$ICON: not a PNG file" edit "$ICON" '1s/PNG/JPG/'

echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
