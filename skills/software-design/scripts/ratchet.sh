#!/usr/bin/env bash
# software-design ratchet (contract section 7): fails on any new fingerprint or count increase,
# rewrites design/baseline/ downward when violations are fixed, never raises it.
# Called by `gate --scope full` with no arguments from the repo root.
#   new fingerprint  -> `path:0 ratchet/new <tool>|<rule> message`        (exit 2)
#   count rose       -> `design/baseline/counts.txt:0 ratchet/count <tool> <old>→<new>` (exit 2)
#   fewer            -> baseline files rewritten downward, prints nothing (exit 0)
#   unchanged        -> silent exit 0; infra error -> one stderr line, exit 1
# With git, also compares the working-tree baseline against HEAD's so an unstaged or hand-edited
# increase is caught (diff-guard only sees staged/committed changes). The comparison is skipped
# while HEAD has no design/baseline yet (first adoption, before the baseline is committed).
# Bash 3.2-compatible, POSIX tools only.

SD_SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$SD_SCRIPTS/lib/common.sh"

BL=design/baseline
[ -d "$BL" ] || exit 0

TMP="$(mktemp -d "${TMPDIR:-/tmp}/sd-ratchet.XXXXXX")" || exit 1
trap 'rm -rf "${TMP:?}"' EXIT
: >"$TMP/viol"
INFRA=""

# new_lines TOOL: stdin fingerprints `tool|rule|path|msg` -> violation lines.
new_lines() {
  awk -v t="$1" '{ i = index($0, "|"); r = substr($0, i + 1); j = index(r, "|")
    rule = substr(r, 1, j - 1); r = substr(r, j + 1); k = index(r, "|")
    printf "%s:0 ratchet/new %s|%s %s\n", substr(r, 1, k - 1), t, rule, substr(r, k + 1) }'
}
count_line() { # tool old new
  printf '%s:0 ratchet/count %s %s\xe2\x86\x92%s\n' "$BL/counts.txt" "$1" "$2" "$3"
}

# --- working-tree baseline vs HEAD (catches unstaged / hand-edited increases) ------------------
if git rev-parse --is-inside-work-tree >/dev/null 2>&1 && git rev-parse --verify -q HEAD >/dev/null 2>&1 &&
  [ -n "$(git ls-tree -r --name-only HEAD -- "$BL" 2>/dev/null)" ]; then
  for f in "$BL"/*.txt; do
    [ -f "$f" ] || continue
    b="${f##*/}"
    git show "HEAD:$BL/$b" >"$TMP/head" 2>/dev/null || : >"$TMP/head"
    if [ "$b" = counts.txt ]; then
      while read -r tool n _; do
        [ -n "$tool" ] || continue
        old="$(awk -v t="$tool" '$1 == t { print $2 }' "$TMP/head")"
        [ -n "$old" ] || old=0
        if [ "$n" -gt "$old" ] 2>/dev/null; then count_line "$tool" "$old" "$n" >>"$TMP/viol"; fi
      done <"$f"
    else
      tool="${b%.txt}"; tool="${tool#*-}"
      LC_ALL=C sort -u "$TMP/head" >"$TMP/h.s"
      LC_ALL=C sort -u "$f" >"$TMP/w.s"
      LC_ALL=C comm -13 "$TMP/h.s" "$TMP/w.s" | new_lines "$tool" >>"$TMP/viol"
    fi
  done
fi

# --- stacks: those with baseline files plus those detect.sh reports -----------------------------
STACKS=""
for f in "$BL"/*-*.txt; do
  [ -f "$f" ] || continue
  b="${f##*/}"; s="${b%%-*}"
  case " $STACKS " in *" $s "*) ;; *) STACKS="$STACKS $s" ;; esac
done
for f in "$BL"/*.baselined; do # zero-violation stacks recorded by baseline.sh
  [ -f "$f" ] || continue
  b="${f##*/}"; s="${b%.baselined}"
  case " $STACKS " in *" $s "*) ;; *) STACKS="$STACKS $s" ;; esac
