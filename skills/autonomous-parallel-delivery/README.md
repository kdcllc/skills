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

### Build a feature without stopping to ask

**You say:** "Use autonomous-parallel-delivery to build the export feature; only ask me if you are truly blocked."

**What the agent does:**

1. When a low-risk question comes up, picks the best-supported default from your requirements and project conventions, and carries on (Resolve questions without unnecessary interruption).
2. Reports each choice briefly as `**Decision:** ... **Reason:** ... **Other options:** ...` in the next progress update or the final delivery.
3. Stops and asks only when the question is blocking, consequential, irreversible or needs your approval or missing credentials.
4. Finishes with the delivery summary: **Delivered**, **Validated**, **Decisions and alternatives**, **Outstanding issues**, leaving out empty sections (Delivery standard).

**What you get:** the finished feature, the tests that were actually run with their results, and a list of the defaults the agent chose so you can overrule any of them.

### Split independent work across agents

**You say:** "Implement this ticket end to end, run independent work in parallel, and tell me which defaults you chose."

**What the agent does:**

1. Splits the work into independent streams such as implementation, tests, docs and review (Maximize productive parallelism).
2. Gives each worker a narrow objective, the context it needs, a deliverable and completion criteria, and runs them at the same time where the harness supports it. Dependent work stays sequential.
3. Integrates the results, resolves conflicts, runs end-to-end checks and gives one final summary.
4. If the harness cannot spawn subagents, runs single-agent and says so only when it matters. It never claims agents ran when they did not.

**What you get:** one combined result and an honest account of what ran in parallel.

### Keep token cost low

**You say:** "Finish the settings page with minimal questions and keep token cost low."

**What the agent does:**

1. Uses short, targeted prompts and only the context each worker needs (Control token cost without compromising quality).
2. Reuses earlier decisions and files instead of repeating searches, and prefers focused tests and diffs over long explanations.
3. Picks the cheapest model that is sufficient when it can choose, and saves deeper reasoning for hard or failed steps.
4. Keeps validation, security checks and acceptance criteria in full. It never cuts them to save tokens.

**What you get:** the same verified result with fewer tokens spent. The skill ships no scripts, so there is nothing to run yourself.

## Requirements

Nothing beyond an agent that supports skills. Parallel delegation needs a harness that can spawn subagents; otherwise the skill runs single-agent.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
