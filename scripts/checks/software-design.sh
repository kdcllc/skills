#!/usr/bin/env bash
set -euo pipefail

# Usage: scripts/checks/software-design.sh [repo-root]
# Content-contract guards for the software-design skill:
#   - SKILL.md size and "Do not" section
#   - required files and executable entry scripts
#   - no Python or Node sources (.py .js .mjs .cjs .ts .mts .cts) under scripts/
#   - no nested SKILL.md under assets/
#   - a "## Verified" section in every stack reference
#   - a reference for every stack script
# Run by scripts/validate-skills.sh.

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
SKILL_DIR="skills/software-design"
SKILL="${ROOT}/${SKILL_DIR}"

fail() {
  echo "error: software-design: $*" >&2
  exit 1
}

REQUIRED_PATHS=(
  "${SKILL_DIR}/SKILL.md"
  "${SKILL_DIR}/references/contract.md"
  "${SKILL_DIR}/references/invariants.md"
  "${SKILL_DIR}/references/review-checklist.md"
  "${SKILL_DIR}/references/architecture-styles.md"
  "${SKILL_DIR}/references/hooks.md"
  "${SKILL_DIR}/references/stacks/python.md"
  "${SKILL_DIR}/references/stacks/dotnet.md"
  "${SKILL_DIR}/references/stacks/typescript.md"
  "${SKILL_DIR}/scripts/detect.sh"
  "${SKILL_DIR}/scripts/preflight.sh"
  "${SKILL_DIR}/scripts/gate"
  "${SKILL_DIR}/scripts/lib/common.sh"
  "${SKILL_DIR}/scripts/diff-guard.sh"
  "${SKILL_DIR}/scripts/baseline.sh"
  "${SKILL_DIR}/scripts/ratchet.sh"
  "${SKILL_DIR}/scripts/layout.sh"
  "${SKILL_DIR}/scripts/install.sh"
  "${SKILL_DIR}/scripts/postmortem.sh"
  "${SKILL_DIR}/scripts/stacks/python.sh"
  "${SKILL_DIR}/scripts/stacks/dotnet.sh"
  "${SKILL_DIR}/scripts/stacks/typescript.sh"
)

# Entry points run directly; lib/ and stacks/ are sourced and need no x bit.
EXECUTABLE_SCRIPTS=(
  detect.sh preflight.sh gate diff-guard.sh baseline.sh ratchet.sh layout.sh install.sh postmortem.sh
)

check_required_paths() {
  local rel
  for rel in "${REQUIRED_PATHS[@]}"; do
    [[ -e "${ROOT}/${rel}" ]] || fail "missing required path: ${rel}"
  done
}

check_skill_md() {
  local lines
  lines="$(wc -l <"${SKILL}/SKILL.md" | tr -d ' ')"
  [[ "$lines" -le 150 ]] || fail "SKILL.md is ${lines} lines (max 150)"
  grep -qE '^##+ +Do not' "${SKILL}/SKILL.md" ||
    fail 'SKILL.md missing a "Do not" section'
}

check_executables() {
  local name
  for name in "${EXECUTABLE_SCRIPTS[@]}"; do
    [[ -x "${SKILL}/scripts/${name}" ]] ||
      fail "scripts/${name} is not executable"
  done
}

check_no_py_node() {
  local matches
  matches="$(find "${SKILL}/scripts" -type f \
    \( -name '*.py' -o -name '*.js' -o -name '*.mjs' -o -name '*.cjs' \
    -o -name '*.ts' -o -name '*.mts' -o -name '*.cts' \))" ||
    fail "find failed under ${SKILL_DIR}/scripts"
  if [[ -n "$matches" ]]; then
    echo "$matches" >&2
    fail "Python/Node sources are not allowed under scripts/ (Bash only)"
  fi
}

check_no_nested_skill_md() {
  local matches
  [[ -d "${SKILL}/assets" ]] || return 0
  matches="$(find "${SKILL}/assets" -type f -name 'SKILL.md')" ||
    fail "find failed under ${SKILL_DIR}/assets"
  if [[ -n "$matches" ]]; then
    echo "$matches" >&2
    fail "no file named SKILL.md is allowed under assets/"
  fi
}

check_stack_verified() {
  local ref script name found=0
  for ref in "${SKILL}"/references/stacks/*.md; do
    [[ -e "$ref" ]] || continue
    found=1
    grep -qE '^## Verified' "$ref" ||
      fail "references/stacks/$(basename "$ref") missing a '## Verified' section"
  done
  [[ "$found" -eq 1 ]] || fail "no stack references under references/stacks/"
  for script in "${SKILL}"/scripts/stacks/*.sh; do
    [[ -e "$script" ]] || continue
    name="$(basename "$script" .sh)"
    [[ "$name" == _* ]] && continue
    [[ -f "${SKILL}/references/stacks/${name}.md" ]] ||
      fail "scripts/stacks/${name}.sh has no references/stacks/${name}.md"
  done
}

check_required_paths
check_skill_md
check_executables
check_no_py_node
check_no_nested_skill_md
check_stack_verified
