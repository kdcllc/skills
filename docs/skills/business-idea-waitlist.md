# business-idea-waitlist

Takes you from "I want to start something" to a tested business idea. Use it to choose or compare side business ideas, write a dated personal plan, build a waiting-list sign-up page, read the sign-ups, price and package an offer, or decide whether to keep going, pivot or quit your job. The aim is to test whether people want the outcome before you build the product.

## How it works

```mermaid
flowchart TD
    Q["Your request: find the stage you are at"] --> S1["1. Pick an idea: scorecard and one template"]
    S1 --> S2["2. Write my plan: dated personal plan"]
    S2 --> S3["3. Build the waiting list: promise and waitlist page"]
    S3 --> S4["4. Read the results: analysis report with a decision"]
    S4 --> S5["5. Packages and price: three packages and price test"]
    S5 --> S6["6. Keep going or quit: dated check-in"]
    Q -. "or start at your stage" .-> S2
    Q -. "or start at your stage" .-> S3
    Q -. "or start at your stage" .-> S4
    Q -. "or start at your stage" .-> S5
    Q -. "or start at your stage" .-> S6
```

1. **Pick an idea.** The agent asks about your interests, limits and contacts, shortlists two or three of the seven templates, scores them on Passion, Problem, Profit, Precedent, Speed and Risk, and recommends one.
2. **Write my plan.** It turns the chosen template into a plan with real dates, saved as `NN - <Template Title> - My Plan.md`.
3. **Build the waiting list.** It drafts the promise, tailors the answer choices of the five sign-up questions and fills in the bundled page. A page with no form endpoint runs in demo mode and collects nothing from real visitors.
4. **Read the results.** It runs `scripts/analyze_waitlist.py` on your sign-up CSV, passes on any warning that the data looks fake, reads the open-text answers and applies the decision table.
5. **Packages and price.** It builds bronze, silver and gold packages, a conversation script and an objection log.
6. **Keep going or quit.** It places you on the evidence ladder and writes a dated check-in with one decision.

You can start at any stage, for example with a CSV of sign-ups.

<!-- include-readme: business-idea-waitlist -->
