#!/usr/bin/env bash
# Fixture suite for skills/go-to-market-laps (laps.py). Python 3 stdlib only; no network; writes only to a temp dir.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="${SCRIPTS_DIR:-$ROOT/skills/go-to-market-laps/scripts}"   # SCRIPTS_DIR: run the suite against another copy (regression proofs)
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export PYTHONDONTWRITEBYTECODE=1 PYTHONIOENCODING=utf-8
PASS=0; FAIL=0; RC=0; OUT="$WORK/out"
t() { if eval "$2"; then PASS=$((PASS+1)); echo "ok   $1"; else FAIL=$((FAIL+1)); echo "FAIL $1"; fi; }
run() { python3 -B "$S/laps.py" "$@" > "$OUT" 2>&1; RC=$?; }
has() { grep -qF -- "$1" "$OUT"; }

# sales = ceil(5000/750)=7; per week 7/8=.875; pres .875/.3=2.92; appts 2.92/.7=4.17; leads 4.17/.25=16.67
run plan --goal 5000 --price 750 --weeks 8
t "plan default rates: targets 17/5/3/1" \
  '[ $RC -eq 0 ] && has "over 8 weeks at \$750 a sale = 7 sales." && has "| Target | 17 | 5 | 3 | 1 |" && has "16.7 / 4.2 / 2.9 / 0.88"'

# sales 12000/500=24; per week 6; pres 6/.25=24; appts 24/.5=48; leads 48/.2=240
run plan --goal 12000 --price 500 --weeks 4 --lead-to-appt 0.2 --appt-to-pres 0.5 --pres-to-sale 0.25
t "plan custom rates: targets 240/48/24/6 and high-lead warning" \
  '[ $RC -eq 0 ] && has "| Target | 240 | 48 | 24 | 6 |" && has "a lot of leads a week"'

# per week 10/5=2; pres 6.67->7; appts 9.52->10; leads 38.1->39
run plan --sales 10 --weeks 5 --start 2027-01-06
t "plan --sales: targets 39/10/7/2, no dollar goal" \
  '[ $RC -eq 0 ] && has "Goal: 10 sales over 5 weeks." && has "| Target | 39 | 10 | 7 | 2 |" && ! has "a lot of leads"'
t "plan --start: 5 weekly rows from that week'\''s Monday" \
  'has "| Mon Jan 4, 2027 | /39 | /10 | /7 | /2 | |" && has "| Mon Feb 1, 2027 |" && [ "$(grep -c "^| Mon " "$OUT")" -eq 5 ]'

run plan --goal 5000
t "plan without price or sales: exit 1 with message" '[ $RC -eq 1 ] && has "plan: give --sales, or both --goal and --price"'

# 2027-01-10 is the Sunday of the Jan 4 week
cat > "$WORK/log.csv" <<'CSV'
date,leads,appointments,presentations,sales,revenue
2027-01-04,10,3,2,1,$750
2027-01-06,10,2,1,0,
2027-01-10,5,1,1,0,
2027-01-11,20,4,2,1,"$1,500"
CSV
run report "$WORK/log.csv"
t "report: rows summed by ISO week with conversion rates" \
  '[ $RC -eq 0 ] && has "| Jan 4, 2027 | 25 | 6 | 4 | 1 | \$750 | 24% | 67% | 25% |" && has "| Jan 11, 2027 | 20 | 4 | 2 | 1 | \$1,500 | 20% | 50% | 50% |"'
t "report: overall conversion" \
  'has "lead→appointment 22%, appointment→presentation 60%, presentation→sale 33%." && ! has "Less than two weeks"'

# planned rates .25/.8/.25 vs actual .22/.60/.33 -> weakest is A->P at 75%
run report "$WORK/log.csv" --targets 20,5,4,1
t "report --targets: marks met targets and names weakest step" \
  '[ $RC -eq 0 ] && has "| 25 / 20 ✓ | 6 / 5 ✓ | 4 / 4 ✓ | 1 / 1 ✓ |" && has "| 20 / 20 ✓ | 4 / 5 | 2 / 4 | 1 / 1 ✓ |" && has "appointments→presentations at 75% of the planned rate"'

printf 'date,leads,sales\nnot-a-date,9,9\n2027-01-04,4,2\n' > "$WORK/bad.csv"
run report "$WORK/bad.csv" --price 100
t "report: unreadable date is skipped and counted" \
  '[ $RC -eq 0 ] && has "| Jan 4, 2027 | 4 | 0 | 0 | 2 | \$200 |" && has "_1 cells or rows couldn'\''t be read and were skipped._" && has "Less than two weeks of data"'

printf 'when,leads\n2027-01-04,4\n' > "$WORK/nodate.csv"
run report "$WORK/nodate.csv"
t "report: missing date column exits 1 with message" '[ $RC -eq 1 ] && has "report: no date column found"'
echo 'date,leads' > "$WORK/empty.csv"
run report "$WORK/empty.csv"
t "report: empty log exits 1" '[ $RC -eq 1 ] && has "report: the log is empty"'

echo "passed=$PASS failed=$FAIL"
[ "$FAIL" -eq 0 ]
