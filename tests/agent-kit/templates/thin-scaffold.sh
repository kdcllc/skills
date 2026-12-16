#!/usr/bin/env bash
# Guard: INCLUDE marker + thin/full split of the frontier agents (thin-frontier-scaffold).
#
# Runs the real emitter into mktemp roots (override with EMIT_SH / EMIT_KIT for mutation
# testing) and inspects the emitted content:
#   (a) scaffold.frontier=thin: evaluator has 5 pointer lines (one indented), diagnostician 1,
#       each naming an emitted reference file
#   (b) scaffold.frontier=full: evaluator and diagnostician equal the composition the marker
#       implies (thin body with each pointer line replaced by the reference file), for
#       claude-code, cursor and copilot
#   (c) Codex always inlines (no INCLUDE, no pointer line), thin or full
#   (d) the three exit-3 marker errors on a scratch kit; nothing is written
#   (e) no reference file carries an INCLUDE marker or frontmatter
#   (f) the qa-evaluator template has no INCLUDE marker
#   (g) the resume rule: dispatch-budget skill, fix-cycles.md, goal-revisions.md and
#       ORCHESTRATION.md's re-check exception name `## Budget` and `## Context contract`
# No network, no LLM. Nothing is written inside the live repo.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/thinscaf.XXXXXX")" || exit 1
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

# emit_kit <kit> <root> <answers> → EMIT_RC, EMIT_ERR (file)
emit_kit() {
  assert_fixture_root "$2" || exit 1
  EMIT_ERR="$FIXTURE_TMPDIR/err.$$.$RANDOM"
  bash "$EMIT_SH" --root "$2" --kit "$1" --answers "$3" >"$EMIT_ERR.out" 2>"$EMIT_ERR"
  EMIT_RC=$?
}

# --- answers: four harnesses, scaffold.frontier = $1 -------------------------
make_answers() { # <thin|full> <outfile>
  jq --arg s "$1" '.harnesses = ["claude-code","cursor","copilot","codex"]
      | .models.copilot = .models.cursor | .models.codex = .models.cursor
      | .scaffold = {"frontier": $s}' "$FIXTURE" > "$2"
}

# pointer lines: "<text> Read `<ide>/skills/<skill>/reference/<file>.md`." (one per marker)
POINTER_RE='Read `([.a-z]+)/skills/([a-z0-9-]+)/reference/([A-Za-z0-9._-]+\.md)`\.$'
pointer_count() { grep -cE "$POINTER_RE" "$1"; }
indented_pointer_count() { grep -cE "^ +.*$POINTER_RE" "$1"; }
pointers_resolve() { # <agent-file> <root> → every pointer names an emitted reference file
  local line n=0 rel
  while IFS= read -r line; do
    [[ "$line" =~ $POINTER_RE ]] || continue
    rel="${BASH_REMATCH[1]}/skills/${BASH_REMATCH[2]}/reference/${BASH_REMATCH[3]}"
    [[ -s "$2/$rel" ]] || return 1
    n=$((n + 1))
  done < "$1"
  [[ "$n" -ge 1 ]]
}

# compose <thin-agent> <root> <out>: replace each pointer line with the emitted reference file
compose() {
  local line
  : > "$3"
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ $POINTER_RE ]]; then
      cat "$2/${BASH_REMATCH[1]}/skills/${BASH_REMATCH[2]}/reference/${BASH_REMATCH[3]}" >> "$3"
    else
      printf '%s\n' "$line" >> "$3"
    fi
  done < "$1"
}

AT="$FIXTURE_TMPDIR/at.json"; AF="$FIXTURE_TMPDIR/af.json"
make_answers thin "$AT"; make_answers full "$AF"

alloc_root; RT="$ALLOC_PATH"; emit_kit "$KIT" "$RT" "$AT"
[[ "$EMIT_RC" -eq 0 ]] || { echo "FAIL: precondition: thin emit exited $EMIT_RC" >&2; exit 1; }
alloc_root; RF="$ALLOC_PATH"; emit_kit "$KIT" "$RF" "$AF"
[[ "$EMIT_RC" -eq 0 ]] || { echo "FAIL: precondition: full emit exited $EMIT_RC" >&2; exit 1; }