done
det="$(bash "$SD_SCRIPTS/detect.sh" . 2>/dev/null | sed -n 's/.*"stacks":\[\([^]]*\)\].*/\1/p' | tr -d '" ' | tr ',' ' ')"
for s in $det; do
  [ -f "$SD_SCRIPTS/stacks/$s.sh" ] || continue
  case " $STACKS " in *" $s "*) ;; *) STACKS="$STACKS $s" ;; esac
done

: >"$TMP/lowered"
for s in $STACKS; do
  if [ ! -f "$SD_SCRIPTS/stacks/$s.sh" ]; then INFRA="$INFRA${INFRA:+; }$s: no adapter"; continue; fi
  (
    # reason: library path is resolved at run time
    # shellcheck disable=SC1090
    . "$SD_SCRIPTS/stacks/$s.sh" || exit 1
    declare -F "sd_${s}_fingerprints" >/dev/null || exit 1
    "sd_${s}_fingerprints"
  ) >"$TMP/fp" 2>/dev/null </dev/null
  if [ $? != 0 ]; then INFRA="$INFRA${INFRA:+; }$s: fingerprints failed"; continue; fi

  { awk -F'|' 'NF { print $1 }' "$TMP/fp"
    for f in "$BL/$s"-*.txt; do
      [ -f "$f" ] || continue
      b="${f##*/}"; b="${b%.txt}"; echo "${b#*-}"
    done; } | LC_ALL=C sort -u >"$TMP/tools"

  while IFS= read -r tool; do
    [ -n "$tool" ] || continue
    # current fingerprints of this tool, normalized the way baseline.sh writes them.
    awk -F'|' -v t="$tool" '$1 == t' "$TMP/fp" | awk '{ i = index($0, "|"); r = substr($0, i + 1); j = index(r, "|")
      rule = substr(r, 1, j - 1); r = substr(r, j + 1); k = index(r, "|")
      printf "%s:0 %s %s\n", substr(r, 1, k - 1), rule, substr(r, k + 1) }' |
      sd_fingerprint_normalize "$tool" >"$TMP/cur"
    bf="$BL/$s-$tool.txt"
    if [ -f "$bf" ]; then LC_ALL=C sort -u "$bf" >"$TMP/base"; else : >"$TMP/base"; fi
    LC_ALL=C comm -13 "$TMP/base" "$TMP/cur" | new_lines "$tool" >>"$TMP/viol"
    newn="$(wc -l <"$TMP/cur" | tr -d ' ')"
    old=""
    [ -f "$BL/counts.txt" ] && old="$(awk -v t="$tool" '$1 == t { print $2 }' "$BL/counts.txt")"
    [ -n "$old" ] || old="$(wc -l <"$TMP/base" | tr -d ' ')"
    if [ "$newn" -gt "$old" ]; then count_line "$tool" "$old" "$newn" >>"$TMP/viol"; fi
    # downward rewrite: keep only baseline lines still present; never add.
    if [ -f "$bf" ]; then
      LC_ALL=C comm -12 "$TMP/base" "$TMP/cur" >"$TMP/keep"
      kn="$(wc -l <"$TMP/keep" | tr -d ' ')"
      bn="$(wc -l <"$TMP/base" | tr -d ' ')"
      if [ "$kn" -lt "$bn" ]; then
        cp "$TMP/keep" "$bf"
        echo "$tool $kn" >>"$TMP/lowered"
      fi
    fi
  done <"$TMP/tools"
done

if [ -s "$TMP/lowered" ] && [ -f "$BL/counts.txt" ]; then
  awk 'NR == FNR { low[$1] = $2; next } { if ($1 in low) print $1, low[$1]; else print }' \
    "$TMP/lowered" "$BL/counts.txt" | LC_ALL=C sort -u >"$TMP/counts.new"
  cp "$TMP/counts.new" "$BL/counts.txt"
fi

if [ -s "$TMP/viol" ]; then
  LC_ALL=C sort -u "$TMP/viol"
  exit 2
fi
if [ -n "$INFRA" ]; then
  echo "software-design: skipped ratchet: $INFRA" >&2
  exit 1
fi
exit 0
