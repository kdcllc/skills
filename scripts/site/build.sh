#!/usr/bin/env bash
# Build (or serve) the MkDocs site locally. Usage: build.sh [--site-dir DIR] [--serve]
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
site_dir=""; serve=0
while [ $# -gt 0 ]; do
  case "$1" in
    --site-dir) site_dir="${2:?--site-dir needs a value}"; shift 2 ;;
    --serve) serve=1; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
venv=.venv-docs; stamp="$venv/.requirements.stamp"
if [ ! -x "$venv/bin/mkdocs" ] || [ ! -f "$stamp" ] || [ requirements-docs.txt -nt "$stamp" ]; then
  [ -d "$venv" ] || python3 -m venv "$venv"
  "$venv/bin/python" -m pip install --quiet -r requirements-docs.txt
  touch "$stamp"
fi
if [ "$serve" = 1 ]; then
  exec "$venv/bin/mkdocs" serve
fi
args=(build --strict)
[ -n "$site_dir" ] && args+=(-d "$site_dir")
"$venv/bin/mkdocs" "${args[@]}"
