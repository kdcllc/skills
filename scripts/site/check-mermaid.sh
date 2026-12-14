#!/usr/bin/env bash
# Lint (and render) every ```mermaid block. Usage: check-mermaid.sh [--lint-only] [files...]
# Default files: docs/index.md and docs/skills/**/*.md. Env MERMAID_PUPPETEER_CONFIG overrides
# the puppeteer config (default: {"args":["--no-sandbox"]}).
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
lint_only=0; files=()
for a in "$@"; do
  case "$a" in --lint-only) lint_only=1 ;; *) files+=("$a") ;; esac
done
if [ ${#files[@]} -eq 0 ]; then
  cd "$root"
  files=(docs/index.md)
  while IFS= read -r f; do files+=("$f"); done < <(find docs/skills -name '*.md' | sort)
fi
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cfg="${MERMAID_PUPPETEER_CONFIG:-}"
if [ -z "$cfg" ]; then cfg="$tmp/puppeteer.json"; echo '{"args":["--no-sandbox"]}' > "$cfg"; fi
fail=0; total=0
for f in "${files[@]}"; do
  [ -f "$f" ] || { echo "FAIL $f:0 file not found"; fail=$((fail+1)); continue; }
  rm -f "$tmp"/blk-*.mmd
  # split blocks: blk-<startline>.mmd
  awk -v d="$tmp" '
    /^[ ]{0,3}```mermaid[ \t]*$/ && !inb { inb=1; out=sprintf("%s/blk-%06d.mmd", d, NR+1); printf "" > out; next }
    inb && /^[ ]{0,3}```[ \t]*$/ { inb=0; close(out); next }
    inb { print >> out }
  ' "$f"
  for b in "$tmp"/blk-*.mmd; do
    [ -e "$b" ] || continue
    total=$((total+1))
    line=$((10#$(basename "$b" .mmd | sed 's/blk-//')))
    first="$(grep -m1 -v '^[[:space:]]*$' "$b" || true)"
    first="${first#"${first%%[![:space:]]*}"}"
    reason=""
    if grep -q '%%{init' "$b"; then reason="contains %%{init directive"
    elif [[ "$first" != flowchart* && "$first" != sequenceDiagram* && "$first" != stateDiagram-v2* ]]; then
      reason="diagram type not allowed (first line: ${first:-<empty>})"
    fi
    if [ -z "$reason" ] && [ "$lint_only" = 0 ]; then
      if ! npx -y @mermaid-js/mermaid-cli -p "$cfg" -i "$b" -o "$b.svg" >"$b.log" 2>&1; then
        reason="render failed: $(grep -m1 -iE 'error|parse' "$b.log" || tail -1 "$b.log")"
      fi
    fi
    if [ -n "$reason" ]; then echo "FAIL $f:$line $reason"; fail=$((fail+1)); fi
  done
done
echo "mermaid check: $total block(s), $fail failure(s)"
[ "$fail" -eq 0 ]
