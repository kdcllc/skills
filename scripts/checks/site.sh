#!/usr/bin/env bash
set -euo pipefail

# Usage: scripts/checks/site.sh [repo-root]
# Drift guard for the GitHub Pages site: every skill needs a complete page,
# and the pages, nav and home catalog must match the skill set. Needs only
# bash and standard tools. Run by scripts/validate-skills.sh.

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"

fail() {
  echo "error: site: $*" >&2
  exit 1
}

REQUIRED_FILES="mkdocs.yml requirements-docs.txt scripts/site/hooks.py .github/workflows/pages.yml"

# Page path (docs-relative) for a skill name.
page_rel() {
  if [[ "$1" == "agent-kit" ]]; then
    echo "skills/agent-kit/index.md"
  else
    echo "skills/$1.md"
  fi
}

check_required() {
  local rel
  [[ -d "${ROOT}/docs" ]] || fail "missing required path: docs/"
  [[ -f "${ROOT}/mkdocs.yml" ]] || fail "missing required path: mkdocs.yml"
  for rel in $REQUIRED_FILES; do
    [[ -f "${ROOT}/${rel}" ]] || fail "missing required path: ${rel}"
  done
}

check_skill_pages() {
  local skill_md name rel rel_re page n
  for skill_md in "${ROOT}"/skills/*/SKILL.md; do
    [[ -f "$skill_md" ]] || continue
    name="$(basename "$(dirname "$skill_md")")"
    rel="$(page_rel "$name")"
    page="${ROOT}/docs/${rel}"
    [[ -f "$page" ]] || fail "docs/${rel}: missing page for skill ${name}"

    n="$(grep -cxF '## How it works' "$page" || true)"
    [[ "$n" == "1" ]] || fail "docs/${rel}: expected exactly one '## How it works' line, found ${n}"

    n="$(grep -cxF '```mermaid' "$page" || true)"
    [[ "$n" -ge 1 ]] || fail "docs/${rel}: no mermaid block"

    n="$(grep -cxF "<!-- include-readme: ${name} -->" "$page" || true)"
    [[ "$n" == "1" ]] || fail "docs/${rel}: expected exactly one '<!-- include-readme: ${name} -->' marker, found ${n}"

    rel_re="$(printf '%s' "$rel" | sed 's/\./\\./g')"
    grep -qE "^[[:space:]]*-[[:space:]]+([^#]*:[[:space:]]+)?${rel_re}[[:space:]]*$" "${ROOT}/mkdocs.yml" \
      || fail "mkdocs.yml: nav does not reference ${rel}"
    awk -v l="](${rel})" '!/^[[:space:]]*<!--/ && index($0, l) { found = 1 } END { exit !found }' \
      "${ROOT}/docs/index.md" || fail "docs/index.md: no link to ${rel}"
  done
}

check_reverse() {
  local page name f marker
  for page in "${ROOT}"/docs/skills/*.md "${ROOT}/docs/skills/agent-kit/index.md"; do
    [[ -f "$page" ]] || continue
    if [[ "$page" == */docs/skills/agent-kit/index.md ]]; then
      name="agent-kit"
    else
      name="$(basename "$page" .md)"
    fi
    [[ -f "${ROOT}/skills/${name}/SKILL.md" ]] \
      || fail "${page#"${ROOT}"/}: page has no matching skills/${name}/SKILL.md"
  done
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    while IFS= read -r marker; do
      name="$(echo "$marker" | sed -E 's/^<!-- include-readme: *([^ ]+) *-->.*$/\1/')"
      [[ -f "${ROOT}/skills/${name}/README.md" ]] \
        || fail "${f#"${ROOT}"/}: include-readme names '${name}' but skills/${name}/README.md does not exist"
    done < <(grep -E '^<!-- include-readme:' "$f" || true)
  done < <(find "${ROOT}/docs" -type f -name '*.md')
}

check_todo() {
  local hits
  hits="$(grep -rn 'TODO(site)' "${ROOT}/docs" "${ROOT}/mkdocs.yml" 2>/dev/null || true)"
  if [[ -n "$hits" ]]; then
    echo "$hits" >&2
    fail "unresolved TODO(site) marker"
  fi
}

check_mermaid() {
  local f out
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    out="$(awk '
      !inb && /^[[:space:]]*(```+|~~~+)[[:space:]]*mermaid[[:space:]]*$/ {
        line = $0; sub(/^[[:space:]]+/, "", line)
        fc = substr(line, 1, 1); fl = 0
        while (substr(line, fl + 1, 1) == fc) fl++
        inb = 1; first = 1; next
      }
      inb {
        line = $0; sub(/^[[:space:]]+/, "", line); sub(/[[:space:]]+$/, "", line)
        k = 0; while (substr(line, k + 1, 1) == fc) k++
        if (k >= fl && k == length(line)) { inb = 0; next }
        if (first && line == "") next
        if (first) {
          first = 0
          if (line !~ /^(flowchart|sequenceDiagram|stateDiagram-v2)/)
            printf "line %d: mermaid block must start with flowchart, sequenceDiagram or stateDiagram-v2\n", NR
        }
        if (line ~ /%%\{init/) printf "line %d: mermaid block must not contain %%%%{init\n", NR
      }
    ' "$f")"
    if [[ -n "$out" ]]; then
      echo "$out" >&2
      fail "${f#"${ROOT}"/}: invalid mermaid block"
    fi
  done < <(find "${ROOT}/docs/index.md" "${ROOT}/docs/skills" -type f -name '*.md')
}

check_no_skill_md() {
  local hit
  hit="$(find "${ROOT}/docs" -name 'SKILL.md' | head -n 1)"
  [[ -z "$hit" ]] || fail "${hit#"${ROOT}"/}: SKILL.md must not exist under docs/"
}

check_use_it() {
  local readme name out found n todo
  for readme in "${ROOT}"/skills/*/README.md; do
    [[ -f "$readme" ]] || continue
    name="$(basename "$(dirname "$readme")")"
    out="$(awk '
      { sub(/\r$/, "") }
      fence {
        t = $0; sub(/^[[:space:]]+/, "", t); sub(/[[:space:]]+$/, "", t)
        k = 0; while (substr(t, k + 1, 1) == fc) k++
        if (k >= fl && k == length(t)) { fence = 0; if (in_sec && $0 ~ /TODO/) todo = 1; next }
      }
      !fence && /^[[:space:]]*(```+|~~~+)/ {
        t = $0; sub(/^[[:space:]]+/, "", t)
        fc = substr(t, 1, 1); fl = 0
        while (substr(t, fl + 1, 1) == fc) fl++
        fence = 1; if (in_sec && $0 ~ /TODO/) todo = 1; next
      }
      !fence && /^## / { in_sec = ($0 == "## Use it"); if (in_sec) found = 1; next }
      in_sec {
        if (!fence && /^### /) n++
        if ($0 ~ /TODO/) todo = 1
      }
      END { printf "%d %d %d\n", found + 0, n + 0, todo + 0 }
    ' "$readme")"
    read -r found n todo <<< "$out"
    if [[ "$found" != "1" || "$n" -lt 2 ]]; then
      fail "skills/${name}/README.md: needs a '## Use it' section with at least two '### ' scenarios"
    fi
    [[ "$todo" == "0" ]] || fail "skills/${name}/README.md: '## Use it' still has TODO"
  done
}

check_required
check_skill_pages
check_reverse
check_todo
check_mermaid
check_no_skill_md
check_use_it
echo "site: OK"
