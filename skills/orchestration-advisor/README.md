# orchestration-advisor

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/orchestration-advisor)

Inspects a project and asks about its workload, then either recommends an agent orchestration shape (a single agent plus skills by default) or audits an existing orchestration system. It is read-only: it changes no file in your project unless you ask it to save its report.

## Install

```bash
npx skills add kdcllc/skills --skill orchestration-advisor
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills orchestration-advisor` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#orchestration-advisor/vX.Y.Z --skill orchestration-advisor` ([releases](https://github.com/kdcllc/skills/releases)) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask your agent to use the skill. It runs a signal-counting script, then asks one question: recommend a setup, or audit the existing one. It pre-selects audit when agents, an `agent-kit` install, crews or orchestrator skills already exist. It then asks six workload questions.

- **Design mode** recommends one shape with the evidence, the shapes it ruled out, a cost note and a next step.
- **Audit mode** maps each existing orchestration system, accounts for what enforces each gate (hooks, rubrics, CI and so on), and produces a current-vs-recommended comparison.

Example prompts:

- "Use orchestration-advisor: do I need multiple agents for this project?"
- "Use orchestration-advisor to audit my agents and hooks for overlap."
- "Use orchestration-advisor to choose between agent-kit, agent-composer and installing nothing."

Once you have decided on a shape, `agent-kit` (evaluator-gated feature work) or `agent-composer` (custom roles) builds it.

### Do I need multiple agents?

**You say:** "Use orchestration-advisor: do I need multiple agents for this project?"

**What the agent does:**

1. Finds your harness folders and lists existing agents, skills, hooks and MCP configuration (Step 1 — Detect).
2. Runs `bash <skill-dir>/scripts/inspect.sh <project-root>` and reads the signals (Step 2 — Inspect).
3. Asks "Recommend a setup, or audit the existing one?", pre-selecting design when no agents, crews or orchestrator skills exist. It then asks the six workload questions (Step 2, Step 3 — Ask about the workload).
4. Starts from the default of a single agent plus skills and picks another shape only when a signal or answer backs one of four reasons (Step 5 — Decide).

**What you get:** a chat report with the headings Recommendation, Evidence, Ruled out, Harness notes, Cost note, Next step and How to check this (Step 6 — Report). A file is written only if you ask.

**Run it yourself:** `bash <skill-dir>/scripts/inspect.sh .` prints one `key=value` line per signal and changes nothing. The start of a real run against this repository:

```text
harness_claude=1
harness_cursor=1
harness_copilot=0
harness_codex=1
agent_kit_installed=1
composer_crews=0
agent_files=7
...
```

The keys are defined in `references/signals.md`.

### Audit my agents and hooks

**You say:** "Use orchestration-advisor to audit my agents and hooks for overlap."

**What the agent does:**

1. Runs `inspect.sh`. Because `agent_files` is above 0, or an `agent-kit` install, crews or orchestrator skills exist, it pre-selects audit and shows those values (Step 2 — Inspect).
2. Maps each orchestration system separately: its phases, gates, agents, shared state and loop control. For each gate it names the enforcer (hooks, rubrics, CI and so on) or marks it prompt-only (Step 4 — Map, `references/audit.md`).
3. Judges overlap per flow and applies the audit rules: every suggested change must name its enforcer, and when no material change is found it says the current design fits (Step 5 — Decide, Audit mode).

**What you get:** a short summary in chat (headline, top suggestions, what was left alone) and an offer to save the full report as markdown. It writes nothing without your yes (Step 6 — Report, `references/report-audit.md`).

### Choose between agent-kit, agent-composer and nothing

**You say:** "Use orchestration-advisor to choose between agent-kit, agent-composer and installing nothing."

**What the agent does:**

1. Inspects the project and asks the workload questions as above (Step 2, Step 3).
2. Recommends one shape and ruled-out shapes with reasons (Step 5 — Decide).
3. Gives the matching row of its routing table as the next step: install nothing, `npx skills add kdcllc/skills --skill agent-kit`, or use `agent-composer` with one of its five patterns (Step 5, From recommendation to next step).

**What you get:** a recommendation and the exact next step. It installs nothing itself.

## Requirements

- bash, with `find`, `awk`, `sort`, `wc` and `tr` on `PATH`, for `scripts/inspect.sh`. `git` and `jq` are optional; without them some signals report `unknown`.
- Without bash, the skill counts the signals by hand and says so in the report.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/signals.md](references/signals.md) — what each inspected signal means
- [references/audit.md](references/audit.md) — the audit-mode procedure
- [references/patterns.md](references/patterns.md) — the orchestration shapes
