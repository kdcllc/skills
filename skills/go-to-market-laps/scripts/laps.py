#!/usr/bin/env python3
"""LAPS (Leads, Appointments, Presentations, Sales) targets and weekly scoreboard.

Two commands, standard library only:

  plan    Work backwards from a revenue goal to weekly LAPS targets.
          python3 laps.py plan --goal 5000 --price 750 --weeks 8 \
              --lead-to-appt 0.25 --appt-to-pres 0.7 --pres-to-sale 0.3 [--start 2027-01-04]

          --goal is new revenue wanted over the whole period (or use --sales N).
          Rates are your assumptions; the defaults are placeholders, not facts.

  report  Turn a log CSV into a weekly scoreboard with conversion rates.
          python3 laps.py report laps-log.csv [--targets L,A,P,S] [--price 750]

          The log needs a date column and any of: leads, appointments, presentations,
          sales, revenue (one row per day or per week; rows are summed by ISO week).
"""
import argparse
import csv
import math
import sys
from collections import defaultdict
from datetime import date, datetime, timedelta

STAGES = ["leads", "appointments", "presentations", "sales"]


def parse_date(s):
    s = s.strip()
    for fmt in ("%Y-%m-%d", "%m/%d/%Y", "%d/%m/%Y", "%Y/%m/%d"):
        try:
            return datetime.strptime(s, fmt).date()
        except ValueError:
            pass
    try:
        return datetime.fromisoformat(s).date()
    except ValueError:
        return None


def monday(d):
    return d - timedelta(days=d.weekday())


def table_row(cells):
    return "| " + " | ".join(cells) + " |"


def cmd_plan(a):
    if a.sales is None and (a.goal is None or a.price is None):
        sys.exit("plan: give --sales, or both --goal and --price")
    total_sales = a.sales if a.sales is not None else math.ceil(a.goal / a.price)
    per_week_sales = total_sales / a.weeks
    pres = per_week_sales / a.pres_to_sale
    appts = pres / a.appt_to_pres
    leads = appts / a.lead_to_appt
    wk = {k: math.ceil(v) for k, v in zip(STAGES, [leads, appts, pres, per_week_sales])}

    print("# LAPS targets\n")
    if a.goal is not None:
        print(f"Goal: ${a.goal:,.0f} over {a.weeks} weeks at ${a.price:,.0f} a sale = {total_sales} sales.\n")
    else:
        print(f"Goal: {total_sales} sales over {a.weeks} weeks.\n")
    print("Assumed conversion (replace with your own numbers after two weeks of tracking):\n")
    print(f"- lead → appointment: {a.lead_to_appt:.0%}")
    print(f"- appointment → presentation: {a.appt_to_pres:.0%}")
    print(f"- presentation → sale: {a.pres_to_sale:.0%}\n")
    print("| Per week | Leads | Appointments | Presentations | Sales |")
    print("|---|---|---|---|---|")
    targets = [wk[s] for s in STAGES]
    print(table_row(["Target"] + [str(n) for n in targets]))
    print(f"\nRounded up, so the weekly targets add up to at least the goal. Unrounded: "
          f"{leads:.1f} / {appts:.1f} / {pres:.1f} / {per_week_sales:.2f}.\n")
    if a.start:
        s = monday(date.fromisoformat(a.start))
        print("| Week of | Leads | Appointments | Presentations | Sales | Revenue |")
        print("|---|---|---|---|---|---|")
        for i in range(a.weeks):
            d = s + timedelta(weeks=i)
            # The trailing " |" is the empty Revenue column.
            print(table_row([f"{d:%a %b %-d, %Y}"] + [f"/{n}" for n in targets]) + " |")
    if wk["leads"] > 200:
        print("\n> That's a lot of leads a week. Check the price, the conversion assumptions or the time frame before committing.")


