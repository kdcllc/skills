# busy-people-outreach

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/busy-people-outreach)

Drafts short, specific messages that busy people are more likely to answer: a one-question email to an expert, a note to the people around someone famous, an intro request, a letter, a one-time follow-up, or personal messages to people who already trust you. Use it when you want to reach someone busy or tell your network about a new offer.

## Install

```bash
npx skills add kdcllc/skills --skill busy-people-outreach
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills busy-people-outreach` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#busy-people-outreach/vX.Y.Z --skill busy-people-outreach` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (business bundle) | `/plugin install kdcllc-business@kdcllc` (business-idea-waitlist, go-to-market-laps and busy-people-outreach) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask your agent to help you write to a specific person or group; it asks only for the details it is missing.

### Ask an expert one question

**You say:** "I want to email an author whose book I used to build my quiz funnel. Help me ask one question they might answer."

**What the agent does:** asks, in one batch, for what is missing (who they are, the one question, why them, one line of context, the channel and a sample of your writing). It narrows the question, drafts two to four sentences from your real details, and runs the checker on the draft.

**What you get:** a message ready to copy with a subject line, one line on why it is built that way, and a reminder to retype it in your own words before sending.

**Run it yourself:** `python3 <skill-dir>/scripts/check_ask.py drafts.txt --kind cold`

### Reach someone through the people around them

**You say:** "This founder is too well known to answer me. Who do I write to instead, and what do I say?"

**What the agent does:** drafts a gatekeeper note to an assistant, team member or co-founder that asks how best to approach the person, not for the favor itself.

**What you get:** a short note ready to copy, checked for length, a single question, placeholders and stock phrases.

**Run it yourself:** `python3 <skill-dir>/scripts/check_ask.py drafts.txt --kind gatekeeper`

### Tell your network about a new offer

**You say:** "I just started a bookkeeping service. Help me tell friends, past colleagues and old customers without being pushy."

**What the agent does:** helps you list 20 to 30 people who have the problem or know someone who does, and groups them into could buy, could refer and could give feedback. It writes a short personal message for each group, then one honest public post.

**What you get:** messages ready to personalize with one specific line each, the public post, and a tracker saved as `outreach-tracker.md` with room for one follow-up per person.

**Run it yourself:** `python3 <skill-dir>/scripts/check_ask.py drafts.txt --kind warm` (separate messages with a line containing only `---`)

## Requirements

Python 3 (standard library only) for `scripts/check_ask.py`.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [references/source-notes.md](references/source-notes.md) — the speakers' points with timestamps
- [CHANGELOG.md](CHANGELOG.md) — release history
