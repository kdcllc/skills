#!/usr/bin/env bash
# Behavioral suite: flags.public_listing end to end — manifest persistence (options.public_listing),
# the one stderr note, stdout shape, validation (normal emit and --check-answers), --upgrade from the
# manifest's own answers, and --dry-run ordering — plus mutation proofs that each check bites.
# Scratch roots only; no network; no git history. Answers files are the harness-all-four golden case
# answers with the flag inserted. Structure follows hook-telemetry.sh.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03
unset CURSOR_PROJECT_DIR CLAUDE_PROJECT_DIR
shopt -u patsub_replacement 2>/dev/null || true

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/akpublist.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"

EMIT_SH="${EMIT_SH:-$REPO_ROOT/skills/agent-kit/bin/emit.sh}"
KIT="${EMIT_KIT:-$REPO_ROOT/skills/agent-kit}"
ORIG_KIT="$KIT"
BASE_ALL="$REPO_ROOT/tests/agent-kit/fixtures/emit-golden/cases/harness-all-four/answers.json"

TMP_BASE="$FIXTURE_TMPDIR"
pass=0
fail=0
skip=0
WHY_FILE=""

if command -v jq >/dev/null 2>&1; then HAVE_JQ=1; else HAVE_JQ=0; fi

_suite_cleanup() {
  chmod -R u+rwx "$TMP_BASE" 2>/dev/null
  rm -rf "$TMP_BASE"
}
trap _suite_cleanup EXIT

report() { # report <PASS|FAIL|SKIP> <name> [detail]
  local status="$1" name="$2" detail="${3:-}"
  case "$status" in
    PASS) pass=$((pass + 1)); echo "PASS: $name${detail:+ -- $detail}" ;;
    SKIP) skip=$((skip + 1)); echo "SKIP: $name${detail:+ -- $detail}" ;;
    *)    fail=$((fail + 1)); echo "FAIL: $name${detail:+ -- $detail}" >&2 ;;
  esac
}

if [[ ! -f "$BASE_ALL" ]]; then
  echo "FAIL: fixture missing: $BASE_ALL" >&2
  exit 1
fi

alloc_root() {
  ALLOC_PATH="$(mktemp -d "$TMP_BASE/root.XXXXXX")" || exit 1
  assert_fixture_root "$ALLOC_PATH" || exit 1
}

alloc_path() {
  ALLOC_PATH="$(mktemp "$TMP_BASE/${1}.XXXXXX")"
}

capture_emit_sh() { # root [emit args...] → EMIT_RC, EMIT_STDOUT, EMIT_STDERR
  local root="$1"
  shift
  assert_fixture_root "$root" || exit 1
  alloc_path emit-out
  EMIT_STDOUT="$ALLOC_PATH.out"
  EMIT_STDERR="$ALLOC_PATH.err"
  bash "$EMIT_SH" --root "$root" --kit "$KIT" "$@" >"$EMIT_STDOUT" 2>"$EMIT_STDERR"
  EMIT_RC=$?
}

no() { # record why a check failed; always returns 1
  if [[ -n "$WHY_FILE" ]]; then printf '%s' "$1" > "$WHY_FILE"; fi
  return 1
}

ck() { # ck <label> cmd... — run cmd; on failure record the label and return 1
  local label="$1"
  shift
  if "$@"; then return 0; fi
  no "$label"
}

not() { ! "$@"; }

nlines() { # file → line count (0 when missing)
  if [[ -f "$1" ]]; then wc -l < "$1" | tr -d ' '; else echo 0; fi
}

count_text() { # file fixed-substring → how many lines contain it
  local n
  n="$(grep -cF -- "$2" "$1" 2>/dev/null || true)"
  printf '%s' "${n:-0}"
}

# The exact note, written out here rather than derived from the emitter.
NOTE='emit: note: public listing is on — this repository becomes eligible for the agent-kit Used by page (https://kdcllc.github.io/skills/used-by/) once it is public on GitHub with orchestration-kit.manifest.json committed and found by the weekly code search; a repository on the opt-out list is never listed'
INVALID_MSG='flags.public_listing must be a boolean'

eq_text() { # file text — the file holds exactly <text> plus one trailing newline
  cmp -s <(printf '%s\n' "$2") "$1"
}

