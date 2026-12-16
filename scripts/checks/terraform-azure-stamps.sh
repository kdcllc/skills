#!/usr/bin/env bash
# Guards the stamp contract: stamps are data manifests validated against the
# domain catalog and rules.json, the catalog folder holds no HCL, and the
# documents agents read still carry the rules (one stamp instance per
# repository, stacks written through menu 2, existing stacks never rewritten).
#
# Usage: scripts/checks/terraform-azure-stamps.sh [repo-root]. Run by scripts/validate-skills.sh.
set -euo pipefail

PACK_ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
SKILLS_DIR="${PACK_ROOT}/skills"

fail() {
  echo "error: terraform-azure-stamps: $*" >&2
  exit 1
}

SKILL="${SKILLS_DIR}/terraform-azure"
STAMPS_DIR="${SKILL}/assets/templates/stamps"
STAMPS_REF="${SKILL}/references/stamps.md"
STAMPS_README="${STAMPS_DIR}/README.md"
STAMP_PY="${SKILL}/scripts/stamp.py"
STAMP_DECISION="${SKILL}/assets/templates/stamp-decision.md"
STACK_DECISION="${SKILL}/assets/templates/stack-decision.md"
CONVENTIONS="${SKILL}/references/ai-conventions.md"
PROCESS="${SKILL}/references/operating-process.md"
MAIN_SKILL="${SKILL}/SKILL.md"

require_string() {
  local file="$1" needle="$2"
  [[ -f "$file" ]] || fail "missing file: ${file#"${PACK_ROOT}/"}"
  LC_ALL=C grep -qF -- "$needle" "$file" ||
    fail "${file#"${PACK_ROOT}/"} must document: ${needle}"
}

# 1. The mechanism ships complete.
for f in "$STAMPS_README" "${STAMPS_DIR}/tests/cases.json" "$STAMP_PY" "$STAMP_DECISION" "$STAMPS_REF"; do
  [[ -f "$f" ]] || fail "stamp mechanism file missing: ${f#"${PACK_ROOT}/"}"
done

# 2. Stamps are manifests. HCL comes from assets/templates/stack through menu 2; a .tf
#    file under the catalog would be a second stack template that drifts.
if find "$STAMPS_DIR" -type f \( -name '*.tf' -o -name '*.tf.tmpl' -o -name '*.tfvars' -o -name '*.hcl' \) | grep -q .; then
  fail "HCL found under assets/templates/stamps — stamps are data manifests; stacks come from assets/templates/stack"
fi

# 3. Everything at the catalog level is <name>/stamp.json, README.md or tests/.
for entry in "$STAMPS_DIR"/*; do
  name="$(basename "$entry")"
  case "$name" in README.md|tests) continue ;; esac
  [[ -d "$entry" && -f "${entry}/stamp.json" ]] ||
    fail "assets/templates/stamps/${name} is not a catalog entry (<name>/stamp.json)"
done

# 4. The contract stays documented where agents read it.
require_string "$STAMPS_REF" 'Menu 7'
require_string "$STAMPS_REF" 'One stamp instance per repository'
require_string "$STAMPS_REF" 'Rule 0'
require_string "$STAMPS_REF" 'stamp.py'
require_string "$STAMPS_REF" 'stamp-decision.md'
require_string "$STAMPS_REF" 'never rewritten'
require_string "$STAMPS_REF" 'Not the Deployment Stamps pattern'
require_string "$STAMPS_README" 'schema_version'
require_string "$STAMPS_README" '"type": null'
require_string "$STAMPS_README" 'rg_segment'
require_string "$MAIN_SKILL" 'Menu 7 — New stamp'
require_string "$MAIN_SKILL" 'references/stamps.md'
require_string "$PROCESS" 'New stamp'
require_string "$PROCESS" 'stamps.md'
require_string "$CONVENTIONS" 'stamp'
require_string "$STACK_DECISION" 'stamp_revision'
require_string "$STAMP_DECISION" 'stamp_revision'
require_string "$STAMP_DECISION" 'stacks:'

# 5. Manifests validate: the fixtures prove the validator, then every catalog
#    entry passes it. Windows ships a `python3` Store stub that is on PATH but
#    does not run, so a candidate must actually execute before it is chosen.
py=""
for cand in python3 python; do
  if command -v "$cand" >/dev/null 2>&1 && "$cand" --version >/dev/null 2>&1; then
    py="$cand"
    break
  fi
done
if [[ -z "$py" ]]; then
  echo "notice: python not on PATH; skipping stamp manifest validation (CI runs it)" >&2
else
  "$py" "$STAMP_PY" self-test >/dev/null ||
    fail "stamp validator self-test failed: run python3 ${STAMP_PY#"${PACK_ROOT}/"} self-test"
  mapfile -t manifests < <(find "$STAMPS_DIR" -mindepth 2 -maxdepth 2 -name stamp.json | sort)
  if (( ${#manifests[@]} )); then
    "$py" "$STAMP_PY" validate "${manifests[@]}" >/dev/null ||
      fail "catalog stamp failed validation: run python3 ${STAMP_PY#"${PACK_ROOT}/"} validate ${manifests[*]}"
  else
    echo "notice: stamp catalog is empty (assets/templates/stamps has no <name>/stamp.json)" >&2
  fi
fi

echo "stamp conventions OK"
