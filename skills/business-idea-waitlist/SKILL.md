---
name: business-idea-waitlist
description: "Take someone from 'I want to start something' to a tested business idea: interview them (CHEST audit and Passion/Problem/Profit/Precedent scorecard), match them to one of seven business templates (AI consulting, rank and rent, buying a retiring owner's business, trend-report assessment, resale starter, niche software and community, local home service), write a dated personal plan, build a five-question waiting-list sign-up page, analyze sign-up results, design bronze/silver/gold packages and price tests, and run keep-going-or-quit check-ins (product-market fit, iterate vs. switch, quitting a job). Use this whenever the user wants to choose, compare, plan or validate a side business or startup idea, test demand before building, set up a waitlist or pre-launch page, write a 'my plan' from a business template, make sense of waitlist or survey sign-ups, price or package an offer, or decide whether to keep going, pivot, or quit their job for a side hustle, even without mentioning templates or waiting lists."
license: MIT
metadata:
  version: "0.2.1"
  source: "The Diary Of A CEO with Daniel Priestley and Chris Koerner (https://www.youtube.com/watch?v=xxu6uc6Xxdc)"
---

# Business Idea → Waiting List (`business-idea-waitlist`)

Help one person pick a business idea that fits them, turn it into a dated plan, test demand with a waiting list before building anything, and read the results honestly. The core belief behind all of it, from the source video: **test whether people want the outcome before you build the product.** The first target is *how quickly can you get 150 people to join?*

The work has six stages. Users often arrive mid-way ("here's my CSV of sign-ups", "write me a plan for rank and rent"), so figure out which stage they're at and start there rather than marching them through from the top.

| Stage | User says something like | You produce |
|---|---|---|
| 1. Pick an idea | "What business should I start?", "Compare these ideas" | A filled scorecard and one recommended template |
| 2. Write my plan | "Make me a plan for X" | `NN - <Template> - My Plan.md` |
| 3. Build the waiting list | "Make a waitlist / landing page" | Promise + `waitlist.html` (and form copy) |
| 4. Read the results | "Here are my sign-ups", a CSV | Analysis report with a decision |
| 5. Packages and price | "What should I charge?", "How do I package this?" | Three packages, a conversation script, objection log |
| 6. Keep going or quit | "Is this working?", "Should I quit my job?" | A dated check-in with a decision |

When a stage ends in "go", the next work usually belongs to a sibling skill if it's installed: `go-to-market-laps` for the weekly sales and content rhythm, and `busy-people-outreach` for messages to experts, investors or warm contacts.

## Reference files

Read only what the current stage needs.

- `references/templates/00-compare-and-choose.md`: the seven ideas in one table, the scorecard, and ideas to avoid. Stage 1.
- `references/templates/01-…07-*.md`: one template per idea. Stage 2 reads the chosen one in full.
- `references/example-plan-ai-consulting.md`: a finished personal plan. It shows the depth and tone a Stage 2 plan should reach: real dates, real numbers, messages ready to send, a weekly scoreboard, and a decision table.
- `references/waiting-list-best-practices.md`: the whole method, including the decision table for results and the CAOS test. Stages 3 and 4.
- `references/waiting-list-questions.md`: the five sign-up questions with example answer choices. Stage 3.
- `references/packages-and-pricing.md`: bronze/silver/gold, informed price guesses, selling to learn, the objection log, and how to read a price test. Stage 5.
- `references/keep-or-quit.md`: the evidence ladder, keep/change/switch rules, the wing-walker's code for quitting a job, and a check-in template. Stage 6.

If the user's working folder has its own `Business Idea Templates/` or `Waiting List*.md` files, prefer those: they may be newer or customized. The bundled copies are the fallback.

## Ground rules that apply in every stage

