#!/usr/bin/env bash
# Repro/guard: `memory.sh check` must accept both sha256 output forms, the GNU text form `<hash>  <name>`
# and the binary-mode form `<hash> *<name>` that Git Bash on Windows prints by default. Fake hashers are
# shell shims created at runtime in a private TMPDIR. MEMORY_SH overrides the implementation under test.
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/memsb.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"

MEMORY_SH="${MEMORY_SH:-$REPO_ROOT/skills/agent-kit/templates/tools/memory.sh}"
case "$MEMORY_SH" in /*) ;; *) MEMORY_SH="$REPO_ROOT/$MEMORY_SH" ;; esac
BASH_BIN="$(command -v bash)"
ORIG_PATH="$PATH"
OS_NAME="$(uname -s 2>/dev/null || echo unknown)"

pass=0; fail=0; skip=0
report() {
  local st="$1" name="$2" det="${3:-}"
  case "$st" in
    PASS) pass=$((pass + 1)); echo "PASS: $name" ;;
    SKIP) skip=$((skip + 1)); echo "SKIP: $name${det:+ -- $det}" ;;
    *) fail=$((fail + 1)); echo "FAIL: $name${det:+ -- $det}" >&2 ;;
  esac
}
trap 'rm -rf "$FIXTURE_TMPDIR"' EXIT

[[ -f "$MEMORY_SH" ]] || { echo "missing implementation $MEMORY_SH" >&2; exit 1; }

WORK="$FIXTURE_TMPDIR/w"
mkdir -p "$WORK/tmp"

# ---- real hasher ----------------------------------------------------------------------------------
REAL_SHA="$(command -v sha256sum 2>/dev/null || true)"
REAL_SED="$(command -v sed)"
if [[ -z "$REAL_SHA" ]]; then
  echo "no sha256sum on this machine; cannot build shims" >&2; exit 1
fi

# ---- store: 3 valid records whose sha256 matches the body ------------------------------------------
STORE="$WORK/store"
mkdir -p "$STORE/_memory/records/2026/01"
i=1
while [[ $i -le 3 ]]; do
  b="record body $i"$'\n'
  s="$(printf '%s' "$b" | "$REAL_SHA" | cut -d' ' -f1)"
  id="$(printf '20260101T0000%02dZ-%s' "$i" "${s:0:8}")"
  {
    printf -- '---\nid: %s\nkind: fact\ntitle: "t%s"\ndate: 2026-01-01\nsource: ""\ncommit: none\nharness: ""\ntags: []\nsupersedes: []\nsha256: %s\n---\n' "$id" "$i" "$s"
    printf '%s' "$b"
  } > "$STORE/_memory/records/2026/01/$id.md"
  i=$((i + 1))
done

# ---- shims (wrapper scripts, never symlinks or copies) ---------------------------------------------
# mkshim <path> <body-line>: executable POSIX sh script, LF endings.
mkshim() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }

BIN_SHIM="$WORK/shim-binary"; mkdir -p "$BIN_SHIM"      # sha256sum printing '<hash> *<name>'
mkshim "$BIN_SHIM/sha256sum" "\"$REAL_SHA\" \"\$@\" | \"$REAL_SED\" 's/^\\([0-9a-f]*\\)  /\\1 */'"

TXT_SHIM="$WORK/shim-text"; mkdir -p "$TXT_SHIM"        # sha256sum printing '<hash>  <name>'
mkshim "$TXT_SHIM/sha256sum" "\"$REAL_SHA\" \"\$@\" | \"$REAL_SED\" 's/^\\([0-9a-f]*\\) \\*/\\1  /'"

HIDE="$WORK/hide"; mkdir -p "$HIDE"                     # PATH with every tool except sha256sum
for c in bash sh awk sed grep tr cat cp mv rm mkdir mktemp find wc head tail od cmp git dirname basename \
         date sort cut id pwd diff touch env ln ls xargs uname readlink realpath chmod stat tee uniq paste \
         comm expr sleep true false test echo; do
  p=""; for d in /usr/bin /bin; do [[ -x "$d/$c" && ! -d "$d/$c" ]] && { p="$d/$c"; break; }; done
  [[ -n "$p" ]] || p="$(type -P "$c" 2>/dev/null)"
  [[ -n "$p" && "$p" == /* ]] || continue
  mkshim "$HIDE/$c" "exec \"$p\" \"\$@\""
done
# shasum accepting '-a 256' and printing the binary form; the hash comes from the real sha256sum.
mkshim "$HIDE/shasum" "[ \"\$1\" = -a ] && [ \"\$2\" = 256 ] || exit 2
shift 2
\"$REAL_SHA\" \"\$@\" | \"$REAL_SED\" 's/^\\([0-9a-f]*\\)  /\\1 */'"

# ---- runner -----------------------------------------------------------------------------------------
# run_case <name> <PATH value>: check the private store, assert exit 0, 'check ok', no 'syntax error'.
run_case() {
  local name="$1" p="$2" out="$WORK/$1.out" err="$WORK/$1.err" rc
  PATH="$p" TMPDIR="$WORK/tmp" "$BASH_BIN" "$MEMORY_SH" check --root "$STORE" > "$out" 2> "$err"
  rc=$?
  if [[ $rc -ne 0 ]]; then
    report FAIL "$name" "exit $rc; $(head -n 3 "$err" | tr '\n' '|')"
  elif ! grep -qF 'memory: check ok' "$out"; then
    report FAIL "$name" "stdout lacks 'memory: check ok': $(head -n 3 "$out" | tr '\n' '|')"
  elif grep -qF 'syntax error' "$err"; then
    report FAIL "$name" "stderr has syntax error: $(head -n 3 "$err" | tr '\n' '|')"
  else
    report PASS "$name"
  fi
}

# binary-sha256sum
run_case binary-sha256sum "$BIN_SHIM:$ORIG_PATH"

# binary-shasum: probe that the restricted PATH hides sha256sum yet keeps the pipeline tools working.
probe_ok=1
if ( PATH="$HIDE"; command -v sha256sum >/dev/null 2>&1 ); then probe_ok=0; fi
if [[ $probe_ok -eq 1 ]]; then
  pr="$(PATH="$HIDE"; printf 'a\nb\n' | awk '{print $0 "x"}' | grep x | xargs echo 2>/dev/null)"
  [[ "$pr" == "ax bx" ]] || probe_ok=0
fi
if [[ $probe_ok -eq 1 ]]; then
  run_case binary-shasum "$HIDE"
elif [[ "$OS_NAME" == Linux* ]]; then
  report FAIL "binary-shasum" "restricted PATH probe failed on Linux"
else
  report SKIP "binary-shasum" "cannot hide sha256sum on $OS_NAME (restricted PATH probe failed)"
fi

# text-mode
run_case text-mode "$TXT_SHIM:$ORIG_PATH"

# native
printf x > "$WORK/probe.txt"
nl="$(cd "$WORK" && sha256sum probe.txt 2>/dev/null)"
case "$nl" in
  *" *probe.txt") echo "native sha256sum form: binary" ;;
  *) echo "native sha256sum form: text" ;;
esac
run_case native "$ORIG_PATH"

echo
echo "PASS: $pass   FAIL: $fail   SKIP: $skip"
[[ "$fail" -eq 0 ]]
