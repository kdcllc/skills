#!/usr/bin/env bash
set -euo pipefail

# Usage: scripts/checks/ollama-local-setup.sh [repo-root]
# Content-contract guards for the ollama-local-setup skill: every script SKILL.md
# names exists and is executable, every row of assets/model-tiers.tsv has seven
# columns, every tier (except alt) has code, fast, chat and embed rows, every
# {{PLACEHOLDER}} in assets/project-template/*.tmpl is substituted by
# scripts/bootstrap-project.sh, and SKILL.md keeps its two safety phrases.
# Run by scripts/validate-skills.sh. Needs only bash, grep, awk, sed and sort.
# Written for bash 3.2 and the grep, awk, sed and sort found on Linux and macOS; it creates no file in the repository.

SELF_DIR="${BASH_SOURCE[0]%/*}"
[[ "$SELF_DIR" != "${BASH_SOURCE[0]}" ]] || SELF_DIR="."
ROOT="${1:-$(cd "${SELF_DIR}/../.." && pwd)}"
SKILL_DIR="skills/ollama-local-setup"
SKILL="${ROOT}/${SKILL_DIR}"
TSV="${SKILL}/assets/model-tiers.tsv"

fail() {
  echo "error: ollama-local-setup: $*" >&2
  exit 1
}

# Prints SKILL.md without its frontmatter and without carriage returns.
skill_body() {
  awk '{ sub(/\r$/, "") } !started { if (NR > 1 && $0 == "---") started = 1; next } { print }' "${SKILL}/SKILL.md"
}

check_scripts() {
  local tokens token
  [[ -f "${SKILL}/SKILL.md" ]] || fail "missing ${SKILL_DIR}/SKILL.md"
  tokens="$(skill_body | grep -oE '(`|scripts/)[a-z][a-z0-9-]*\.sh' | sed -e 's/^`//' -e 's|^scripts/||' | sort -u || true)"
  [[ -n "$tokens" ]] || fail "SKILL.md names no scripts"
  while IFS= read -r token; do
    [[ -n "$token" ]] || continue
    [[ -f "${SKILL}/scripts/${token}" ]] || fail "SKILL.md names scripts/${token} but it does not exist"
    [[ -x "${SKILL}/scripts/${token}" ]] || fail "scripts/${token} is not executable"
  done <<<"$tokens"
}

check_tsv_columns() {
  local bad
  [[ -f "$TSV" ]] || fail "missing ${SKILL_DIR}/assets/model-tiers.tsv"
  bad="$(awk -F'\t' '{ sub(/\r$/, "") } /^[ \t]*$/ { next } /^#/ { next } NF != 7 { print NR ": " NF; exit }' "$TSV")"
  [[ -z "$bad" ]] || fail "assets/model-tiers.tsv line ${bad} tab-separated fields (expected 7)"
}

check_tier_roles() {
  local tiers tier role
  tiers="$(awk -F'\t' '{ sub(/\r$/, "") } /^[ \t]*$/ { next } /^#/ { next } $1 != "alt" && !seen[$1]++ { print $1 }' "$TSV")"
  [[ -n "$tiers" ]] || fail "assets/model-tiers.tsv defines no tiers"
  while IFS= read -r tier; do
    for role in code fast chat embed; do
      awk -F'\t' -v t="$tier" -v r="$role" '{ sub(/\r$/, "") } /^#/ { next } $1 == t && $4 == r { found = 1 } END { exit !found }' "$TSV" ||
        fail "assets/model-tiers.tsv tier ${tier} has no ${role} row"
    done
  done <<<"$tiers"
}

check_placeholders() {
  local tmpl name
  local boot="${SKILL}/scripts/bootstrap-project.sh"
  [[ -f "$boot" ]] || fail "missing ${SKILL_DIR}/scripts/bootstrap-project.sh"
  for tmpl in "${SKILL}"/assets/project-template/*.tmpl; do
    [[ -f "$tmpl" ]] || continue
    while IFS= read -r name; do
      [[ -n "$name" ]] || continue
      grep -qF -- "s|${name}|" "$boot" ||
        fail "placeholder ${name} in assets/project-template/${tmpl##*/} is not substituted by scripts/bootstrap-project.sh"
    done <<<"$(grep -oE '\{\{[A-Z_][A-Z0-9_]*\}\}' "$tmpl" | sort -u || true)"
  done
}

check_phrases() {
  local phrase
  for phrase in \
    'Never restart or reinstall Ollama while a pull is running' \
    'Never set `num_gpu`'; do
    grep -qF -- "$phrase" "${SKILL}/SKILL.md" || fail "SKILL.md is missing the phrase: ${phrase}"
  done
}

check_scripts
check_tsv_columns
check_tier_roles
check_placeholders
check_phrases
