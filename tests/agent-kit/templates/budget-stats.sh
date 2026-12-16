#!/usr/bin/env bash
# Guard: _kit/budget-stats.sh (dispatch-budget statistics tool).
#
# Builds throwaway orchestration logs in mktemp roots and runs the tool (override with
# TOOL_SH for mutation testing) over them:
#   (a) the task-06 fixture: values, tab-separated 11 fields, `-` suggestions below 20 samples
#   (b) nearest-rank percentiles
#   (c) per-column `-` rule: suggest_context_cap on n, suggest_budget_tokens on work_n (19 vs 20)
#   (d) >= 20 samples: ceil(1.5 * p90 / 1000) * 1000 rounding (including an exact multiple)
#   (e) exit 2 (unknown flag, missing value) and exit 4 (no log)
#   (f) --goal filtering (single, repeated, unknown), all goals by default
#   (g) n/a and missing outcomes are skipped for token columns only
#   (h) tier mapping; `other` is counted but never gets suggestions
#   (i) emitted as _kit/budget-stats.sh (executable) with a .cmd launcher, same output
# No network, no LLM. The tool writes nothing.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/budgetstats.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"

KIT="$REPO_ROOT/skills/agent-kit"
TOOL_SH="${TOOL_SH:-$KIT/templates/tools/budget-stats.sh}"
EMIT_SH="${EMIT_SH:-$KIT/bin/emit.sh}"
FIXTURE="$REPO_ROOT/tests/agent-kit/fixtures/self-answers.json"

trap 'rm -rf "$FIXTURE_TMPDIR"' EXIT

pass=0; fail=0
report() { # report <PASS|FAIL> <name> [detail]
  local status="$1" name="$2" detail="${3:-}"
  case "$status" in
    PASS) pass=$((pass + 1)); echo "PASS: $name" ;;
    *)    fail=$((fail + 1)); echo "FAIL: $name${detail:+ -- $detail}" >&2 ;;
  esac
}
eq() { # eq <name> <expected> <actual>
  if [[ "$2" == "$3" ]]; then report PASS "$1"; else report FAIL "$1" "expected [$2] got [$3]"; fi
}

new_root() { ROOT="$(mktemp -d "$FIXTURE_TMPDIR/root.XXXXXX")" || exit 1; assert_fixture_root "$ROOT" || exit 1; }

# add_spawn <root> <goal> <nn> <agent> <context_chars> <work|n/a|none>
add_spawn() {
  local log="$1/_memory/work/goals/$2/orchestration-log.md"
  mkdir -p "${log%/*}"
  {
    printf '### 2026-09-03T10:00:00Z — SPAWN %s (phase 4) [#%s]\n' "$4" "$3"
    printf -- '- agent: %s · model requested: m\n' "$4"
    printf -- '- context: ctx.md · context_chars: %s\n' "$5"
    if [[ "$6" != none ]]; then
      printf -- '- OUTCOME [#%s]: PASS · model reported: m · work_read_chars: 0 · work_est_tokens: %s · running work: 0\n' "$3" "$6"
    fi
    printf '\n'
  } >> "$log"
}

# run_tool <args...> → OUT (stdout), RC; stderr discarded to ERRF
ERRF="$FIXTURE_TMPDIR/stderr"
run_tool() { OUT="$(bash "$TOOL_SH" "$@" 2>"$ERRF")"; RC=$?; }
line_of() { printf '%s\n' "$OUT" | awk -F'\t' -v t="$1" '$1 == t' | tr '\t' ' '; }

# ---------------------------------------------------------------------------
# (a) task-06 fixture
# ---------------------------------------------------------------------------
new_root; R1="$ROOT"
add_spawn "$R1" g1 01 evaluator 1000 100
add_spawn "$R1" g1 02 evaluator 2000 200
add_spawn "$R1" g1 03 evaluator 3000 n/a
add_spawn "$R1" g1 04 terminal 500 50
before="$(find "$R1" -type f -exec cksum {} + | sort)"
run_tool --root "$R1"
eq "(a) exit 0 on the fixture" 0 "$RC"
eq "(a) header line names the 11 columns" \
  "tier n context_p50 context_p90 context_max work_n work_p50 work_p90 work_max suggest_context_cap suggest_budget_tokens" \
  "$(printf '%s\n' "$OUT" | head -n1 | tr '\t' ' ')"
eq "(a) frontier line" "frontier 3 2000 3000 3000 2 100 200 200 - -" "$(line_of frontier)"
eq "(a) fast line (n=1, one numeric outcome)" "fast 1 500 500 500 1 50 50 50 - -" "$(line_of fast)"
eq "(a) light line is all-empty" "light 0 - - - 0 - - - - -" "$(line_of light)"
eq "(a) tier order frontier, light, fast, other" "frontier light fast other" \
  "$(printf '%s\n' "$OUT" | tail -n +2 | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
