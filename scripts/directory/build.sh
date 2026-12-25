#!/usr/bin/env bash
# Assemble the Claude plugin directory build of this repository.
# Usage: build.sh [out-dir]   (default: a fresh temporary directory)
# The out-dir must be empty or absent. Its path is printed on success.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

if [ "$#" -gt 0 ] && [ -n "$1" ]; then
  out="$1"
  if [ -e "$out" ] && { [ ! -d "$out" ] || [ -n "$(ls -A -- "$out")" ]; }; then
    echo "build.sh: out-dir is not an empty directory: $out" >&2
    exit 1
  fi
  mkdir -p -- "$out"
else
  out="$(mktemp -d)"
fi
out="$(cd -- "$out" && pwd)"

cd "$root"
mkdir -p "$out/.claude-plugin" "$out/assets" "$out/skills"

# Tracked skill files only, so gitignored data never ships. Index entries that
# are missing from the working tree are skipped.
list="$(mktemp)"
trap 'rm -f "$list"' EXIT
git ls-files -z skills/ >"$list"
while IFS= read -r -d '' file; do
  if [ -L "$file" ]; then
    echo "build.sh: symbolic link not allowed: $file" >&2
    exit 1
  fi
  [ -f "$file" ] || continue
  mkdir -p "$out/$(dirname "$file")"
  cp -p "$file" "$out/$file"
done <"$list"

cp scripts/directory/plugin.json "$out/.claude-plugin/plugin.json"
# Stamp the build (never the source) so each published commit has a new version.
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  echo "build.sh: warning: shallow clone, commit count is not monotonic; keeping the template version" >&2
elif count="$(git rev-list --count HEAD)"; then
  sed -i.bak -E "s/(\"version\": \"1\.0\.)[0-9]+\"/\1${count}\"/" "$out/.claude-plugin/plugin.json"
  rm -f "$out/.claude-plugin/plugin.json.bak"
  stamped="$(sed -n -E 's/.*"version": "([^"]*)".*/\1/p' "$out/.claude-plugin/plugin.json")"
  if [ "$stamped" != "1.0.$count" ]; then
    echo "build.sh: version stamp failed: expected 1.0.$count, got '$stamped'" >&2
    exit 1
  fi
else
  echo "build.sh: warning: cannot count commits; keeping the template version" >&2
fi
cp scripts/directory/README.md "$out/README.md"
cp LICENSE PRIVACY.md "$out/"
cp docs/assets/kdcllc-skills-icon.png "$out/assets/icon.png"

skills=0
for dir in "$out"/skills/*/; do
  if [ ! -f "${dir}SKILL.md" ]; then
    echo "build.sh: skill folder without SKILL.md: ${dir#"$out"/}" >&2
    exit 1
  fi
  skills=$((skills + 1))
done
[ "$skills" -gt 0 ]

big="$(find "$out" -type f -size +5242880c)"
if [ -n "$big" ]; then
  printf 'build.sh: files over 5 MiB:\n%s\n' "$big" >&2
  exit 1
fi

printf '%s\n' "$out"