# ---------------------------------------------------------------------------
# (a) thin: pointer lines
# ---------------------------------------------------------------------------
EV_T="$RT/.claude/agents/evaluator.md"; DG_T="$RT/.claude/agents/diagnostician.md"
check "(a) thin evaluator holds 5 pointer lines" test "$(pointer_count "$EV_T")" = 5
check "(a) thin evaluator has exactly one indented pointer line" test "$(indented_pointer_count "$EV_T")" = 1
check "(a) thin diagnostician holds 1 pointer line" test "$(pointer_count "$DG_T")" = 1
check "(a) every thin evaluator pointer names an emitted reference file" pointers_resolve "$EV_T" "$RT"
check "(a) the thin diagnostician pointer names an emitted reference file" pointers_resolve "$DG_T" "$RT"
check "(a) thin agents carry no INCLUDE marker" \
  bash -c '! grep -q "INCLUDE" "$1" "$2"' _ "$EV_T" "$DG_T"

# ---------------------------------------------------------------------------
# (b) full: equals the composition, for the three skills-tree harnesses
# ---------------------------------------------------------------------------
for spec in ".claude/agents/evaluator.md .claude" ".cursor/agents/evaluator.md .cursor" \
            ".github/agents/evaluator.agent.md .github" \
            ".claude/agents/diagnostician.md .claude" ".cursor/agents/diagnostician.md .cursor" \
            ".github/agents/diagnostician.agent.md .github"; do
  set -- $spec; rel="$1"; ide="$2"
  exp="$FIXTURE_TMPDIR/exp.$RANDOM"
  compose "$RT/$rel" "$RT" "$exp"
  check "(b) full $rel equals the marker composition" cmp -s "$RF/$rel" "$exp"
  check "(b) full $rel has no pointer line and no INCLUDE" \
    bash -c '! grep -qE "$2" "$1" && ! grep -q INCLUDE "$1"' _ "$RF/$rel" "$POINTER_RE"
done

# ---------------------------------------------------------------------------
# (c) Codex always inlines
# ---------------------------------------------------------------------------
for r in "$RT" "$RF"; do
  for a in evaluator diagnostician; do
    f="$r/.codex/agents/$a.md"
    check "(c) codex $a inlines ($( [ "$r" = "$RT" ] && echo thin || echo full ))" \
      bash -c '[[ -s "$1" ]] && ! grep -q INCLUDE "$1" && ! grep -qE "$2" "$1"' _ "$f" "$POINTER_RE"
  done
done
check "(c) codex evaluator is identical for thin and full (modulo blank lines)" \
  cmp -s <(grep -v '^$' "$RT/.codex/agents/evaluator.md") <(grep -v '^$' "$RF/.codex/agents/evaluator.md")

# ---------------------------------------------------------------------------
# (e) reference files: no INCLUDE marker, no frontmatter
# ---------------------------------------------------------------------------
REFS="goal-criteria/reference/consumer-trace-mode.md goal-criteria/reference/searches-to-re-run.md
goal-criteria/reference/final-audit-mode.md task-criteria/reference/arbitration-mode.md
task-criteria/reference/calibration-exemplars.md task-criteria/reference/diagnostician-routing.md"
for r in $REFS; do
  f="$KIT/templates/skills/$r"
  check "(e) $r exists, has no INCLUDE marker and no frontmatter" \
    bash -c '[[ -s "$1" ]] && ! grep -q "INCLUDE" "$1" && [[ "$(head -n1 "$1")" != "---" ]]' _ "$f"
done

# ---------------------------------------------------------------------------
# (f) qa-evaluator: no marker
# ---------------------------------------------------------------------------
check "(f) qa-evaluator template has no INCLUDE marker" \
  bash -c '[[ -s "$1" ]] && ! grep -q "INCLUDE" "$1"' _ "$KIT/templates/agents/qa-evaluator.md"