eq "(a) every line has 11 tab-separated fields" "11" \
  "$(printf '%s\n' "$OUT" | awk -F'\t' '{print NF}' | sort -u | tr '\n' ' ' | sed 's/ $//')"
eq "(a) the tool writes nothing under the root" "$before" "$(find "$R1" -type f -exec cksum {} + | sort)"

# ---------------------------------------------------------------------------
# (b) nearest-rank percentiles: 10 values 100..1000 -> p50 = 500, p90 = 900
# ---------------------------------------------------------------------------
new_root; R2="$ROOT"
for i in 1 2 3 4 5 6 7 8 9 10; do add_spawn "$R2" g1 "$(printf '%02d' "$i")" implementer "$((i * 100))" "$((i * 10))"; done
run_tool --root "$R2"
eq "(b) nearest-rank p50/p90/max over 10 values" "light 10 500 900 1000 10 50 90 100 - -" "$(line_of light)"

# ---------------------------------------------------------------------------
# (c)/(d) >= 20 samples
# ---------------------------------------------------------------------------
new_root; R3="$ROOT"   # 21 spawns, ctx 100..2100, only 3 numeric outcomes
for i in $(seq 1 21); do
  w=n/a; [[ "$i" -le 3 ]] && w="$((i * 100))"
  add_spawn "$R3" g1 "$(printf '%02d' "$i")" evaluator "$((i * 100))" "$w"
done
run_tool --root "$R3"
# p90 rank = ceil(0.9*21) = 19 -> 1900; 1.5*1900 = 2850 -> 3000
eq "(c) n=21 gives suggest_context_cap, work_n=3 keeps suggest_budget_tokens '-'" \
  "frontier 21 1100 1900 2100 3 200 300 300 3000 -" "$(line_of frontier)"

new_root; R4="$ROOT"   # 19 samples -> '-' for both
for i in $(seq 1 19); do add_spawn "$R4" g1 "$(printf '%02d' "$i")" evaluator "$((i * 100))" "$((i * 1000))"; done
run_tool --root "$R4"
eq "(c) n=19 and work_n=19 are one short: both suggestions '-'" \
  "frontier 19 1000 1800 1900 19 10000 18000 19000 - -" "$(line_of frontier)"

new_root; R5="$ROOT"   # 20 samples, work 1000..20000 -> p90 = rank 18 = 18000 -> 27000 exactly
for i in $(seq 1 20); do add_spawn "$R5" g1 "$(printf '%02d' "$i")" implementer "$((i * 100))" "$((i * 1000))"; done
run_tool --root "$R5"
# ctx p90 = rank 18 = 1800 -> 2700 -> 3000; work 18000*1.5 = 27000 exact multiple stays 27000
eq "(d) n=20 / work_n=20 give both suggestions with ceil-to-1000 rounding" \
  "light 20 1000 1800 2000 20 10000 18000 20000 3000 27000" "$(line_of light)"

# ---------------------------------------------------------------------------
# (e) exit codes
# ---------------------------------------------------------------------------
EMPTY="$FIXTURE_TMPDIR/empty"; mkdir -p "$EMPTY"
run_tool --root "$EMPTY"; eq "(e) empty root exits 4" 4 "$RC"
mkdir -p "$EMPTY/_memory/work/goals/none"
run_tool --root "$EMPTY"; eq "(e) goals dir without a log exits 4" 4 "$RC"
run_tool --bogus; eq "(e) unknown flag exits 2" 2 "$RC"
run_tool --root; eq "(e) --root without a value exits 2" 2 "$RC"
run_tool --root "$R1" --goal; eq "(e) --goal without a value exits 2" 2 "$RC"
check_err() { grep -q "budget-stats" "$ERRF"; }
run_tool --bogus; if check_err; then report PASS "(e) usage error names the tool on stderr"; else report FAIL "(e) usage error names the tool on stderr"; fi
eq "(e) usage error prints nothing on stdout" "" "$OUT"

