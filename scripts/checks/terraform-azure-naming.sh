#!/usr/bin/env bash
# Guards the naming contract: one naming module rendered from convention.json,
# library modules that take `name`, and no hand-interpolated names in anything
# the pack ships as a template.
#
# Usage: scripts/checks/terraform-azure-naming.sh [repo-root]. Run by scripts/validate-skills.sh.
set -euo pipefail

PACK_ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
SKILLS_DIR="${PACK_ROOT}/skills"

fail() {
  echo "error: terraform-azure-naming: $*" >&2
  exit 1
}

NAMING_DIR="${SKILLS_DIR}/terraform-azure/assets/templates/naming"
NAMING_REF="${SKILLS_DIR}/terraform-azure/references/naming.md"
CONVENTIONS="${SKILLS_DIR}/terraform-azure/references/ai-conventions.md"
PROCESS="${SKILLS_DIR}/terraform-azure/references/operating-process.md"
MAIN_SKILL="${SKILLS_DIR}/terraform-azure/SKILL.md"
MODULES_SKILL="${SKILLS_DIR}/terraform-azure-modules/SKILL.md"
UPGRADE_SKILL="${SKILLS_DIR}/terraform-azure-upgrade/SKILL.md"
STACK_MAIN="${SKILLS_DIR}/terraform-azure/assets/templates/stack/main.tf.tmpl"
STACK_DATA="${SKILLS_DIR}/terraform-azure/assets/templates/stack/data.tf.tmpl"
MODULE_VARS="${SKILLS_DIR}/terraform-azure/assets/templates/module/variables.tf.tmpl"
MODULE_MAIN="${SKILLS_DIR}/terraform-azure/assets/templates/module/main.tf.tmpl"
STACK_DECISION="${SKILLS_DIR}/terraform-azure/assets/templates/stack-decision.md"
NAMING_DECISION="${SKILLS_DIR}/terraform-azure/assets/templates/naming-decision.md"

require_string() {
  local file="$1" needle="$2"
  [[ -f "$file" ]] || fail "missing file: ${file#"${PACK_ROOT}/"}"
  LC_ALL=C grep -qF -- "$needle" "$file" ||
    fail "${file#"${PACK_ROOT}/"} must document: ${needle}"
}

# 1. The naming module ships complete. Consumers copy these verbatim.
for rel in main.tf variables.tf outputs.tf providers.tf rules.json convention.json README.md \
  tests/convention.tftest.hcl tests/engine.tftest.hcl; do
  [[ -f "${NAMING_DIR}/${rel}" ]] || fail "naming module template missing: assets/templates/naming/${rel}"
done

# 1b. It is a pure module: no resources, no provider, no backend.
if grep -En '^(resource|provider|data) "' "${NAMING_DIR}"/*.tf 2>/dev/null; then
  fail "naming module must contain no resource, data or provider blocks"
fi
if grep -Eqn 'backend "' "${NAMING_DIR}"/*.tf 2>/dev/null; then
  fail "naming module must not declare a backend"
fi

# 2. The contract stays documented where agents read it.
require_string "$NAMING_REF" 'Menu 0'
require_string "$NAMING_REF" 'convention.json'
require_string "$NAMING_REF" 'rules.json'
require_string "$NAMING_REF" 'never truncate'
require_string "$NAMING_REF" 'module.naming.resource_group'
require_string "$NAMING_REF" 'tests/convention.tftest.hcl'

require_string "$MAIN_SKILL" 'Menu 0 — Naming convention'
require_string "$MAIN_SKILL" 'module.naming'
require_string "$CONVENTIONS" 'modules/naming'
require_string "$CONVENTIONS" 'never'
require_string "$PROCESS" 'Naming convention'
require_string "$PROCESS" 'naming_convention'
require_string "$MODULES_SKILL" 'module.naming'
require_string "$MODULES_SKILL" 'variable "name"'
require_string "$UPGRADE_SKILL" 'naming'

# 3. Templates render names through the module and record the convention.
require_string "$STACK_MAIN" 'module "naming"'
require_string "$STACK_MAIN" 'module.naming.resource_group'
require_string "$STACK_DATA" 'module.naming.resource_group'
require_string "$STACK_DATA" 'module.naming.names'
require_string "$MODULE_VARS" 'variable "name"'
require_string "$MODULE_MAIN" 'var.name'
require_string "$STACK_DECISION" 'naming_convention'
require_string "$NAMING_DECISION" 'violations_reviewed'

# 4. No shipped template assembles a name by hand. Only the naming module itself
#    (the renderer) may reference the naming inputs inside a string.
if grep -rEn --exclude-dir=naming '"[^"]*\$\{var\.(organization_name|resource|environment)\}' \
  "${SKILLS_DIR}/terraform-azure/assets/templates" 2>/dev/null; then
  fail "hand-interpolated resource name in a shipped template — names come from module.naming"
fi
if grep -rEn --exclude-dir=naming 'name_segment|upstream_rg' "${SKILLS_DIR}/terraform-azure/assets/templates" 2>/dev/null; then
  fail "superseded naming mechanism (name_segment / local.upstream_rg) in a shipped template"
fi

# 5. The default convention carries every domain-catalog row with its segment,
#    so the two never drift. Rows are read from the catalog table in
#    ai-conventions.md: | <tier> | `<domain>` | `<segment>` | ...
while IFS='|' read -r _ _tier domain segment _; do
  domain="$(tr -d '` ' <<<"$domain")"
  segment="$(tr -d '` ' <<<"$segment")"
  [[ -n "$domain" ]] || continue
  [[ "$segment" == "—"* || "$segment" == "-"* ]] && segment=""
  grep -qE "\"${domain}\": *\"${segment}\"" "${NAMING_DIR}/convention.json" ||
    fail "domain catalog row '${domain}' (segment '${segment}') missing from assets/templates/naming/convention.json domains"
done < <(grep -E '^\| [0-9]+ \| `[a-z-]+` \|' "$CONVENTIONS")

echo "naming conventions OK"