- **Keep the source honest.** Figures in the templates (Chris's $17 crane site earning $500 a month, $4,000 + $750 a month consulting, the 80% / 20% phone-call rates) are the speakers' claims, not checked facts. Label them that way when you use them, and mark your own additions the way the templates do, with **(added)** or "suggested starting point".
- **Use real dates.** Run `date` (or use the date you were given) and write absolute dates with weekdays, like "Monday, January 4, 2027". A plan with "Week 1" can't be acted on or checked against.
- **Never design anything that takes money or card details for a product that doesn't exist.** False-store tests end at "not available yet, join the waiting list". Rank-and-rent sites never get invented reviews, addresses or licences. These come from the templates' **(added)** guardrails and they protect the user legally as well as ethically.
- **One audience, one outcome per page or plan.** If the user wants to test two, make two. Otherwise nobody can tell what people responded to.
- **Ask, then move.** Ask the few questions that change the answer, a short batch at a time, and fill sensible defaults for the rest, stating them as assumptions to confirm (the example plan's "Assumptions to confirm" checklist is the model).

---

## Stage 1: Pick an idea

Goal: one recommended template that fits this person, with reasons they can check.

1. **Learn about them.** Ask briefly, in one batch:
   - The CHEST audit: **C**hildhood obsessions, conversations they **H**ijack, whose work they **E**nvy, where they **S**pend money, what they'd **T**each for free.
   - Practical limits: hours per week, money they can afford to lose on a test, whether they prefer in person or online, local or remote, and skills or industries they already know.
   - Who they already know (business owners? a trade? an industry community?). Several templates depend on warm contacts.

   If the conversation or memory already answers some of these, don't ask again.

2. **Shortlist two or three templates** from `00-compare-and-choose.md` using "Best if you…" and what they told you. Rule out the "ideas the speakers would avoid" (trading, drop shipping, easily automated white-collar services, anything outside their background) and say why.

3. **Fill the scorecard** for the shortlist: Passion, Problem, Profit, Precedent, Speed, Risk, each 1–5, total out of 30. Give a one-line reason for every score so the user can push back on it. Present it as a markdown table.

4. **Recommend one**, name the runner-up, and propose a test start date and a decision date (usually 2–4 weeks later). Offer to go straight to Stage 2.

If they just want the scorecard for ideas they already have, even ideas outside the seven, score those. The scorecard works for any idea.

## Stage 2: Write my plan

Goal: a personal plan they could start on Monday. Read the chosen template in full, plus `example-plan-ai-consulting.md` for the target standard.

The template has blanks (`______`) and generic tables. The plan replaces them with this person's specifics. Include, adapting to the template:

1. **Goal with a date**, such as "one paying client by Friday, January 29, 2027" or "first $100 profit by …".
2. **Assumptions to confirm**, as a checklist.
3. **The offer or promise**, in one sentence, for one audience and one outcome.
4. **Prices or numbers to test**: usually three packages (bronze / silver / gold), or the template's numbers table filled with estimates marked as estimates.
5. **A week-by-week schedule** with real dates and a measurable target each week.
6. **Ready-to-use words**: first message, follow-up, call script or listing, written for their audience. Keep them short and human, without hype.
7. **The template's checklists** (due diligence, before the first job, before buying stock), kept in.
8. **A weekly scoreboard table** with the dates filled in.
9. **A decision table** for the decision date: what result means go, change or stop. Link to the waiting-list stage where it fits.

Save it as `NN - <Template Title> - My Plan.md`. Put it next to the user's templates folder if they have one (`Business Idea Templates/`), otherwise in the working directory. Don't overwrite an existing plan with the same name: ask, or add a suffix. Give the path when you're done, and say which numbers are yours rather than the video's.

## Stage 3: Build the waiting list

Goal: a page that tests demand honestly and collects answers you can compare.

1. **Write the promise.** Sell the outcome and leave out how it will be delivered:
   > In 2027 we're launching a new approach to **[problem]** for **[audience]**. If you want **[outcome]**, join the waiting list and we'll send you the details as soon as it's ready.

   Draft two or three variants and let the user pick. If they want to test several audiences or problems, plan one page each.

2. **Tailor the five questions** from `waiting-list-questions.md`. Keep the wording of the questions. Rewrite the answer choices for this audience: situation, outcome, obstacle, and budget bands that fit the price being tested. Keep questions 1–4 multiple choice so answers can be compared, keep "Other" options, and add the optional angel-investor question only if they plan to raise money.

3. **Build the page** from `assets/waitlist-page.html`. Copy it to the user's folder (default `waitlist/<slug>/index.html`) and edit only the `CONFIG` block near the bottom: headline, promise, `listId`, the tailored answer choices, `askInvestor`, `priceTest` and `FORM_ENDPOINT`. The rest of the page reads from it. The template already:
   - collects the email first and saves it straight away (`stage: "email"`), so people who drop out at the questions are kept
   - shows the questions as step two, then saves a full row (`stage: "complete"`)
   - uses stable field names (`email, situation, outcome, obstacle, budget, anything_else, investor, submitted_at, variant, list_id, stage`) that the Stage 4 script expects
   - has a `FORM_ENDPOINT` setting: empty means demo mode, where responses stay in that one browser and can be exported as CSV; a Formspree, Getform or similar JSON endpoint means they're sent there. Tell the user which mode they're in, because a page in demo mode collects nothing from real visitors.

   Open the page or read it back to check that no `[problem]`-style brackets are left in the CONFIG block.

   If the user would rather use Google Forms, Tally or Typeform, skip the HTML and give them the exact question and answer text to paste in, in the same order and with the same column meaning.

4. **Optional willingness-to-pay test.** If they want one, set `priceTest` with two or three prices. Visitors get one at random (or by `?v=a` / `?v=b`), and clicks are recorded as `stage: "price_click"` rows. The button only shows "This isn't available yet", with no checkout and no card field. Keep it that way.

5. **Launch checklist.** Finish with the relevant lines from the best-practices checklist: a deadline for 150 sign-ups, where they'll post (friends, family, Facebook groups where people ask for recommendations), tracking visits as well as sign-ups, and emailing new sign-ups soon about only what they signed up for.

## Stage 4: Read the results

Goal: an honest decision, not encouragement.

1. **Get the data.** Usually a CSV export. Ask for the number of **visits** if they have it: without visits you can't tell "nobody wants this" from "nobody saw it". Also ask for the start date and the 150-sign-up deadline.

2. **Run the analysis script** (needs only Python 3):
   ```bash
   python3 <skill-dir>/scripts/analyze_waitlist.py responses.csv --visits 1200 --start 2027-01-04 --target 150 --out waitlist-report.md
   ```
   With `--out` it writes the report and prints only a short summary. It matches columns by name (`situation`, `outcome`, `obstacle`/`held back`, `budget`, `anything else`, `email`) and copes with Google Forms and Tally headers. If it can't find a column it says so: use `--map obstacle="What stopped you?"` to name it. It reports totals, conversion, completion rate, counts for each question, the largest situation × obstacle × budget segments, the share of budgets at the top tier and above, the open-text answers, and the decision-table row the numbers point to. It also checks the data itself (placeholder emails, answers repeated word for word, sign-ups at suspiciously regular times) and puts a warning at the top of the report if anything looks fake. Pass that warning on to the user before any conclusions.

3. **Read it like a skeptic.** The script handles counting. Interpretation is your job:
   - Look at **obstacle and budget together**. The prize is a segment that shares a problem *and* has money to solve it.
   - Read every open-text answer. Group the recurring themes, and flag **surprises**: a problem many people named that you didn't ask about may be the better idea, so suggest a second waiting list for it.
   - Small numbers: under about 30 responses, describe patterns as hints, not findings.
   - Discount sign-ups from friends and family when the user can identify them. Praise isn't orders.

4. **Decide**, using the decision table in `waiting-list-best-practices.md` (fast 150 with consistent answers and budget → sales conversations; good sign-ups but a different problem → second list; low budgets → change audience or offer; real traffic but few sign-ups → rewrite the promise once, then the next idea; little traffic → not tested yet). Then check **CAOS**: can they now state the Concept, Audience, Offer and Sales plan? Say which parts are still blank.

5. **Write it up** in the report file: the decision first, then the evidence, then next steps with dates. End with the reminder that a waiting list shows interest, not proof. The real proof is people paying, staying and buying again, so the next step after "go" is always sales conversations or a paid pilot.

## Stage 5: Packages and price

Goal: a price the market will pay and an offer people choose, found by talking to buyers. Read `references/packages-and-pricing.md`.

1. **Make an informed first guess.** Find what mature competitors charge, including in similar cities or markets. If you can't look it up, say so and ask the user. Note the lowest price that could make money, with costs listed, but don't let cost set the first price.
2. **Build bronze, silver and gold.** Make them differ in *what's included* (do it yourself / done with you / done for you, training or not, support level), not just size. Give each one a target buyer, a plain list of what's included and a price. Put the middle option where you expect most people to land.
3. **Write the conversation.** A short script for about 30 conversations: set expectations, ask where they are now and what they want, show the three packages, ask "Which one are you most drawn to?", and when they hesitate, "What's holding you back?" Include a commitment ask for a real deliverable ("It's ready to go. Shall we start on [date]?"). Never ask for money for something that doesn't exist. Use the false-store test for that.
4. **Set up the objection log and a results table** (date, segment, package shown, picked, price, objection in their words). Save it with the packages as `<Idea> - Packages and Price Test.md`.
5. **Read the results** with the table in the reference: everyone picks gold means raise prices; the same objection three times means change the offer. Move to Stage 6 once people pay.

## Stage 6: Keep going or quit

Goal: an honest, dated check-in. People usually come here discouraged or tempted by a new idea, so be calm and concrete, not cheerleading. Read `references/keep-or-quit.md`.

1. **Gather the facts**, asking only for what's missing: how long they've been at it, hours per week, paying customers, refunds or repeat orders, monthly revenue and profit, the trend, and what's pulling them elsewhere (another idea, quitting their job, burnout).
2. **Place them on the evidence ladder** (1–7) and say which rung they've reached, with the evidence.
3. **Apply the rules:** with no better-tested alternative, default to keep going. Change within the business before switching. Switch only for an idea with *better test results*, not more excitement. If they want to quit their job, use the wing-walker's code and the (added) checklist: months of savings, profit not revenue, trend, and the plan if income halves.
4. **Decide and date it:** keep going / change one named thing / switch / quit the job (yes or not yet), with the one or two actions for the next two weeks and the next check-in date. Fill in the check-in template from the reference and save it as `<Idea> - Check-in <YYYY-MM-DD>.md` so the next check-in can compare.
5. If the honest answer is "this isn't working and something else is", say so plainly. The video's advice is to keep going *by default*, not at any cost.

