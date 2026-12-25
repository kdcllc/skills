# business-idea-waitlist

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/business-idea-waitlist)

Takes you from "I want to start something" to a tested business idea: pick one that fits you, write a dated plan, build a waiting-list sign-up page and read the results honestly. It also helps you package and price an offer and decide whether to keep going, pivot or quit your job.

## Install

```bash
npx skills add kdcllc/skills --skill business-idea-waitlist
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills business-idea-waitlist` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#business-idea-waitlist/vX.Y.Z --skill business-idea-waitlist` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (business bundle) | `/plugin install kdcllc-business@kdcllc` (business-idea-waitlist, go-to-market-laps and busy-people-outreach) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask your agent about the stage you are at; you can start in the middle, for example with a CSV of sign-ups.

### Pick an idea

**You say:** "What business should I start? I have about six hours a week."

**What the agent does:** Asks a short batch of questions about your interests, limits and contacts, shortlists two or three of the seven templates, and scores them on Passion, Problem, Profit, Precedent, Speed and Risk, with a reason for every score.

**What you get:** A scorecard table, one recommended template with a runner-up, and a proposed test start date and decision date. The agent offers to write your dated plan next.

### Build a waiting list

**You say:** "Make a waitlist page to test my idea before I build anything."

**What the agent does:** Drafts two or three versions of the promise for you to choose from, tailors the answer choices of the five questions to your audience, and fills in the bundled page template.

**What you get:** A page (by default `waitlist/<slug>/index.html`) and a launch checklist. The agent tells you whether the page is in demo mode, where responses stay in one browser, or sends them to a form endpoint.

### Read the sign-ups

**You say:** "Here are my sign-ups as a CSV. Is this worth pursuing?"

**What the agent does:** Asks for visits, start date and deadline if you have them, runs the analysis script, warns you if the data looks fake, reads the open-text answers and applies the decision table.

**What you get:** A report that gives the decision first, then the evidence, then dated next steps.

**Run it yourself:** `python3 scripts/analyze_waitlist.py responses.csv --visits 1200 --start 2027-01-04 --target 150 --out waitlist-report.md`

### Keep going or quit

**You say:** "Is this working, or should I switch to my new idea?"

**What the agent does:** Gathers the facts such as time spent, paying customers and profit, places you on the evidence ladder and applies the keep, change or switch rules.

**What you get:** A dated check-in file with one decision, the actions for the next two weeks and the next check-in date.

## Requirements

Python 3 (standard library only) for `scripts/analyze_waitlist.py`. The other stages need nothing beyond an agent that supports skills.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
