#!/usr/bin/env python3
"""Analyze waiting-list sign-ups collected with the five questions.

Usage:
  python3 analyze_waitlist.py responses.csv [--visits N] [--start YYYY-MM-DD]
         [--deadline YYYY-MM-DD] [--target 150] [--map key="Header text"] [--out report.md]

Columns are matched by name, so exports from the bundled waitlist page, Google Forms,
Tally or Typeform usually work as they are. Only Python 3's standard library is used.

The thresholds in the decision section are rules of thumb added by this skill, not
figures from the source video; the report says so.
"""
import argparse
import csv
import re
import sys
from collections import Counter
from datetime import date, datetime

KEYS = {
    "email": ["email", "e-mail"],
    "situation": ["situation", "describes you", "current"],
    "outcome": ["outcome", "want most", "result"],
    "obstacle": ["obstacle", "held you back", "held back", "not worked", "didn't work", "tried"],
    "budget": ["budget", "spend"],
    "anything_else": ["anything_else", "anything else", "want us to know", "comments"],
    "investor": ["investor", "angel"],
    "submitted_at": ["submitted_at", "timestamp", "submitted", "date", "created"],
    "variant": ["variant", "price"],
    "stage": ["stage"],
    "list_id": ["list_id", "list"],
}
CHOICE_KEYS = ["situation", "outcome", "obstacle", "budget"]


def norm(s):
    return re.sub(r"\s+", " ", (s or "").strip().lower())


def match_columns(headers, overrides):
    found, used = {}, set()
    for key, header in overrides.items():
        if header not in headers:
            sys.exit(f"--map {key}: no column named {header!r}. Columns are: {headers}")
        found[key] = header
        used.add(header)
    # exact matches first, then substring matches, so 'budget' doesn't steal 'variant' etc.
    for exact in (True, False):
        for key, aliases in KEYS.items():
            if key in found:
                continue
            for h in headers:
                if h in used:
                    continue
                n = norm(h)
                if any((n == a) if exact else (a in n) for a in aliases):
                    found[key] = h
                    used.add(h)
                    break
    return found


def parse_dt(s):
    s = (s or "").strip()
    if not s:
        return None
    for fmt in (None, "%m/%d/%Y %H:%M:%S", "%m/%d/%Y", "%d/%m/%Y %H:%M:%S", "%Y-%m-%d %H:%M:%S", "%Y-%m-%d"):
        try:
            if fmt is None:
                return datetime.fromisoformat(s.replace("Z", "+00:00")).replace(tzinfo=None)
            return datetime.strptime(s, fmt)
        except ValueError:
            continue
    return None


def budget_order(label):
    """Sort budget bands by the first number in them; 'under' bands go first."""
    n = norm(label)
    m = re.search(r"\d[\d,]*", n)
    val = float(m.group().replace(",", "")) if m else float("inf")
    if "under" in n or "less" in n:
        val -= 0.5
    return val


def pct(a, b):
    return f"{(100 * a / b):.0f}%" if b else "n/a"