# ---------------------------------------------------------------------------
# (d) exit-3 marker errors on a scratch kit
# ---------------------------------------------------------------------------
SK="$FIXTURE_TMPDIR/kit"
fresh_kit() {
  rm -rf "$SK"; mkdir -p "$FIXTURE_TMPDIR"; cp -R "$KIT" "$SK"
  mkdir -p "$SK/templates/skills/task-criteria/reference"
  printf 'PROBE-BODY {{IDE_DIR}}\n' > "$SK/templates/skills/task-criteria/reference/probe.md"
  printf '<!-- INCLUDE task-criteria/reference/probe.md :: Probe pointer. -->\n' >> "$SK/templates/agents/evaluator.md"
}
fresh_kit
alloc_root; RP="$ALLOC_PATH"; emit_kit "$SK" "$RP" "$AT"
check "(d) control: valid probe marker emits thin as a pointer line" \
  bash -c '[[ "$1" == 0 ]] && grep -qF "Probe pointer. Read \`.claude/skills/task-criteria/reference/probe.md\`." "$2"' \
  _ "$EMIT_RC" "$RP/.claude/agents/evaluator.md"
alloc_root; RP="$ALLOC_PATH"; emit_kit "$SK" "$RP" "$AF"
check "(d) control: valid probe marker emits full as the body" \
  bash -c '[[ "$1" == 0 ]] && grep -qF "PROBE-BODY .claude" "$2"' _ "$EMIT_RC" "$RP/.claude/agents/evaluator.md"

err_case() { # <name> <answers> <expected-stderr-fragment>
  alloc_root; local rp="$ALLOC_PATH"
  emit_kit "$SK" "$rp" "$2"
  check "(d) $1 → exit 3, stderr names '$3' and the agent template, nothing written" \
    bash -c '[[ "$1" == 3 ]] && grep -qF "$3" "$2" && grep -qF "agents/evaluator.md" "$2" && [[ -z "$(find "$4" -type f)" ]]' \
    _ "$EMIT_RC" "$EMIT_ERR" "$3" "$rp"
}
rm -f "$SK/templates/skills/task-criteria/reference/probe.md"
err_case "missing include target (thin)" "$AT" "include target missing: task-criteria/reference/probe.md"
err_case "missing include target (full)" "$AF" "include target missing: task-criteria/reference/probe.md"

fresh_kit
printf '<!-- INCLUDE task-criteria/reference/arbitration-mode.md :: Nested. -->\n' >> "$SK/templates/skills/task-criteria/reference/probe.md"
err_case "nested include (thin)" "$AT" "nested include not allowed: probe.md"
err_case "nested include (full)" "$AF" "nested include not allowed: probe.md"

fresh_kit
sed -i 's# :: # - #' "$SK/templates/agents/evaluator.md"
err_case "marker without ' :: '" "$AT" "malformed include marker"
fresh_kit
sed -i 's#task-criteria/reference/probe.md ::#task-criteria/probe.md ::#' "$SK/templates/agents/evaluator.md"
err_case "marker with a bad path shape" "$AF" "malformed include marker"

# indented marker keeps its indent when thin
fresh_kit
printf '  <!-- INCLUDE task-criteria/reference/probe.md :: Indented. -->\n' >> "$SK/templates/agents/evaluator.md"
alloc_root; RP="$ALLOC_PATH"; emit_kit "$SK" "$RP" "$AT"
check "(d) an indented marker keeps its two-space indent in the thin pointer" \
  grep -qxF '  Indented. Read `.claude/skills/task-criteria/reference/probe.md`.' "$RP/.claude/agents/evaluator.md"

# ---------------------------------------------------------------------------
# (g) resume rule
# ---------------------------------------------------------------------------
T="$KIT/templates"
for f in skills/dispatch-budget/SKILL.template.md skills/feature/reference/fix-cycles.md \
         skills/feature/reference/goal-revisions.md; do
  check "(g) $f names ## Budget and ## Context contract" \
    bash -c 'c="$(tr "\n" " " < "$1")"; [[ "$c" == *"## Budget"* && "$c" == *"## Context contract"* ]]' _ "$T/$f"
done
check "(g) ORCHESTRATION.md re-check exception says delta prompts carry ## Budget and ## Context contract" \
  bash -c 'grep -F "Exception for re-checks" "$1" | grep -qF "Delta prompts still carry \`## Budget\` and \`## Context contract\`"' _ "$T/ORCHESTRATION.md"

echo
echo "=== thin-scaffold summary ==="
echo "PASS: $pass   FAIL: $fail"
if ((fail)); then echo "RESULT: $fail assertion(s) FAILED"; exit 1; fi
echo "RESULT: all assertions passed"
exit 0