make_answers() { # out value — value: absent | true | false | a JSON literal
  jq --arg v "$2" '
    if $v == "absent" then del(.flags.public_listing)
    elif $v == "true" then .flags.public_listing = true
    elif $v == "false" then .flags.public_listing = false
    else .flags.public_listing = ($v | fromjson) end
  ' "$BASE_ALL" > "$1"
}

answers_file() { # value → ALLOC_PATH is a new answers file
  local out
  alloc_path ans
  out="$ALLOC_PATH"
  make_answers "$out" "$1" || return 1
  ALLOC_PATH="$out"
}

mf_of() { printf '%s/orchestration-kit.manifest.json' "$1"; }

# ===========================================================================
# Case 1 — key absent: no manifest key, no line
# ===========================================================================
c1_absent() {
  local ans root
  answers_file absent || { no 'answers file'; return 1; }
  ans="$ALLOC_PATH"
  alloc_root; root="$ALLOC_PATH"
  capture_emit_sh "$root" --answers "$ans"
  ck 'rc 0' test "$EMIT_RC" -eq 0 || return 1
  ck 'no options.public_listing key' jq -e '(.options | has("public_listing")) | not' "$(mf_of "$root")" >/dev/null || return 1
  ck 'no answers flag either' jq -e '(.answers.flags | has("public_listing")) | not' "$(mf_of "$root")" >/dev/null || return 1
  ck 'no note on stderr' test "$(count_text "$EMIT_STDERR" 'public listing')" -eq 0 || return 1
  ck 'no note on stdout' test "$(count_text "$EMIT_STDOUT" 'public listing')" -eq 0 || return 1
  return 0
}

# ===========================================================================
# Case 2 — true: manifest option, exact note, one stdout line
# ===========================================================================
c2_true() {
  local ans root mf
  answers_file true || { no 'answers file'; return 1; }
  ans="$ALLOC_PATH"
  alloc_root; root="$ALLOC_PATH"
  mf="$(mf_of "$root")"
  capture_emit_sh "$root" --answers "$ans"
  ck 'rc 0' test "$EMIT_RC" -eq 0 || return 1
  # Read from options with a JSON parse: answers.flags also holds the flag, so a bare grep proves nothing.
  ck 'options.public_listing is true' jq -e '.options.public_listing == true' "$mf" >/dev/null || return 1
  ck 'answers copy is true too' jq -e '.answers.flags.public_listing == true' "$mf" >/dev/null || return 1
  ck 'exact note once on stderr' test "$(grep -cxF -- "$NOTE" "$EMIT_STDERR")" -eq 1 || return 1
  ck 'note is the only extra stderr line' test "$(grep -c '^emit: note:' "$EMIT_STDERR")" -eq 1 || return 1
  ck 'stdout is exactly one line' test "$(nlines "$EMIT_STDOUT")" -eq 1 || return 1
  ck 'stdout is the summary line' grep -q '^emit: written ' "$EMIT_STDOUT" || return 1
  ck 'note not on stdout' not grep -qF 'public listing' "$EMIT_STDOUT" || return 1
  ck 'note is not counted as a warning' grep -q ' warnings 0 · manifest ' "$EMIT_STDOUT" || return 1
  ck 'no emitted file mentions public listing' not grep -rIlE --exclude=orchestration-kit.manifest.json 'public_listing|public listing' "$root" || return 1
  return 0
}

# ===========================================================================
# Case 3 — false: key false, no line
# ===========================================================================
c3_false() {
  local ans root
  answers_file false || { no 'answers file'; return 1; }
  ans="$ALLOC_PATH"
  alloc_root; root="$ALLOC_PATH"
  capture_emit_sh "$root" --answers "$ans"
  ck 'rc 0' test "$EMIT_RC" -eq 0 || return 1
  ck 'options.public_listing is false' jq -e '.options | has("public_listing") and .public_listing == false' "$(mf_of "$root")" >/dev/null || return 1
  ck 'no note on stderr' test "$(count_text "$EMIT_STDERR" 'public listing')" -eq 0 || return 1
  ck 'stdout is exactly one line' test "$(nlines "$EMIT_STDOUT")" -eq 1 || return 1
  return 0
}

