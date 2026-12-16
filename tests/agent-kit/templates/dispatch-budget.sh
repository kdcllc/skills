#!/usr/bin/env bash
# Guard: dispatch budgets (FreeHand tier scaffold + token budget + context cap).
#
# Runs the real emitter into mktemp roots (override with EMIT_SH / EMIT_KIT for mutation
# testing) and inspects the emitted content:
#   (a) the dispatch-budget skill is emitted for Claude Code / Cursor / Copilot with no `{{`;
#       a Codex-only emit has no kit skills tree (no dispatch-budget skill) but its
#       ORCHESTRATION.md carries `## Context contract`, `context_cap` and the resolved tier table
#   (b) model map `## Dispatch budgets` defaults to full / full / full (frontier 40000/6000,
#       light 20000/15000, fast 4000/2000)
#   (c) scaffold.frontier: thin → accepted, no warning, `thin` in the frontier row; full → no
#       warning; scaffold.light: thin → no scaffold warning
#   (d) scaffold.fast: tiny → exit 3, message names scaffold.fast, nothing written
#       (also: a non-object scaffold → exit 3)
#   (e) feature skill package block carries `## Budget` / `## Context contract`;
#       ORCHESTRATION.md names dispatch-budget and --budget-tokens
#   (f) terminal agent: 2 KB ceiling + expected-duration rule
#   (g) content-inspecting: a changed default is detected by (b)/(c) (default frontier row is
#       full; an explicit thin answers file yields thin)
#   (h) three copies of the tier values agree (skill table, ORCHESTRATION.md inline table, model
#       map) and the comparison fails when one copy is changed
# No network, no LLM. Nothing is written inside the live repo.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/dispbudget.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"

EMIT_SH="${EMIT_SH:-$REPO_ROOT/skills/agent-kit/bin/emit.sh}"
KIT="${EMIT_KIT:-$REPO_ROOT/skills/agent-kit}"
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
check() { # check <name> <cmd...>
  local name="$1"; shift
  if "$@"; then report PASS "$name"; else report FAIL "$name"; fi
}

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not on PATH"; exit 0
fi

alloc_root() {
  ALLOC_PATH="$(mktemp -d "$FIXTURE_TMPDIR/root.XXXXXX")" || exit 1
  assert_fixture_root "$ALLOC_PATH" || exit 1
}

# emit_into <root> <answers> → EMIT_RC, EMIT_ERR (file)
emit_into() {
  assert_fixture_root "$1" || exit 1
  EMIT_ERR="$FIXTURE_TMPDIR/err.$$.$RANDOM"
  bash "$EMIT_SH" --root "$1" --kit "$KIT" --answers "$2" >"$EMIT_ERR.out" 2>"$EMIT_ERR"
  EMIT_RC=$?
}

# --- answers builders -------------------------------------------------------
answers_default() { cp "$FIXTURE" "$1"; }
answers_three() { # claude-code + cursor + copilot
  jq '.harnesses = ["claude-code","cursor","copilot"] | .models.copilot = .models.cursor' "$FIXTURE" > "$1"
}
answers_codex() {
  jq '.harnesses = ["codex"] | .primary = "codex" | del(.models["claude-code"]) | del(.models.cursor) |
      .models.codex = {"frontier":"cod-front","light":"cod-light","fast":"cod-fast","alt_family":"cod-alt",
                       "frontier_alt_family":"cod-front","arbiter_same_family":true,"loop_chain":"cod-light"}' \
    "$FIXTURE" > "$1"
}
answers_scaffold() { # outfile jq-filter-on-.scaffold-merge
  jq "$2" "$FIXTURE" > "$1"
}

