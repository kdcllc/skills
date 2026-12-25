# go-to-market-laps

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/go-to-market-laps)

Turns an offer that already has early proof (first paying customers, a waitlist that passed, people keeping the product) into a weekly sales and content routine built on LAPS: Leads, Appointments, Presentations, Sales. Use it when you want to work back from a revenue goal to weekly targets, plan daily content, write a sales script, or see which step of your pipeline is leaking.

## Install

```bash
npx skills add kdcllc/skills --skill go-to-market-laps
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills go-to-market-laps` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#go-to-market-laps/vX.Y.Z --skill go-to-market-laps` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (business bundle) | `/plugin install kdcllc-business@kdcllc` (business-idea-waitlist, go-to-market-laps and busy-people-outreach) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask your agent how to get more customers or to build a weekly sales plan, or name the skill: "Use go-to-market-laps for my business."

### Turn a revenue goal into a go-to-market plan

**You say:** "I have a few paying customers for my $750 package and want $6,000 of new sales in 8 weeks. Build me a sales plan."

**What the agent does:** Checks what evidence you have that people pay, then asks in one short batch about the offer, the buyer, your hours, current numbers, warm network and how you like to sell, stating assumptions for any gaps. It works the goal back to weekly targets with `scripts/laps.py plan`, using your conversion rates or defaults labeled as assumptions to replace after two weeks.

**What you get:** `<Business> - Go-To-Market Plan.md` with LAPS targets, warm and other lead sources, a two-week content calendar, a four-base sales script, a weekly rhythm and a table of what "working" looks like, plus an empty `laps-log.csv` next to it.

**Run it yourself:** `python3 scripts/laps.py plan --goal 6000 --price 750 --weeks 8 --start 2027-01-04 --lead-to-appt 0.25 --appt-to-pres 0.7 --pres-to-sale 0.3`

### Plan two weeks of content

**You say:** "Plan what I should post over the next two weeks to get leads for my business."

**What the agent does:** Plans a daily short-form hook in your buyers' words, one or two long-form pieces a week, and one simple next step (a form, a reply keyword, a booking link) at the end of every post. It does not invent results or testimonials.

**What you get:** a dated two-week table of short form, long form and lead form, with the first week's short posts written in full, as part of the plan file.

### Find the leaking step from your log

**You say:** "Here is my laps-log.csv. What should I change next week?"

**What the agent does:** Runs `scripts/laps.py report` against your weekly targets, shows the scoreboard, names the weakest step against plan and suggests one change.

**What you get:** a week-by-week table of leads, appointments, presentations, sales, revenue and conversion rates, and one thing to change.

**Run it yourself:** `python3 scripts/laps.py report laps-log.csv --targets 20,5,4,1 --price 750`

## Requirements

Python 3 (standard library only) for `scripts/laps.py`.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [references/source-notes.md](references/source-notes.md) — the source points with timestamps
- [CHANGELOG.md](CHANGELOG.md) — release history