# ===========================================================================
# Case 4 — non-boolean: exit 3 with the message, normal emit and --check-answers
# ===========================================================================
c4_validation() {
  local val mode ans root
  for val in '"yes"' 1; do
    for mode in normal check; do
      answers_file "$val" || { no 'answers file'; return 1; }
      ans="$ALLOC_PATH"
      alloc_root; root="$ALLOC_PATH"
      if [[ "$mode" == check ]]; then
        capture_emit_sh "$root" --check-answers --answers "$ans"
      else
        capture_emit_sh "$root" --answers "$ans"
      fi
      ck "validation rc 3 ($val, $mode)" test "$EMIT_RC" -eq 3 || return 1
      ck "validation message ($val, $mode)" grep -qxF "emit: $INVALID_MSG" "$EMIT_STDERR" || return 1
      ck "no note on invalid ($val, $mode)" test "$(count_text "$EMIT_STDERR" 'public listing is on')" -eq 0 || return 1
      ck "nothing emitted on invalid ($val, $mode)" not test -e "$root/_kit" || return 1
    done
  done
  return 0
}

# ===========================================================================
# Case 5 — --upgrade with the manifest's own answers keeps the option and prints the note again
# ===========================================================================
c5_upgrade() {
  local ans root mf
  answers_file true || { no 'answers file'; return 1; }
  ans="$ALLOC_PATH"
  alloc_root; root="$ALLOC_PATH"
  mf="$(mf_of "$root")"
  capture_emit_sh "$root" --answers "$ans"
  ck 'first emit rc 0' test "$EMIT_RC" -eq 0 || return 1
  capture_emit_sh "$root" --upgrade
  ck 'upgrade rc 0' test "$EMIT_RC" -eq 0 || return 1
  ck 'upgrade keeps options.public_listing true' jq -e '.options.public_listing == true' "$mf" >/dev/null || return 1
  ck 'upgrade prints the exact note once' test "$(grep -cxF -- "$NOTE" "$EMIT_STDERR")" -eq 1 || return 1
  ck 'upgrade stdout is exactly one line' test "$(nlines "$EMIT_STDOUT")" -eq 1 || return 1
  return 0
}

# ===========================================================================
# Case 6 — --dry-run with true: the note after the action list; nothing written
# ===========================================================================
c6_dry_run() {
  local ans root
  answers_file true || { no 'answers file'; return 1; }
  ans="$ALLOC_PATH"
  alloc_root; root="$ALLOC_PATH"
  capture_emit_sh "$root" --answers "$ans" --dry-run
  ck 'dry-run rc 0' test "$EMIT_RC" -eq 0 || return 1
  ck 'dry-run prints the exact note once' test "$(grep -cxF -- "$NOTE" "$EMIT_STDERR")" -eq 1 || return 1
  ck 'note is the last stderr line' test "$(tail -n 1 "$EMIT_STDERR")" = "$NOTE" || return 1
  ck 'action list on stdout' test "$(nlines "$EMIT_STDOUT")" -gt 1 || return 1
  ck 'dry-run writes no manifest' not test -e "$(mf_of "$root")" || return 1
  ck 'dry-run writes no files' test -z "$(find "$root" -type f | head -1)" || return 1
  return 0
}