# --- tier-copy extractors: each prints "<tier> <scaffold> <budget> <cap>" lines ---
skill_copy() { # emitted dispatch-budget SKILL.md
  awk -F'|' '$2 ~ /^ *(frontier|light|fast) *$/ {
    for (i = 2; i <= 6; i++) gsub(/[ `]/, "", $i); print $2, $4, $5, $6 }' "$1"
}
map_copy() { # emitted models map, § Dispatch budgets only
  awk '/^## Dispatch budgets/{p=1; next} p && /^## /{exit} p' "$1" | awk -F'|' '
    $2 ~ /^ *`(frontier|light|fast)` *$/ { for (i = 2; i <= 5; i++) gsub(/[ `]/, "", $i); print $2, $3, $4, $5 }'
}
orch_copy() { # emitted ORCHESTRATION.md inline "Tiers:" sentence (wraps lines)
  local flat t line
  flat="$(tr '\n' ' ' < "$1")"
  for t in frontier light fast; do
    line="$(printf '%s' "$flat" | sed -nE "s/.*(Tiers: |; )$t \(\`(thin|full)\`\) ([0-9]+)( tokens)? \/ ([0-9]+)( bytes)?.*/$t \2 \3 \5/p")"
    printf '%s\n' "$line"
  done
}
row_scaffold() { # <tier> <models-map-file> → scaffold word of that tier row
  map_copy "$2" | awk -v t="$1" '$1 == t { print $2 }'
}
flat_has() { # <file> <literal> — literal found in the file with newlines flattened to spaces
  [[ "$(tr '\n' ' ' < "$1")" == *"$2"* ]]
}
copies_agree() { # skill-file map-file orch-file
  local s m o
  s="$(skill_copy "$1")"; m="$(map_copy "$2")"; o="$(orch_copy "$3")"
  [[ "$(printf '%s\n' "$s" | wc -l | tr -d ' ')" == 3 ]] || return 1
  [[ "$s" == "$m" && "$s" == "$o" ]]
}

EXPECT_DEFAULT='frontier full 40000 6000
light full 20000 15000
fast full 4000 2000'

# ---------------------------------------------------------------------------
# Default emit, three skills-tree harnesses
# ---------------------------------------------------------------------------
alloc_root; R3="$ALLOC_PATH"
A3="$FIXTURE_TMPDIR/a3.json"; answers_three "$A3"
emit_into "$R3" "$A3"
ERR3="$EMIT_ERR"
if [[ "$EMIT_RC" -ne 0 ]]; then
  echo "FAIL: precondition: three-harness emit exited $EMIT_RC" >&2; exit 1
fi

for ide in .claude .cursor .github; do
  f="$R3/$ide/skills/dispatch-budget/SKILL.md"
  if [[ -f "$f" ]] && ! grep -q '{{' "$f" \
     && grep -qxF 'name: dispatch-budget' "$f" && grep -qxF '## Budget section' "$f"; then
    report PASS "(a) $ide/skills/dispatch-budget/SKILL.md emitted, resolved, named dispatch-budget"
  else
    report FAIL "(a) $ide/skills/dispatch-budget/SKILL.md emitted and resolved"
  fi
done
check "(a) skill table carries the default tier rows" \
  test "$(skill_copy "$R3/.claude/skills/dispatch-budget/SKILL.md")" = "$EXPECT_DEFAULT"
check "(a) skill points at its IDE dir model map (no raw IDE_DIR token)" \
  grep -qF '.claude/skills/agent-kit-models.map.md' "$R3/.claude/skills/dispatch-budget/SKILL.md"

# --- Codex-only ---
alloc_root; RX="$ALLOC_PATH"
AX="$FIXTURE_TMPDIR/ax.json"; answers_codex "$AX"
emit_into "$RX" "$AX"
[[ "$EMIT_RC" -eq 0 ]] || { echo "FAIL: precondition: codex emit exited $EMIT_RC" >&2; exit 1; }
check "(a) Codex-only emit writes no dispatch-budget skill" \
  bash -c '! find "$1" -path "*dispatch-budget*" | grep -q .' _ "$RX"
check "(a) Codex ORCHESTRATION.md has ## Context contract + context_cap" \
  bash -c 'grep -qF "## Context contract" "$1" && grep -qF "context_cap" "$1"' _ "$RX/ORCHESTRATION.md"
check "(a) Codex ORCHESTRATION.md inline table resolved (full frontier)" \
  flat_has "$RX/ORCHESTRATION.md" 'frontier (`full`) 40000 tokens / 6000 bytes'
check "(a) Codex ORCHESTRATION.md has no unresolved SCAFFOLD_/IDE_DIR token" \
  bash -c '! grep -qE "[{][{](SCAFFOLD_|IDE_DIR)" "$1"' _ "$RX/ORCHESTRATION.md"

# ---------------------------------------------------------------------------
# (b) defaults in the model map; (e) wiring; (f) terminal
# ---------------------------------------------------------------------------
for ide in .claude .cursor; do
  check "(b) $ide model map § Dispatch budgets rows are full/full/full" \
    test "$(map_copy "$R3/$ide/skills/agent-kit-models.map.md")" = "$EXPECT_DEFAULT"
done

feat="$R3/.claude/skills/feature/SKILL.md"
check "(e) feature skill package block has ## Budget and ## Context contract" \
  bash -c 'grep -qxF "## Budget" "$1" && grep -qxF "## Context contract" "$1"' _ "$feat"
check "(e) feature skill points the Budget section at the dispatch-budget skill" \
  grep -qF '.claude/skills/dispatch-budget/SKILL.md' "$feat"
check "(e) .claude/ORCHESTRATION.md names dispatch-budget and --budget-tokens" \
  bash -c 'grep -qF "dispatch-budget" "$1" && grep -qF -- "--budget-tokens" "$1"' _ "$R3/.claude/ORCHESTRATION.md"

term="$R3/.claude/agents/terminal.md"
check "(f) terminal agent has the 2 KB Result ceiling" \
  grep -qF 'The `Result` field stays ≤ 2 KB' "$term"
check "(f) terminal agent has the expected-duration single-call wait rule" \
  bash -c 'grep -qF "expected duration" "$1" && grep -qF "Waits are one call" "$1"' _ "$term"

# ---------------------------------------------------------------------------
# (h) three copies agree; fails when one is changed
# ---------------------------------------------------------------------------
check "(h) skill, ORCHESTRATION.md and model map tier values are identical (Claude Code)" \
  copies_agree "$R3/.claude/skills/dispatch-budget/SKILL.md" \
    "$R3/.claude/skills/agent-kit-models.map.md" "$R3/.claude/ORCHESTRATION.md"
check "(h) the same holds for Cursor" \
  copies_agree "$R3/.cursor/skills/dispatch-budget/SKILL.md" \
    "$R3/.cursor/skills/agent-kit-models.map.md" "$R3/.cursor/ORCHESTRATION.md"
check "(h) the Codex inline table equals the Claude Code skill table" \
  test "$(orch_copy "$RX/ORCHESTRATION.md")" = "$(skill_copy "$R3/.claude/skills/dispatch-budget/SKILL.md")"

MUT="$FIXTURE_TMPDIR/mut"; mkdir -p "$MUT"
cp "$R3/.claude/skills/agent-kit-models.map.md" "$MUT/map.md"
grep -qF '| 6000 |' "$MUT/map.md" || report FAIL "(h) precondition: model map carries the frontier cap '| 6000 |'"
sed -i 's/| 6000 |/| 6001 |/' "$MUT/map.md"
check "(h) mutation: changed model-map cap makes the three-copy check fail" \
  bash -c '! "$@"' _ bash -c "$(declare -f skill_copy map_copy orch_copy copies_agree); copies_agree \"\$@\"" _ \
    "$R3/.claude/skills/dispatch-budget/SKILL.md" "$MUT/map.md" "$R3/.claude/ORCHESTRATION.md"
cp "$R3/.claude/ORCHESTRATION.md" "$MUT/orch.md"
sed -i 's/light (`full`)/light (`thin`)/' "$MUT/orch.md"
check "(h) mutation: changed ORCHESTRATION.md scaffold makes the check fail" \
  bash -c '! "$@"' _ bash -c "$(declare -f skill_copy map_copy orch_copy copies_agree); copies_agree \"\$@\"" _ \
    "$R3/.claude/skills/dispatch-budget/SKILL.md" "$R3/.claude/skills/agent-kit-models.map.md" "$MUT/orch.md"

# ---------------------------------------------------------------------------
# (c) frontier: thin / full both accepted with no warning; light: thin → no warning
# ---------------------------------------------------------------------------
alloc_root; RF="$ALLOC_PATH"
AF="$FIXTURE_TMPDIR/af.json"
jq '.scaffold = {"frontier":"full"}' "$FIXTURE" > "$AF"
emit_into "$RF" "$AF"
check "(c) scaffold.frontier: full exits 0 with no scaffold warning" \
  bash -c '[[ "$1" == 0 ]] && ! grep -qF "warning: scaffold" "$2" && ! grep -qF "warning: scaffold" "$2.out"' _ "$EMIT_RC" "$EMIT_ERR"
check "(c) frontier row reads full in the model map" \
  test "$(row_scaffold frontier "$RF/.claude/skills/agent-kit-models.map.md")" = full

alloc_root; RTH="$ALLOC_PATH"
ATH="$FIXTURE_TMPDIR/ath.json"
jq '.scaffold = {"frontier":"thin"}' "$FIXTURE" > "$ATH"
emit_into "$RTH" "$ATH"
check "(c) scaffold.frontier: thin is accepted (exit 0) with no scaffold warning" \
  bash -c '[[ "$1" == 0 ]] && ! grep -qF "warning: scaffold" "$2" && ! grep -qF "warning: scaffold" "$2.out"' _ "$EMIT_RC" "$EMIT_ERR"
check "(c) frontier row reads thin in the model map" \
  test "$(row_scaffold frontier "$RTH/.claude/skills/agent-kit-models.map.md")" = thin
check "(c) frontier row reads thin in the skill table" \
  test "$(skill_copy "$RTH/.claude/skills/dispatch-budget/SKILL.md" | awk '$1 == "frontier" { print $2 }')" = thin
check "(c) frontier: thin is reflected in the ORCHESTRATION.md inline table" \
  flat_has "$RTH/.claude/ORCHESTRATION.md" 'frontier (`thin`) 40000 tokens / 6000 bytes'
check "(c) three copies still agree after frontier: thin" \
  copies_agree "$RTH/.claude/skills/dispatch-budget/SKILL.md" \
    "$RTH/.claude/skills/agent-kit-models.map.md" "$RTH/.claude/ORCHESTRATION.md"

alloc_root; RL="$ALLOC_PATH"
AL="$FIXTURE_TMPDIR/al.json"
jq '.scaffold = {"light":"thin"}' "$FIXTURE" > "$AL"
emit_into "$RL" "$AL"
check "(c) scaffold.light: thin exits 0 with no scaffold warning" \
  bash -c '[[ "$1" == 0 ]] && ! grep -qF "warning: scaffold" "$2"' _ "$EMIT_RC" "$EMIT_ERR"
check "(c) light row reads thin in the model map" \
  test "$(row_scaffold light "$RL/.claude/skills/agent-kit-models.map.md")" = thin

# default emit: no scaffold warning
check "(c) default emit prints no scaffold warning" \
  bash -c '! grep -qF "warning: scaffold" "$1"' _ "$ERR3"

# ---------------------------------------------------------------------------
# (d) invalid scaffold values → exit 3, message names the key, nothing written
# ---------------------------------------------------------------------------
alloc_root; RB="$ALLOC_PATH"
AB="$FIXTURE_TMPDIR/ab.json"
jq '.scaffold = {"fast":"tiny"}' "$FIXTURE" > "$AB"
emit_into "$RB" "$AB"
check "(d) scaffold.fast: tiny → exit 3, message names scaffold.fast" \
  bash -c '[[ "$1" == 3 ]] && grep -qF "scaffold.fast must be thin|full (got '"'"'tiny'"'"')" "$2"' _ "$EMIT_RC" "$EMIT_ERR"
check "(d) nothing written on invalid scaffold" \
  bash -c '[[ -z "$(find "$1" -type f)" ]]' _ "$RB"

alloc_root; RB2="$ALLOC_PATH"
jq '.scaffold = "thin"' "$FIXTURE" > "$AB"
emit_into "$RB2" "$AB"
check "(d) non-object scaffold → exit 3, message names the key, nothing written" \
  bash -c '[[ "$1" == 3 ]] && grep -qF "scaffold must be an object" "$2" && [[ -z "$(find "$3" -type f)" ]]' _ "$EMIT_RC" "$EMIT_ERR" "$RB2"

# ---------------------------------------------------------------------------
# (g) content-inspecting: a flipped default is caught by the (b) assertion
# ---------------------------------------------------------------------------
check "(g) the default emit's frontier row is full" \
  test "$(row_scaffold frontier "$R3/.claude/skills/agent-kit-models.map.md")" = full
check "(g) an explicit thin answers file yields thin (differs from the default row)" \
  test "$(row_scaffold frontier "$RTH/.claude/skills/agent-kit-models.map.md")" = thin
check "(g) the default-row assertion rejects the thin emit" \
  test "$(row_scaffold frontier "$RTH/.claude/skills/agent-kit-models.map.md")" != "$(row_scaffold frontier "$R3/.claude/skills/agent-kit-models.map.md")"

echo
echo "=== dispatch-budget summary ==="
echo "PASS: $pass   FAIL: $fail"
if ((fail)); then echo "RESULT: $fail assertion(s) FAILED"; exit 1; fi
echo "RESULT: all assertions passed"
exit 0
