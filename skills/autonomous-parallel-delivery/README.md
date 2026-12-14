# autonomous-parallel-delivery

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/autonomous-parallel-delivery)

Autonomous Parallel Delivery: Make safe defaults, coordinate parallel work, and minimize token waste. Use it when you want a feature built with few follow-up questions, independent work split across agents, and token cost kept under control.

## Install

```bash
npx skills add kdcllc/skills --skill autonomous-parallel-delivery
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills autonomous-parallel-delivery` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#autonomous-parallel-delivery/vX.Y.Z --skill autonomous-parallel-delivery` ([releases](https://github.com/kdcllc/skills/releases)) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Your agent loads the skill when your request matches its description, or you can name it: "use autonomous-parallel-delivery". The rules apply for the rest of the session.

Example prompts:

- "Use autonomous-parallel-delivery to build the export feature; only ask me if you are truly blocked."
- "Implement this ticket end to end, run independent work in parallel, and tell me which defaults you chose."
- "Finish the settings page with minimal questions and keep token cost low."

## Requirements

Nothing beyond an agent that supports skills. Parallel delegation needs a harness that can spawn subagents; otherwise the skill runs single-agent.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