def table(rows, headers):
    out = ["| " + " | ".join(headers) + " |", "|" + "---|" * len(headers)]
    out += ["| " + " | ".join(str(c) for c in r) + " |" for r in rows]
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv")
    ap.add_argument("--visits", type=int, help="page visits in the same period")
    ap.add_argument("--start", help="date the list went live, YYYY-MM-DD")
    ap.add_argument("--deadline", help="date you set for reaching the target, YYYY-MM-DD")
    ap.add_argument("--target", type=int, default=150)
    ap.add_argument("--map", action="append", default=[], metavar='KEY="Header"',
                    help=f"name a column yourself; keys: {', '.join(KEYS)}")
    ap.add_argument("--out", help="write the markdown report here as well as printing it")
    a = ap.parse_args()

    overrides = {}
    for m in a.map:
        k, _, v = m.partition("=")
        if k not in KEYS:
            sys.exit(f"--map: unknown key {k!r}; use one of {', '.join(KEYS)}")
        overrides[k] = v.strip().strip('"')

    with open(a.csv, newline="", encoding="utf-8-sig") as f:
        reader = csv.DictReader(f)
        headers = reader.fieldnames or []
        raw = list(reader)
    cols = match_columns(headers, overrides)
    get = lambda r, k: (r.get(cols[k]) or "").strip() if k in cols else ""

    notes = []
    missing = [k for k in ["email"] + CHOICE_KEYS if k not in cols]
    if missing:
        notes.append(f"Couldn't find columns for: {', '.join(missing)}. Columns seen: {headers}. "
                     f"Use --map, e.g. --map {missing[0]}=\"Your header\".")

    price_clicks = Counter()
    people = {}  # email (or row number) -> best row
    for i, r in enumerate(raw):
        stage = norm(get(r, "stage"))
        if stage == "price_click":
            price_clicks[get(r, "variant") or "(none)"] += 1
            continue
        key = norm(get(r, "email")) or f"row-{i}"
        answered = sum(bool(get(r, k)) for k in CHOICE_KEYS + ["anything_else"])
        prev = people.get(key)
        if prev is None or answered >= prev[0]:
            people[key] = (answered, r)
    rows = [r for _, r in people.values()]
    dupes = len(raw) - sum(price_clicks.values()) - len(rows)

    total = len(rows)
    completed = [r for r in rows if all(get(r, k) for k in CHOICE_KEYS if k in cols)]
    L = []
    L.append("# Waiting list results\n")
    L.append(f"Source: `{a.csv}`. Generated {date.today().isoformat()} by analyze_waitlist.py.\n")

    # ---- headline numbers
    L.append("## Headline numbers\n")
    hn = [["Unique sign-ups (by email)", total],
          ["Answered all four multiple-choice questions", f"{len(completed)} ({pct(len(completed), total)})"],
          ["Target", a.target],
          ["Progress to target", pct(total, a.target)]]
    if dupes > 0:
        hn.append(["Extra rows merged (same email, e.g. email-then-answers)", dupes])
    if a.visits:
        hn.append(["Visits", a.visits])
        hn.append(["Visit → sign-up conversion", pct(total, a.visits)])
    days = None
    dts = [d for d in (parse_dt(get(r, "submitted_at")) for r in rows) if d]
    start = date.fromisoformat(a.start) if a.start else (min(dts).date() if dts else None)
    if start:
        end = max(dts).date() if dts else date.today()
        days = max((end - start).days + 1, 1)
        rate = total / days
        hn.append(["Days live (first to latest sign-up)" if not a.start else "Days live", days])
        hn.append(["Sign-ups per day", f"{rate:.1f}"])
        if total < a.target and rate > 0:
            hn.append([f"Days still needed at this pace for {a.target}", f"{(a.target - total) / rate:.0f}"])
    if a.deadline:
        dl = date.fromisoformat(a.deadline)
        hn.append(["Deadline", f"{dl.isoformat()} ({'passed' if date.today() > dl else f'{(dl - date.today()).days} days left'})"])
    L.append(table(hn, ["Measure", "Value"]) + "\n")

    # ---- per question
    L.append("## Answers by question\n")
    counters = {}
    for k in CHOICE_KEYS + (["investor"] if "investor" in cols else []):
        if k not in cols:
            continue
        c = Counter(get(r, k) or "(no answer)" for r in rows)
        counters[k] = c
        items = sorted(c.items(), key=lambda kv: budget_order(kv[0])) if k == "budget" else c.most_common()
        L.append(f"### {k.replace('_', ' ').capitalize()}  \n*Column: {cols[k]}*\n")
        L.append(table([[v, n, pct(n, total)] for v, n in items], ["Answer", "Count", "Share"]) + "\n")

    # ---- budget strength
    top_budget_share = None
    if "budget" in counters:
        bands = sorted([b for b in counters["budget"] if b != "(no answer)"], key=budget_order)
        if len(bands) >= 2:
            upper = bands[len(bands) // 2:]
            n_upper = sum(counters["budget"][b] for b in upper)
            answered = sum(counters["budget"][b] for b in bands)
            top_budget_share = n_upper / answered if answered else 0
            L.append(f"**Budget strength:** {n_upper} of {answered} ({pct(n_upper, answered)}) chose the upper half of the bands ({', '.join(upper)}).\n")

    # ---- segments
    seg_keys = [k for k in ("situation", "obstacle", "budget") if k in cols]
    if len(seg_keys) >= 2 and completed:
        L.append("## Largest segments\n")
        L.append("Obstacle and budget together matter most: you want a group that shares a problem *and* has money to solve it.\n")
        seg = Counter(tuple(get(r, k) for k in seg_keys) for r in completed)
        L.append(table([[*s, n, pct(n, len(completed))] for s, n in seg.most_common(8)],
                       [k.capitalize() for k in seg_keys] + ["People", "Share of completed"]) + "\n")
        if "obstacle" in cols and "budget" in cols:
            ob = sorted({get(r, "obstacle") for r in completed})
            bu = sorted({get(r, "budget") for r in completed}, key=budget_order)
            cross = Counter((get(r, "obstacle"), get(r, "budget")) for r in completed)
            L.append("### Obstacle × budget\n")
            L.append(table([[o] + [cross[(o, b)] or "" for b in bu] for o in ob], ["Obstacle \\ Budget"] + bu) + "\n")

    # ---- other / open text
    others = [(k, get(r, k)) for r in rows for k in CHOICE_KEYS if get(r, k).lower().startswith("other")]
    if others:
        L.append("## \"Other\" answers\n")
        L.append("Read these for surprises: a problem many people name that you didn't list may be the better idea.\n")
        L += [f"- **{k}:** {v}" for k, v in others]
        L.append("")
    if "anything_else" in cols:
        texts = [get(r, "anything_else") for r in rows if get(r, "anything_else")]
        L.append(f"## Open answers ({len(texts)})\n")
        L += [f"- {t}" for t in texts] or ["- (none)"]
        L.append("")

    # ---- price test
    if "variant" in cols or price_clicks:
        signups_by_v = Counter(get(r, "variant") or "(none)" for r in rows)
        vs = sorted(set(signups_by_v) | set(price_clicks))
        if vs != ["(none)"]:
            L.append("## Price test\n")
            L.append("Compare like with like: a variant's clicks only mean something next to how many people saw it.\n")
            L.append(table([[v, price_clicks[v], signups_by_v[v]] for v in vs], ["Variant", "Button clicks", "Sign-ups"]) + "\n")

    # ---- decision
    L.append("## What the numbers point to\n")
    L.append("*Thresholds below are this skill's rules of thumb (added), not from the video. Use judgement.*\n")
    obstacle_other = 0
    if "obstacle" in counters:
        obstacle_other = sum(n for v, n in counters["obstacle"].items() if v.lower().startswith("other")) / max(total, 1)
    top_ob_share = 0
    if "obstacle" in counters:
        real = [(v, n) for v, n in counters["obstacle"].most_common() if v != "(no answer)"]
        top_ob_share = real[0][1] / max(total, 1) if real else 0
    fast = days is None or days <= 30
    if a.deadline and total >= a.target:
        fast = max(dts).date() <= date.fromisoformat(a.deadline) if dts else fast

    if total < 30:
        L.append(f"- Only {total} sign-ups so far. Treat every pattern above as a hint, not a finding.")
    if a.visits is None:
        L.append("- No visit count given, so \"nobody wants it\" can't be told apart from \"nobody saw it\". Rerun with --visits.")
    if a.visits is not None and a.visits < 300 and total < a.target:
        verdict = "**Little traffic: not tested yet.** Get more people to the page before judging the idea."
    elif total < 30 and not (a.visits and a.visits >= 300):
        verdict = "**Too early to call.** Keep sending people to the page; rerun once you have at least 30 sign-ups."
    elif total >= a.target and fast and top_ob_share >= 0.35 and (top_budget_share or 0) >= 0.4:
        verdict = "**Fast sign-ups, consistent answers and a workable budget: move on to sales conversations.**"
    elif obstacle_other >= 0.25:
        verdict = (f"**Many people describe a different problem** ({obstacle_other:.0%} chose 'Other' for the obstacle). "
                   "Launch a second waiting list for that problem and compare conversion.")
    elif top_budget_share is not None and top_budget_share < 0.25 and total >= 30:
        verdict = "**Interest is there but budgets are low: change the audience or the offer.**"
    elif a.visits and total / a.visits < 0.05 and a.visits >= 300:
        verdict = "**Real traffic but few sign-ups: rewrite the promise once, then try the next idea.**"
    elif total >= a.target:
        verdict = ("**Target reached, but answers are spread out or the pace was slow.** Look for the strongest segment above "
                   "and consider a narrower page just for it.")
    else:
        # Under target with real traffic and a decent conversion: say whether the pace will get there in time.
        verdict = ("**Under target, but the page converts.** Interest looks real; the gap is traffic." if a.visits
                   else "**Under target.** Add the visit count to tell weak interest from too little traffic.")
        if days and total:
            rate = total / days
            eta_days = (a.target - total) / rate
            last = max(dts).date() if dts else date.today()
            eta = last.toordinal() + round(eta_days)
            eta_date = date.fromordinal(eta)
            if a.deadline:
                dl = date.fromisoformat(a.deadline)
                verdict += (f" At {rate:.1f} a day you'd reach {a.target} around {eta_date:%A, %B %-d, %Y}, "
                            + ("before" if eta_date <= dl else "after") + f" your deadline of {dl:%B %-d}.")
            else:
                verdict += f" At {rate:.1f} a day you'd reach {a.target} around {eta_date:%A, %B %-d, %Y}."
        verdict += (" Meanwhile, start conversations with the people already on the list, highest budgets first, "
                    "and look at the strongest segment above.")
    L.append(f"- {verdict}")
    L.append("- Before moving on, check CAOS: can you state the **Concept, Audience, Offer and Sales** plan?")
    L.append("- A waiting list shows interest, not proof. The stronger evidence is people paying, keeping it and buying again.\n")

    # ---- data quality: catch test data, bots and copy-paste before anyone acts on the numbers
    dq = []
    emails = [norm(get(r, "email")) for r in rows if get(r, "email")]
    fake = [e for e in emails if re.search(r"@(example\.(com|org|net)|test\.|mailinator\.)|^(test|asdf|aaa)", e)]
    if fake:
        dq.append(f"{len(fake)} of {len(emails)} emails look like placeholders or test addresses (e.g. {fake[0]}).")
    if "anything_else" in cols:
        texts = [norm(get(r, "anything_else")) for r in rows if get(r, "anything_else")]
        if len(texts) >= 5:
            top_text, top_n = Counter(texts).most_common(1)[0]
            distinct = len(set(texts))
            if top_n >= 3 or distinct <= len(texts) / 3:
                dq.append(f"Open answers repeat word for word: {len(texts)} answers but only {distinct} different ones "
                          f"(most common, {top_n} times: \"{top_text[:60]}\"). Real people rarely do this; check for test data or a bot.")
    if len(dts) >= 10:
        times = Counter(d.strftime("%H") for d in dts)
        hour, n = times.most_common(1)[0]
        gaps = sorted({(b - a_).total_seconds() for a_, b in zip(sorted(dts), sorted(dts)[1:])})
        if n / len(dts) >= 0.8:
            dq.append(f"{n} of {len(dts)} sign-ups arrived in the same hour of the day ({hour}:00). That's unusual for real traffic.")
        elif len(gaps) <= 3:
            dq.append("Sign-ups arrive at perfectly regular intervals, which suggests generated or imported data.")
    if dq:
        L.insert(2, "> **Check the data first.** " + " ".join(dq) + " If this is real, ignore this note.\n")
        notes += dq

    if notes:
        L.append("## Notes\n")
        L += [f"- {n}" for n in notes]
        L.append("")

    report = "\n".join(L)
    if a.out:
        # With --out, write the file and print only a short summary, so the report isn't duplicated in the chat.
        with open(a.out, "w", encoding="utf-8") as f:
            f.write(report)
        print(f"Report written to {a.out}")
        print(f"Sign-ups: {total}; completed questions: {len(completed)}; target: {a.target}")
        print("Verdict: " + re.sub(r"\*\*", "", verdict))
        for n in dq:
            print("Data check: " + n)
    else:
        print(report)


if __name__ == "__main__":
    main()
