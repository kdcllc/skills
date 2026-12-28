#!/usr/bin/env bash
# Offline tests for scripts/adopters/refresh.py and its contracts
# (tests/adopters/test_*.py). A failing `curl` stub sits first on PATH, the
# tokens are dummies and proxies point at a closed port, so nothing reaches the
# network.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/adopters-tests.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

printf '#!/usr/bin/env bash\necho "curl called: $*" >&2\nexit 99\n' > "$TMP/curl"
chmod +x "$TMP/curl"
export PATH="$TMP:$PATH"
export ADOPTERS_SEARCH_TOKEN=dummy-search-token
export GITHUB_TOKEN=dummy-github-token
export https_proxy=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9

cd "$REPO"
rc=0
python3 -I -m unittest discover -v -s tests/adopters -p 'test_*.py' >"$TMP/out" 2>&1 || rc=$?
cat "$TMP/out"

passed="$(grep -cE '(^| )\.\.\. ok$' "$TMP/out" || true)"
failed="$(grep -cE '^(FAIL|ERROR):' "$TMP/out" || true)"
echo "PASS: $passed FAIL: $failed"
[ "$rc" -eq 0 ] && [ "$failed" -eq 0 ] && [ "$passed" -gt 0 ]
