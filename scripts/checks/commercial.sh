#!/usr/bin/env bash
set -euo pipefail

# Usage: scripts/checks/commercial.sh [repo-root]
# Repo-wide guard for the commercial surfaces: required files, the waitlist URL,
# no prices, funding sources, the README hero GIF, the MIT license, the 5 MiB
# file limit and the plugin directory build sources. Needs only bash, git (inside
# a work tree) and standard tools. Run by scripts/validate-skills.sh.

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"

errors=0
fail() {
  echo "error: commercial: $*" >&2
  errors=$((errors + 1))
}

HERO="docs/assets/agent-kit-hero.gif"
HERO_MAX_BYTES=2097152
FILE_MAX_BYTES=5242880
PLUGIN_JSON="scripts/directory/plugin.json"
ICON="docs/assets/kdcllc-skills-icon.png"

check_files() {
  local rel
  for rel in COMMERCIAL.md SUPPORT.md .github/FUNDING.yml docs/teams.md \
    docs/case-studies/index.md "$HERO"; do
    [[ -f "${ROOT}/${rel}" ]] || fail "missing required file: ${rel}"
  done
}

check_waitlist() {
  local rel
  # The URL must end there: a longer path or slug is a different page.
  local re='https://kingdavidconsulting\.com/agent-kit($|[^A-Za-z0-9/_-])'
  for rel in README.md COMMERCIAL.md SUPPORT.md docs/teams.md docs/case-studies/index.md \
    skills/agent-kit/README.md .claude-plugin/marketplace.json \
    .cursor-plugin/marketplace.json .cursor-plugin/plugin.json; do
    grep -qE "$re" "${ROOT}/${rel}" 2>/dev/null || fail "${rel}: waitlist URL not found"
  done
}

check_prices() {
  local f hit
  for f in "${ROOT}/README.md" "${ROOT}/COMMERCIAL.md" "${ROOT}/SUPPORT.md" \
    "${ROOT}/docs/teams.md" "${ROOT}"/docs/case-studies/*.md; do
    [[ -f "$f" ]] || continue
    hit="$(grep -nE '\$[0-9]' "$f" || true)"
    [[ -z "$hit" ]] || fail "${f#"${ROOT}"/}: price found at line ${hit%%:*}"
  done
}

check_funding() {
  local f="${ROOT}/.github/FUNDING.yml"
  [[ -f "$f" ]] || return 0
  grep -qE '^github:[[:space:]]*\[[[:space:]]*kdcllc[[:space:]]*\][[:space:]]*$' "$f" \
    || fail ".github/FUNDING.yml: expected 'github: [kdcllc]'"
  grep -qE "^custom:.*[\"'[:space:]]https://www\.buymeacoffee\.com/vyve0og([\"',[:space:]]|\]|$)" "$f" \
    || fail ".github/FUNDING.yml: expected the Buy Me a Coffee custom URL"
}

check_hero() {
  local f="${ROOT}/${HERO}" size
  [[ -f "$f" ]] || return 0
  size="$(wc -c < "$f")"
  (( size <= HERO_MAX_BYTES )) || fail "${HERO}: larger than ${HERO_MAX_BYTES} bytes"
  [[ "$(head -c 6 "$f" | od -An -tx1 | sed 's/ //g')" == "474946383961" ]] \
    || fail "${HERO}: not a GIF89a file"
}

check_license() {
  local first=""
  [[ -f "${ROOT}/LICENSE" ]] && first="$(head -n 1 "${ROOT}/LICENSE")"
  [[ "${first%$'\r'}" == "MIT License" ]] || fail "LICENSE: first line must be 'MIT License'"
}

# Reads NUL-separated paths relative to ROOT; missing files are skipped.
check_sizes() {
  local rel size
  while IFS= read -r -d '' rel; do
    [[ -f "${ROOT}/${rel}" && ! -L "${ROOT}/${rel}" ]] || continue
    size="$(wc -c < "${ROOT}/${rel}")"
    (( size <= FILE_MAX_BYTES )) \
      || fail "${rel}: ${size} bytes, larger than ${FILE_MAX_BYTES}"
  done
}

# Paths of every file under ROOT except .git/, for a ROOT that is not a work tree.
list_tree() (
  cd "$ROOT" || exit 1
  shopt -s globstar nullglob dotglob
  for rel in **; do
    [[ -f "$rel" && "/${rel}" != */.git/* ]] && printf '%s\0' "$rel"
  done
  true
)

check_file_limit() {
  if [[ -e "${ROOT}/.git" ]]; then
    # A git failure must not pass as "no tracked files".
    if ! git -C "$ROOT" ls-files >/dev/null 2>&1; then
      fail "cannot list tracked files"
      return
    fi
    check_sizes < <(git -C "$ROOT" ls-files -z)
  else
    check_sizes < <(list_tree)
  fi
}

check_directory_sources() {
  local json="${ROOT}/${PLUGIN_JSON}"
  if [[ -f "$json" ]]; then
    grep -qE '"license"[[:space:]]*:[[:space:]]*"MIT"' "$json" \
      || fail "${PLUGIN_JSON}: expected \"license\": \"MIT\""
    grep -qE '"icon"[[:space:]]*:[[:space:]]*"\./assets/icon\.png"' "$json" \
      || fail "${PLUGIN_JSON}: expected \"icon\": \"./assets/icon.png\""
    grep -qE '"privacyPolicyUrl"[[:space:]]*:[[:space:]]*"[^"]*/PRIVACY\.md"' "$json" \
      || fail "${PLUGIN_JSON}: expected a privacyPolicyUrl ending in /PRIVACY.md"
  else
    fail "missing required file: ${PLUGIN_JSON}"
  fi
  [[ -f "${ROOT}/PRIVACY.md" ]] || fail "missing required file: PRIVACY.md"
  if [[ -f "${ROOT}/${ICON}" ]]; then
    [[ "$(head -c 8 "${ROOT}/${ICON}" | od -An -tx1 | sed 's/ //g')" == "89504e470d0a1a0a" ]] \
      || fail "${ICON}: not a PNG file"
  else
    fail "missing required file: ${ICON}"
  fi
}

check_files
check_waitlist
check_prices
check_funding
check_hero
check_license
check_file_limit
check_directory_sources

(( errors == 0 )) || exit 1
echo "commercial: OK"
