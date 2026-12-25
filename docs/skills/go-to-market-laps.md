# go-to-market-laps

Turns an offer that already sells a little into a weekly sales and content routine built on LAPS: Leads, Appointments, Presentations, Sales. Use it to work back from a revenue goal to weekly targets, plan daily content, write a sales script, or find the step of your pipeline that is leaking.

## How it works

```mermaid
flowchart TD
    R["Check readiness: do people pay?"] --> G["Gather offer, goal, hours, numbers and warm network"]
    G --> P["LAPS targets via laps.py plan"]
    P --> F["Go-To-Market Plan: lead sources, content calendar, four-base script, weekly rhythm"]
    F --> L["Log each week in laps-log.csv"]
    L --> C["laps.py report: scoreboard"]
    C --> O["Change one thing at the weakest step"]
    O --> L
```

1. The agent asks what evidence you have that people pay. If nobody has paid yet, it points you back to testing.
2. It gathers your offer, revenue goal, hours, current numbers and warm network, stating assumptions for any gaps.
3. It runs `scripts/laps.py plan` to work the goal back to weekly LAPS targets. Default conversion rates are labeled as assumptions to replace after two weeks.
4. It writes `<Business> - Go-To-Market Plan.md`: warm leads first, a two-week calendar of short form, long form and lead form, a sales script following four bases (opening, discovery, presentation, completion) and a weekly rhythm, plus an empty `laps-log.csv`.
5. Each week, `scripts/laps.py report` shows the scoreboard, and you change one thing at the step that is weakest against plan.

<!-- include-readme: go-to-market-laps -->