# ===========================================================================
# Mutation proofs (scratch copies of the kit only)
# ===========================================================================
m_sub() { # m_sub <file> <from> <to> — replace every literal occurrence
  local f="$1" from="$2" to="$3" c r
  c="$(cat "$f"; printf x)"; c="${c%x}"
  r=${c//"$from"/$to}
  printf '%s' "$r" > "$f"
}

mutation_proof() { # mutation_proof <name> <check_spec> <want-label> <file-relative-to-kit> <mutator> [args…]
  local name="$1" check_spec="$2" want="$3" rel="$4" mut="$5" d mkit why got
  shift 5
  if [[ "$HAVE_JQ" -ne 1 ]]; then
    report SKIP "mutation-proof $name" "jq not on PATH"
    return
  fi
  d="$(mktemp -d "$TMP_BASE/mut.XXXXXX")" || { report FAIL "mutation-proof $name" "mktemp failed"; return; }
  assert_fixture_root "$d" || { report FAIL "mutation-proof $name" "bad fixture root"; return; }
  mkit="$d/kit"
  if ! cp -Rp "$ORIG_KIT" "$mkit"; then
    report FAIL "mutation-proof $name" "copy failed"
    rm -rf "$d"
    return
  fi
  "$mut" "$mkit/$rel" "$@"
  if cmp -s "$ORIG_KIT/$rel" "$mkit/$rel"; then
    report FAIL "mutation-proof $name" "the mutation changed nothing"
  elif [[ "$rel" == *.sh ]] && ! bash -n "$mkit/$rel" 2>/dev/null; then
    report FAIL "mutation-proof $name" "the mutant does not parse"
  else
    why="$d/why"
    : > "$why"
    # shellcheck disable=SC2086 # the spec is deliberately word-split into function + arguments
    if ( KIT="$mkit"; EMIT_SH="$mkit/bin/emit.sh"; WHY_FILE="$why"; $check_spec ) >/dev/null 2>&1; then
      report FAIL "mutation-proof $name" "check still passed on the mutated copy"
    else
      got="$(cat "$why")"
      if [[ "$got" == *"$want"* ]]; then
        report PASS "mutation-proof $name" "check failed on: $got"
      else
        report FAIL "mutation-proof $name" "check failed for another reason: [$got] (wanted [$want])"
      fi
    fi
  fi
  rm -rf "$d"
}

run_check() { # run_check <id> <fn> <title>
  local id="$1" fn="$2" title="$3"
  if [[ "$HAVE_JQ" -ne 1 ]]; then
    report SKIP "($id) $title" "jq not on PATH"
    return
  fi
  alloc_path why
  WHY_FILE="$ALLOC_PATH"
  : > "$WHY_FILE"
  if "$fn"; then
    report PASS "($id) $title"
  else
    report FAIL "($id) $title" "failed on: $(cat "$WHY_FILE")"
  fi
}

EMIT_REL='bin/emit.sh'

run_check 1 c1_absent 'flag absent: no options.public_listing key, no note'
run_check 2 c2_true 'flag true: options.public_listing true, exact stderr note once, stdout one line, no warning counted'
run_check 3 c3_false 'flag false: options.public_listing false, no note'
run_check 4 c4_validation '"yes" and 1: exit 3 with the exact message (emit and --check-answers), nothing emitted'
run_check 5 c5_upgrade '--upgrade from manifest answers keeps the option and prints the note again'
run_check 6 c6_dry_run '--dry-run with true: note is the last stderr line, nothing written'

mutation_proof '(2) drop the manifest copy' c2_true 'options.public_listing is true' "$EMIT_REL" m_sub 'MT+="$(jt_sub "$ANSWERS" "${J_US}flags${J_US}public_listing" "${J_US}options${J_US}public_listing")"$'"'"'\n'"'" ': "x"'
mutation_proof '(2) drop the stderr note' c2_true 'exact note once on stderr' "$EMIT_REL" m_sub "printf 'emit: note: public listing is on" ": 'emit: note: public listing is on"
mutation_proof '(2) print the note on stdout' c2_true 'exact note once on stderr' "$EMIT_REL" m_sub "never listed\\n' >&2" "never listed\\n'"
mutation_proof '(3) persist the option under the wrong key' c3_false 'options.public_listing is false' "$EMIT_REL" m_sub '"${J_US}options${J_US}public_listing")"' '"${J_US}options${J_US}public_listingX")"'
mutation_proof '(4) accept a non-boolean' c4_validation 'validation rc 3' "$EMIT_REL" m_sub 'add_problem "flags.public_listing must be a boolean"' ': "flags.public_listing must be a boolean"'
mutation_proof '(5) --upgrade loses the note' c5_upgrade 'upgrade prints the exact note once' "$EMIT_REL" m_sub '  print_summary
  print_public_listing_note' '  print_summary'
mutation_proof '(6) --dry-run loses the note' c6_dry_run 'dry-run prints the exact note once' "$EMIT_REL" m_sub '    print_public_listing_note
    exit 0' '    exit 0'

echo
echo "=== public-listing summary ==="
echo "PASS: $pass   FAIL: $fail   SKIP: $skip"
if ((fail)); then
  echo "RESULT: $fail assertion(s) FAILED"
  exit 1
fi
echo "RESULT: all assertions passed"
exit 0
