#!/usr/bin/env bash
# Fixture suite for skills/business-idea-waitlist (analyze_waitlist.py). Python 3 stdlib only; no network; writes only to a temp dir.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="${SCRIPTS_DIR:-$ROOT/skills/business-idea-waitlist/scripts}"   # SCRIPTS_DIR: run the suite against another copy (regression proofs)
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export PYTHONDONTWRITEBYTECODE=1 PYTHONIOENCODING=utf-8
PASS=0; FAIL=0; RC=0; OUT="$WORK/out"
t() { if eval "$2"; then PASS=$((PASS+1)); echo "ok   $1"; else FAIL=$((FAIL+1)); echo "FAIL $1"; fi; }
run() { python3 -B "$S/analyze_waitlist.py" "$@" > "$OUT" 2>&1; RC=$?; }
has() { grep -qF -- "$1" "$OUT"; }
GF="$ROOT/skills/business-idea-waitlist/evals/analyze-signups-csv/files/gforms.csv"
H='Email,Situation,Outcome,Obstacle,Budget,Anything else'

# eval fixture: 87 rows, 87 unique emails; 87/150 = 58%
run "$GF"
t "gforms: exit 0, 87 unique sign-ups, 58% of target" \
  '[ $RC -eq 0 ] && has "| Unique sign-ups (by email) | 87 |" && has "| Progress to target | 58% |"'
t "gforms: all 87 completed; top obstacle 35 of 87" \
  'has "| Answered all four multiple-choice questions | 87 (100%) |" && has "| Too complicated | 35 | 40% |"'
t "gforms: without --visits no conversion row, and the report says so" \
  '! has "conversion |" && has "No visit count given"'

# 87/500 = 17.4% -> 17%
run "$GF" --visits 500
t "--visits 500: conversion 17%" '[ $RC -eq 0 ] && has "| Visits | 500 |" && has "| Visit → sign-up conversion | 17% |"'

run "$GF" --visits 500 --out "$WORK/report.md"
t "--out: writes the full report file" \
  '[ $RC -eq 0 ] && grep -qF "| Unique sign-ups (by email) | 87 |" "$WORK/report.md" && grep -qF "## What the numbers point to" "$WORK/report.md"'
t "--out: prints a short summary, not the report" \
  'has "Report written to $WORK/report.md" && has "Sign-ups: 87; completed questions: 87; target: 150" && has "Verdict: " && has "Data check: 87 of 87 emails" && ! has "## Headline numbers"'

# placeholder emails + one open answer repeated by all 6
{ echo "$H"; for i in 1 2 3 4 5 6; do echo "test$i@example.com,Solo,Earn more,No time,Under \$25,same words"; done; } > "$WORK/fake.csv"
run "$WORK/fake.csv"
t "fake data: warning names placeholder emails and repeated answers" \
  'has "> **Check the data first.** 6 of 6 emails look like placeholders" && has "6 answers but only 1 different ones"'
t "fake data: warning sits above the headline numbers" \
  '[ "$(grep -n "Check the data first" "$OUT" | cut -d: -f1)" -lt "$(grep -n "## Headline numbers" "$OUT" | cut -d: -f1)" ]'

{ echo "$H"; echo 'ana@acme.io,Solo,Earn more,No time,$100,hello'; echo 'ben@corp.dev,Team,Save time,Too costly,$500,'; } > "$WORK/real.csv"
run "$WORK/real.csv"
t "real-looking data: no warning" '[ $RC -eq 0 ] && has "| Unique sign-ups (by email) | 2 |" && ! has "Check the data first"'

# same email twice (email only, then answers) merges to one; price_click rows are not sign-ups
{ echo 'Email,Situation,Outcome,Obstacle,Budget,stage,variant'
  echo 'ana@acme.io,,,,,,A'; echo 'ANA@acme.io,Solo,Earn more,No time,$100,,A'; echo ',,,,,price_click,A'; } > "$WORK/dup.csv"
run "$WORK/dup.csv"
t "duplicates merged, keeping the answered row; price click counted apart" \
  'has "| Unique sign-ups (by email) | 1 |" && has "email-then-answers) | 1 |" && has "| A | 1 | 1 |" && has "| Solo | 1 | 100% |"'

printf 'Email,Situation,Outcome,Obstacle,Money\nana@acme.io,Solo,Earn more,No time,$100\n' > "$WORK/nobudget.csv"
run "$WORK/nobudget.csv"
t "unrecognised column: reported missing with a --map hint" \
  '[ $RC -eq 0 ] && has "Couldn'\''t find columns for: budget." && has "--map budget=" && ! has "### Budget"'
run "$WORK/nobudget.csv" --map 'budget="Money"'
t "--map resolves the missing column" \
  '[ $RC -eq 0 ] && ! has "Couldn'\''t find columns" && has "### Budget" && has "*Column: Money*" && has "| \$100 | 1 | 100% |"'

run "$WORK/nobudget.csv" --map budget=Nope
t "--map to an absent header: exit 1" '[ $RC -eq 1 ] && has "no column named '\''Nope'\''"'
run "$WORK/nobudget.csv" --map colour=Money
t "--map unknown key: exit 1" '[ $RC -eq 1 ] && has "unknown key '\''colour'\''"'

echo "$H" > "$WORK/empty.csv"
run "$WORK/empty.csv"
t "header-only CSV: zero sign-ups, no crash" \
  '[ $RC -eq 0 ] && has "| Unique sign-ups (by email) | 0 |" && has "Only 0 sign-ups so far"'

echo "passed=$PASS failed=$FAIL"
[ "$FAIL" -eq 0 ]
