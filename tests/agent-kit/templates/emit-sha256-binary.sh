#!/usr/bin/env bash
# Guard: emit.sh batched hashing (sha256_emit_contents_batch) must survive binary-mode hasher output
# `<hash> *<name>` (Git Bash on Windows default). One emit runs twice, with a text-mode and a binary-mode
# sha256sum shim on PATH. Each shim logs one line per invocation. Asserts: both runs exit 0, manifest `files`
# hashes are identical, and the binary run launches the hasher exactly as often as the text run (a broken
# parse would fall back to one hasher launch per file). EMIT_SH overrides the implementation under test.
#
# Exit 0 when no FAIL; 1 otherwise.
set -u

export LC_ALL=C
export EMIT_DATE=2026-09-03

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
FIXTURE_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/emitsb.XXXXXX")" || exit 1
export TMPDIR="$FIXTURE_TMPDIR"
# shellcheck source=../lib/fixture-root.sh
. "$HERE/../lib/fixture-root.sh"

EMIT_SH="${EMIT_SH:-$REPO_ROOT/skills/agent-kit/bin/emit.sh}"
case "$EMIT_SH" in /*) ;; *) EMIT_SH="$REPO_ROOT/$EMIT_SH" ;; esac
KIT="$(cd "$(dirname "$EMIT_SH")/.." && pwd)"
FIXTURE="$REPO_ROOT/tests/agent-kit/fixtures/self-answers.json"
BASH_BIN="$(command -v bash)"
ORIG_PATH="$PATH"

pass=0; fail=0
report() { # report <PASS|FAIL> <name> [detail]
  local st="$1" name="$2" det="${3:-}"
  case "$st" in
    PASS) pass=$((pass + 1)); echo "PASS: $name" ;;
    *) fail=$((fail + 1)); echo "FAIL: $name${det:+ -- $det}" >&2 ;;
  esac
}
trap 'rm -rf "$FIXTURE_TMPDIR"' EXIT

[[ -f "$EMIT_SH" ]] || { echo "missing implementation $EMIT_SH" >&2; exit 1; }
REAL_SHA=""
for d in /usr/bin /bin; do [[ -x "$d/sha256sum" ]] && { REAL_SHA="$d/sha256sum"; break; }; done
[[ -n "$REAL_SHA" ]] || REAL_SHA="$(command -v sha256sum 2>/dev/null || true)"
[[ -n "$REAL_SHA" ]] || { echo "no sha256sum on this machine; cannot build shims" >&2; exit 1; }
REAL_SED=""
for d in /usr/bin /bin; do [[ -x "$d/sed" ]] && { REAL_SED="$d/sed"; break; }; done
[[ -n "$REAL_SED" ]] || REAL_SED="$(command -v sed)"

WORK="$FIXTURE_TMPDIR/w"
mkdir -p "$WORK"

# Shims log one line per invocation. text -> '<hash>  <name>', binary -> '<hash> *<name>'.
mkshim() { # dir mode log
  mkdir -p "$1"
  {
    printf '#!/bin/sh\n'
    printf 'echo x >> "%s"\n' "$3"
    if [ "$2" = binary ]; then
      printf '"%s" "$@" | "%s" '"'"'s/^\\([0-9a-f]*\\)  /\\1 */'"'"'\n' "$REAL_SHA" "$REAL_SED"
    else
      printf 'exec "%s" "$@"\n' "$REAL_SHA"
    fi
  } > "$1/sha256sum"
  chmod +x "$1/sha256sum"
}

count_lines() { if [ -f "$1" ]; then wc -l < "$1" | tr -d ' '; else echo 0; fi; }

run_mode() { # mode -> sets RC_<mode>, root in ROOT_<mode>
  local mode="$1" log="$WORK/$1.log" root rc=0
  : > "$log"
  mkshim "$WORK/shim-$mode" "$mode" "$log"
  root="$(mktemp -d "$WORK/root-$mode.XXXXXX")" || exit 1
  assert_fixture_root "$root" || exit 1
  PATH="$WORK/shim-$mode:$ORIG_PATH" "$BASH_BIN" "$EMIT_SH" --root "$root" --kit "$KIT" --answers "$FIXTURE" \
    > "$WORK/$mode.out" 2> "$WORK/$mode.err" || rc=$?
  eval "RC_$mode=$rc; ROOT_$mode=\$root"
}

# files{} hashes, installedAt dropped.
files_block() { grep -v '"installedAt"' "$1/orchestration-kit.manifest.json" | sed -n '/^  "files": {/,/^  }/p'; }

run_mode text
run_mode binary

# Sanity: the shims really print the two forms (so the test cannot pass vacuously).
printf x > "$WORK/probe.txt"
if [[ "$(cd "$WORK" && "$WORK/shim-text/sha256sum" probe.txt)" == *"  probe.txt" ]] \
  && [[ "$(cd "$WORK" && "$WORK/shim-binary/sha256sum" probe.txt)" == *" *probe.txt" ]]; then
  report PASS "shims print text form and binary form"
else
  report FAIL "shims print text form and binary form"
fi

if [ "$RC_text" -eq 0 ]; then report PASS "text-mode emit exits 0"
else report FAIL "text-mode emit exits 0" "rc=$RC_text $(head -n 3 "$WORK/text.err" | tr '\n' '|')"; fi
if [ "$RC_binary" -eq 0 ]; then report PASS "binary-mode emit exits 0"
else report FAIL "binary-mode emit exits 0" "rc=$RC_binary $(head -n 3 "$WORK/binary.err" | tr '\n' '|')"; fi

ft="$(files_block "$ROOT_text")"
fb="$(files_block "$ROOT_binary")"
if [ -n "$ft" ] && [ "$ft" = "$fb" ]; then
  report PASS "manifest files hashes identical between text and binary runs"
else
  report FAIL "manifest files hashes identical between text and binary runs" "text=$(printf '%s' "$ft" | wc -l) lines, binary=$(printf '%s' "$fb" | wc -l) lines"
fi

nt="$(count_lines "$WORK/text.log")"
nb="$(count_lines "$WORK/binary.log")"
if [ "$nt" -gt 0 ] && [ "$nb" -eq "$nt" ]; then
  report PASS "binary-mode hasher invocations equal text-mode ($nb)"
else
  report FAIL "binary-mode hasher invocations equal text-mode" "text=$nt binary=$nb"
fi

echo "SUMMARY: pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