# ---------------------------------------------------------------------------
# (f) --goal filtering; ids collide across goals but are keyed per log
# ---------------------------------------------------------------------------
new_root; R6="$ROOT"
add_spawn "$R6" alpha 01 evaluator 1000 100
add_spawn "$R6" alpha 02 evaluator 3000 300
add_spawn "$R6" beta 01 evaluator 5000 500
add_spawn "$R6" gamma 01 terminal 700 70
run_tool --root "$R6"
eq "(f) default reads all goals (n=3 frontier, ids [#01] do not collide)" "frontier 3 3000 5000 5000 3 300 500 500 - -" "$(line_of frontier)"
run_tool --root "$R6" --goal alpha
eq "(f) --goal alpha limits to that log" "frontier 2 1000 3000 3000 2 100 300 300 - -" "$(line_of frontier)"
eq "(f) --goal alpha excludes the fast spawn of gamma" "fast 0 - - - 0 - - - - -" "$(line_of fast)"
run_tool --root "$R6" --goal alpha --goal gamma
eq "(f) repeated --goal reads both logs (frontier)" "frontier 2 1000 3000 3000 2 100 300 300 - -" "$(line_of frontier)"
eq "(f) repeated --goal reads both logs (fast)" "fast 1 700 700 700 1 70 70 70 - -" "$(line_of fast)"
run_tool --root "$R6" --goal nosuch; eq "(f) unknown goal only exits 4" 4 "$RC"
run_tool --root "$R6" --goal nosuch --goal beta
eq "(f) unknown goal alongside a real one still reads the real one" "frontier 1 5000 5000 5000 1 500 500 500 - -" "$(line_of frontier)"

# ---------------------------------------------------------------------------
# (g) n/a and missing outcomes skip the token columns only
# ---------------------------------------------------------------------------
new_root; R7="$ROOT"
add_spawn "$R7" g1 01 test-writer 1000 400
add_spawn "$R7" g1 02 test-writer 2000 n/a
add_spawn "$R7" g1 03 test-writer 3000 none
run_tool --root "$R7"
eq "(g) n counts all spawns with context; work_n only numeric outcomes" "light 3 2000 3000 3000 1 400 400 400 - -" "$(line_of light)"

# ---------------------------------------------------------------------------
# (h) tier mapping and `other`
# ---------------------------------------------------------------------------
new_root; R8="$ROOT"
n=0
for a in evaluator qa-evaluator diagnostician implementer test-writer evidence-collector terminal; do
  n=$((n + 1)); add_spawn "$R8" g1 "$(printf '%02d' "$n")" "$a" 100 10
done
for i in $(seq 1 25); do add_spawn "$R8" g1 "$((100 + i))" mystery 100 10; done
run_tool --root "$R8"
eq "(h) evaluator, qa-evaluator, diagnostician -> frontier" "frontier 3" "$(line_of frontier | cut -d' ' -f1-2)"
eq "(h) implementer, test-writer, evidence-collector -> light" "light 3" "$(line_of light | cut -d' ' -f1-2)"
eq "(h) terminal -> fast" "fast 1" "$(line_of fast | cut -d' ' -f1-2)"
eq "(h) an unknown agent is counted under other and never gets suggestions" "other 25 100 100 100 25 10 10 10 - -" "$(line_of other)"

# ---------------------------------------------------------------------------
# (i) emitted with launcher
# ---------------------------------------------------------------------------
new_root; RE="$ROOT"
if bash "$EMIT_SH" --root "$RE" --kit "$KIT" --answers "$FIXTURE" >/dev/null 2>&1; then
  if [[ -x "$RE/_kit/budget-stats.sh" ]]; then report PASS "(i) emitted _kit/budget-stats.sh is executable"; else report FAIL "(i) emitted _kit/budget-stats.sh is executable"; fi
  if cmp -s "$RE/_kit/budget-stats.sh" "$KIT/templates/tools/budget-stats.sh"; then report PASS "(i) emitted tool is a single copy of the template"; else report FAIL "(i) emitted tool is a single copy of the template"; fi
  if cmp -s "$RE/_kit/budget-stats.cmd" "$KIT/templates/tools/bash-launcher.cmd"; then report PASS "(i) _kit/budget-stats.cmd is the canonical launcher"; else report FAIL "(i) _kit/budget-stats.cmd is the canonical launcher"; fi
  if grep -qF '"_kit/budget-stats.sh"' "$RE/orchestration-kit.manifest.json" && grep -qF '"_kit/budget-stats.cmd"' "$RE/orchestration-kit.manifest.json"; then
    report PASS "(i) manifest lists budget-stats.sh and budget-stats.cmd"
  else report FAIL "(i) manifest lists budget-stats.sh and budget-stats.cmd"; fi
  eq "(i) the emitted tool reproduces the fixture result" "frontier 3 2000 3000 3000 2 100 200 200 - -" \
    "$(bash "$RE/_kit/budget-stats.sh" --root "$R1" 2>/dev/null | awk -F'\t' '$1=="frontier"' | tr '\t' ' ')"
else
  report FAIL "(i) precondition: emit succeeded"
fi

echo
echo "=== budget-stats summary ==="
echo "PASS: $pass   FAIL: $fail"
if ((fail)); then echo "RESULT: $fail assertion(s) FAILED"; exit 1; fi
echo "RESULT: all assertions passed"
exit 0
