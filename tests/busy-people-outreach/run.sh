#!/usr/bin/env bash
# Fixture suite for skills/busy-people-outreach (check_ask.py). Python 3 stdlib only; no network; writes only to a temp dir.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="${SCRIPTS_DIR:-$ROOT/skills/busy-people-outreach/scripts}"   # SCRIPTS_DIR: run the suite against another copy (regression proofs)
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export PYTHONDONTWRITEBYTECODE=1 PYTHONIOENCODING=utf-8
PASS=0; FAIL=0; RC=0; OUT="$WORK/out"
t() { if eval "$2"; then PASS=$((PASS+1)); echo "ok   $1"; else FAIL=$((FAIL+1)); echo "FAIL $1"; fi; }
run() { python3 -B "$S/check_ask.py" "$@" > "$OUT" 2>&1; RC=$?; }
has() { grep -qF -- "$1" "$OUT"; }
CLEAN='Hi Sam, I read your post on pricing pilots. Would you charge the first customer, or wait?'
msg() { printf '%s\n' "$1" > "$WORK/m.txt"; shift; run "$WORK/m.txt" "$@"; }
words() { local i s=""; for ((i=0;i<$1;i++)); do s+="read "; done; printf '%s?' "${s% }"; }

msg "$CLEAN" --kind cold
t "clean cold message: exit 0, 17 words, nothing to fix" \
  '[ $RC -eq 0 ] && has "Message: 17 words, OK" && ! has "FIX" && ! has "NOTE"'

msg "I hope this email finds you well. I read your post. Would you charge for pilots?"
t "stock phrase: exit 1 and names it" \
  '[ $RC -eq 1 ] && has "1 to fix" && has "Stock phrases that read as templated or AI-written: \"i hope this email finds you well\""'

msg "I read your post. Do you charge for pilots? Or wait?"
t "two questions: exit 1" '[ $RC -eq 1 ] && has "FIX  2 questions: keep one ask"'
msg "I read your post. Do you charge for pilots? Or wait?" --kind letter
t "letter kind allows two questions" '[ $RC -eq 0 ] && has "OK"'

msg "I read your post on pricing."
t "no question: exit 1" '[ $RC -eq 1 ] && has "FIX  No question mark"'

msg "Hi [Name], I read your post. Would you charge for pilots?"
t "leftover placeholder: exit 1 and names it" '[ $RC -eq 1 ] && has "FIX  Placeholders left in: [Name]"'

msg "$(words 90)"
t "cold limit: 90 words passes" '[ $RC -eq 0 ] && has "Message: 90 words, OK"'
msg "$(words 91)"
t "cold limit: 91 words fails" '[ $RC -eq 1 ] && has "FIX  91 words; aim for 90 or fewer for a cold message"'
msg "$(words 91)" --kind warm
t "warm limit is higher: 91 words passes" '[ $RC -eq 0 ]'
msg "$CLEAN" --max-words 10
t "--max-words overrides the limit" '[ $RC -eq 1 ] && has "FIX  17 words; aim for 10 or fewer"'

msg "$CLEAN
---
I read your post on pricing."
t "multi-message: each reported, one failure gives exit 1" \
  '[ $RC -eq 1 ] && has "Message 1: 17 words, OK" && has "Message 2: 6 words, 1 to fix"'

printf '%s\n' "$CLEAN" | python3 -B "$S/check_ask.py" - --kind cold > "$OUT" 2>&1; RC=$?
t "stdin '-': clean message exit 0" '[ $RC -eq 0 ] && has "Message: 17 words, OK"'
echo "Want to hop on a call?" | python3 -B "$S/check_ask.py" - > "$OUT" 2>&1; RC=$?
t "stdin '-': failing message exit 1" '[ $RC -eq 1 ] && has "\"hop on a call\""'

msg "I am a huge fan. I read your post. Would you charge for pilots?"
t "flattery is a note, not a failure" '[ $RC -eq 0 ] && has "NOTE Flattery instead of relevance: \"huge fan\""'

echo "passed=$PASS failed=$FAIL"
[ "$FAIL" -eq 0 ]