def cmd_report(a):
    with open(a.csv, newline="", encoding="utf-8-sig") as f:
        rows = list(csv.DictReader(f))
    if not rows:
        sys.exit("report: the log is empty")
    headers = {h.lower().strip(): h for h in rows[0].keys()}
    date_col = next((headers[h] for h in headers if h in ("date", "day", "week", "week of")), None)
    if not date_col:
        sys.exit(f"report: no date column found in {list(rows[0].keys())}")
    cols = {k: next((headers[h] for h in headers if h.startswith(k[:4])), None) for k in STAGES + ["revenue"]}
    weeks = defaultdict(lambda: defaultdict(float))
    bad = 0
    for r in rows:
        d = parse_date(r[date_col] or "")
        if not d:
            bad += 1
            continue
        w = monday(d)
        for k, c in cols.items():
            if c and (r.get(c) or "").strip():
                try:
                    weeks[w][k] += float(r[c].replace("$", "").replace(",", ""))
                except ValueError:
                    bad += 1
    targets = [float(x) for x in a.targets.split(",")] if a.targets else None

    def fmt(v):
        return f"{v:g}"

    print("# LAPS scoreboard\n")
    head = ["Week of"] + [k.capitalize() for k in STAGES] + ["Revenue", "L→A", "A→P", "P→S"]
    print("| " + " | ".join(head) + " |")
    print("|" + "---|" * len(head))
    tot = defaultdict(float)
    for w in sorted(weeks):
        v = weeks[w]
        for k in v:
            tot[k] += v[k]
        rev = v.get("revenue") or (v.get("sales", 0) * a.price if a.price else 0)
        cells = []
        for i, k in enumerate(STAGES):
            c = fmt(v.get(k, 0))
            if targets:
                c += f" / {fmt(targets[i])}" + (" ✓" if v.get(k, 0) >= targets[i] else "")
            cells.append(c)
        rate = lambda x, y: f"{v.get(y, 0) / v[x]:.0%}" if v.get(x) else "–"
        print(f"| {w:%b %-d, %Y} | " + " | ".join(cells) + f" | {'$' + format(rev, ',.0f') if rev else ''} | "
              f"{rate('leads', 'appointments')} | {rate('appointments', 'presentations')} | {rate('presentations', 'sales')} |")
    r = lambda x, y: f"{tot[y] / tot[x]:.0%}" if tot.get(x) else "–"
    print(f"\n**Overall conversion:** lead→appointment {r('leads', 'appointments')}, appointment→presentation "
          f"{r('appointments', 'presentations')}, presentation→sale {r('presentations', 'sales')}.")
    # Point at the weakest step, judged against the rates the targets imply (raw rates aren't comparable:
    # lead→appointment is always the lowest).
    if targets and all(targets):
        pairs = [(0, "leads", "appointments"), (1, "appointments", "presentations"), (2, "presentations", "sales")]
        score = {}
        for i, x, y in pairs:
            if tot.get(x):
                score[f"{x}→{y}"] = (tot[y] / tot[x]) / (targets[i + 1] / targets[i])
        if score:
            weakest = min(score, key=score.get)
            print(f"**Weakest step against plan:** {weakest} at {score[weakest]:.0%} of the planned rate. "
                  "That's where the next change should go." if score[weakest] < 1 else
                  "**Every step is at or above the planned rate.** Raise lead volume.")
    n_weeks = len(weeks)
    if n_weeks < 2:
        print("\n_Less than two weeks of data: treat the rates as rough._")
    if bad:
        print(f"\n_{bad} cells or rows couldn't be read and were skipped._")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("plan")
    p.add_argument("--goal", type=float)
    p.add_argument("--price", type=float)
    p.add_argument("--sales", type=int)
    p.add_argument("--weeks", type=int, default=8)
    p.add_argument("--lead-to-appt", type=float, default=0.25)
    p.add_argument("--appt-to-pres", type=float, default=0.7)
    p.add_argument("--pres-to-sale", type=float, default=0.3)
    p.add_argument("--start")
    r = sub.add_parser("report")
    r.add_argument("csv")
    r.add_argument("--targets", help="weekly targets as L,A,P,S")
    r.add_argument("--price", type=float)
    a = ap.parse_args()
    cmd_plan(a) if a.cmd == "plan" else cmd_report(a)


if __name__ == "__main__":
    main()
