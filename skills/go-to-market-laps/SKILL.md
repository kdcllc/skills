---
name: go-to-market-laps
description: "Turn a business that has early proof (first paying customers, a waitlist that passed, people keeping the product) into a repeatable weekly sales and content rhythm: LAPS targets (Leads, Appointments, Presentations, Sales) worked back from a revenue goal, a daily short-form / long-form / lead-form content calendar, a four-base sales script, warm-lead lists, and a weekly scoreboard that shows which step is leaking. Use this whenever the user asks how to get customers, make more sales, build a sales process or script, plan social posts or content for a business, set weekly sales targets, track their pipeline, or 'crank the handle' after validating an idea, even if they never say 'go-to-market' or 'LAPS'."
license: MIT
metadata:
  version: "0.1.1"
  source: "The Diary Of A CEO with Daniel Priestley and Chris Koerner (https://www.youtube.com/watch?v=xxu6uc6Xxdc)"
---

# Go-to-Market with LAPS (`go-to-market-laps`)

Help someone with an offer that already sells a little turn it into a weekly routine they repeat until it works at scale. The source idea, from Daniel Priestley: once you know people want it and keep it, the job is to "crank that handle". Every week, do **LAPS** (Leads, Appointments, Presentations, Sales), and every day, post **short form, long form, lead form**. Success comes from repetition, like a band on tour playing the same 20 songs.

Read `references/source-notes.md` before writing anything. It has the speakers' exact points with timestamps, so you can cite them and keep their claims separate from your own suggestions.

## First, check they're ready

Go-to-market assumes product-market fit, at least Daniel's modest version: people pay, they're happy with the price, and they don't ask for refunds. Ask what evidence they have. If nobody has paid yet, say so kindly and point them back to testing. The `business-idea-waitlist` skill covers that, if installed. A sales routine for something nobody wants just produces rejection faster. If they have some sales but aren't sure, go ahead, and make the first two weeks double as a test.

## What to gather

Ask in one short batch and fill gaps with stated assumptions:

- the offer, price or packages, and who buys it (one audience)
- the revenue goal and time frame, and hours per week available
- current numbers, if any: leads, calls, sales over the last few weeks
- where their buyers spend time online and offline, and the words buyers use for the problem
- their warm network: past customers, colleagues, friends who know buyers
- how they like to sell. Chris is an introvert and sells without phone calls or meetings. "There's a dozen ways to skin the cat." Build the plan around what they'll actually do.

## What to produce

One file, `<Business> - Go-To-Market Plan.md`, in the working folder, with real dates (run `date`). Sections:

### 1. LAPS targets

Work backwards from the goal with the calculator:

```bash
python3 <skill-dir>/scripts/laps.py plan --goal 6000 --price 750 --weeks 8 --start 2027-01-04 \
    --lead-to-appt 0.25 --appt-to-pres 0.7 --pres-to-sale 0.3
```

Use the user's own conversion rates if they have them. Otherwise keep the defaults and label them as **assumptions to replace after two weeks**. If the targets come out unrealistic for their hours (the script warns above 200 leads a week), say so, and suggest a higher price, a longer time frame or a warmer lead source rather than quietly accepting them.

### 2. Where the leads come from

Start with **warm leads**. Daniel: "Cold leads, sales people leave." Chris: you're "doing them a disservice not selling to them." List the warm sources with a rough count each: past customers, contacts in the buyer's world, referral partners, communities. Then add one content channel and, if it fits, one outreach channel. Fewer channels done daily beat many done sometimes.

### 3. Daily content: short form, long form, lead form

Write a two-week calendar table with real dates:

| Date | Short form (attention) | Long form (trust) | Lead form (signal) |
|---|---|---|---|

- **Short form:** one hook a day, written for this audience's problem. Use their words plainly, because topic-matching algorithms now show a new account to the right people when the niche is named (Daniel's dentist example).
- **Long form:** one or two a week: a story, a worked example, a before/after or a how-to.
- **Lead form:** every post ends with one simple next step: a form, a reply keyword, a booking link. Attention only counts once it turns into a contact you own.
- The founder's real face and voice. Draft the first week's short posts in full so they can start tomorrow, in a plain, specific voice, with no hype and no invented results or testimonials.

### 4. Sales script: four bases

Write the script for their offer, following Daniel's four bases:

1. **Opening:** rapport, then framing ("I'll ask a few questions, and if it looks like a fit I'll show you the options; if not, I'll say so").
2. **Discovery:** where they are now, what they want, what has held them back, what it's costing them.
3. **Presentation:** your insight about their situation, then your method, then the packages and prices.
4. **Completion:** the three or four objections most likely for this offer, a plain answer to each, and a clear next step with a date.

Include a version for their preferred channel (call, in person, or written for chat and email). Keep it short enough to learn.

### 5. Weekly rhythm and scoreboard

- A weekly calendar: which blocks of their available hours go to leads, appointments, content and delivery. Do it yourself first. Hire or outsource only once you know what works.
- A tracking table (`laps-log.csv` with columns `date,leads,appointments,presentations,sales,revenue`). Write the empty CSV next to the plan.
- A review ritual: every week, run

  ```bash
  python3 <skill-dir>/scripts/laps.py report laps-log.csv --targets L,A,P,S --price 750
  ```

  and change **one thing**, at the step the report shows is weakest against plan.

### 6. What "working" looks like

A short decision table for the end of the period: on target means repeat and raise the goal; leads fine but few appointments means change the hook or the offer of a call; presentations without sales means revisit packages and price; not enough leads means add volume or warmer sources. Mark the thresholds as your suggestions.

## When they come back with numbers

If the user returns with a log, run `laps.py report`, show the scoreboard, name the weakest step against plan, and suggest one change for next week. If they're tempted to drop the business for a new idea, the `business-idea-waitlist` skill's keep-or-quit check-in covers that.

## Ground rules

- Figures from the video (Chris's 100 views → 4 leads → $3,000 a month; the 80% of businesses that never call back) are illustrations and claims. Label them, and never present them as forecasts for this user.
- No fake scarcity, fake reviews, made-up client results, or posts that pretend to be customers. They break trust, the thing long form is meant to build, and often break platform rules or consumer law.
- Keep the user's voice. If they share past posts or emails, match them.
