#!/usr/bin/env bash
set -euo pipefail

# Usage: scripts/checks/busy-people-outreach.sh [repo-root]
# Content-contract guards for the busy-people-outreach skill: every complete
# references/, scripts/ and assets/ file path (.md, .py, .html) that SKILL.md's
# body names exists, scripts/check_ask.py starts with its env shebang,
# every evals/*/ folder holds case.yaml, prompt.md and at least one
# graders/*.md, and SKILL.md keeps its safety phrase.
# Run by scripts/validate-skills.sh. Needs only bash, grep, awk, sed and sort.
# Written for bash 3.2 and the grep, awk, sed and sort found on Linux and macOS; it creates no file in the repository.

SELF_DIR="${BASH_SOURCE[0]%/*}"
[[ "$SELF_DIR" != "${BASH_SOURCE[0]}" ]] || SELF_DIR="."
ROOT="${1:-$(cd "${SELF_DIR}/../.." && pwd)}"
SKILL_DIR="skills/busy-people-outreach"
SKILL="${ROOT}/${SKILL_DIR}"
SCRIPT="scripts/check_ask.py"
PHRASE='retype or adjust it in their own words before sending'

fail() {
  echo "error: busy-people-outreach: $*" >&2
  exit 1
}

# Prints SKILL.md without its frontmatter and without carriage returns.
skill_body() {
  awk '{ sub(/\r$/, "") } !started { if (NR > 1 && $0 == "---") started = 1; next } { print }' "${SKILL}/SKILL.md"
}

check_referenced_paths() {
  local paths path
  [[ -f "${SKILL}/SKILL.md" ]] || fail "missing ${SKILL_DIR}/SKILL.md"
  paths="$(skill_body | grep -oE '(references|scripts|assets)/[A-Za-z0-9_./-]*[A-Za-z0-9_-]\.(md|py|html)' | sort -u || true)"
  [[ -n "$paths" ]] || fail "SKILL.md names no references, scripts or assets files"
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    [[ -f "${SKILL}/${path}" ]] || fail "SKILL.md names ${path} but it does not exist"
  done <<<"$paths"
}

check_shebang() {
  local first=""
  [[ -f "${SKILL}/${SCRIPT}" ]] || fail "missing ${SKILL_DIR}/${SCRIPT}"
  IFS= read -r first <"${SKILL}/${SCRIPT}" || true
  [[ "$first" == '#!/usr/bin/env python3' ]] || fail "${SCRIPT} does not start with #!/usr/bin/env python3"
}

check_evals() {
  local dir name grader found
  for dir in "${SKILL}"/evals/*/; do
    [[ -d "$dir" ]] || continue
    name="${dir%/}"
    name="evals/${name##*/}"
    [[ -f "${dir}case.yaml" ]] || fail "missing ${name}/case.yaml"
    [[ -f "${dir}prompt.md" ]] || fail "missing ${name}/prompt.md"
    found=0
    for grader in "${dir}"graders/*.md; do
      [[ ! -f "$grader" ]] || found=1
    done
    [[ "$found" -eq 1 ]] || fail "${name}/graders/ holds no .md file"
  done
}

check_safety_phrase() {
  grep -qF -- "$PHRASE" "${SKILL}/SKILL.md" || fail "SKILL.md lost the safety phrase: ${PHRASE}"
}

check_referenced_paths
check_shebang
check_evals
check_safety_phrase
