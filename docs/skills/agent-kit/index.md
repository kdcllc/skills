# AI Orchestration Kit (agent-kit)

Installs an orchestrator/worker/evaluator multi-agent system into your project for Claude Code, Cursor, GitHub Copilot (VS Code), and OpenAI Codex. You get seven subagents with tiered model pins, orchestrator and criteria skills, an optional autonomous feature loop, and a project-specific `ORCHESTRATION.md`, plus skills.sh suggestions based on what the skill finds in your repo. Use it when you add, upgrade or re-target multi-agent orchestration in a repository. On an empty or near-empty directory it first asks whether to scaffold a project tree and creates nothing until you confirm.

## How it works

```mermaid
flowchart TD
    A["Install the skill:<br/>npx skills add kdcllc/skills --skill agent-kit"] --> B["Run /agent-kit<br/>in a session inside your project"]
    B --> C["Detect harnesses and inspect the repo"]
    C --> D["Interview: only what the repo can't tell it"]
    D --> E["Answers file:<br/>orchestration-kit.answers.json"]
    E --> F["Emitter (bin/emit.sh) writes the instance"]
    F --> G1["Claude Code"]
    F --> G2["Cursor"]
    F --> G3["GitHub Copilot (VS Code)"]
    F --> G4["OpenAI Codex"]
    G1 --> H["You run /feature"]
    G2 --> H
    G3 --> H
    G4 --> H
```

1. Add the skill to your project with `npx skills add kdcllc/skills --skill agent-kit`.
2. In a session inside the project, run `/agent-kit`. It detects which harnesses to target (several at once is normal) and inspects the repo for your stack, test commands and layers.
3. It interviews you only for what it can't infer, then writes `orchestration-kit.answers.json`.
4. The emitter (`bin/emit.sh`, or `bin/emit.cmd` on Windows outside Git Bash) compiles the one canonical template source into each harness's native files and writes `orchestration-kit.manifest.json`, so later upgrades are safe.
5. You start work with `/feature`.

The emitted agents, skills and architecture doc are filled in from your repo and your answers, not from generic placeholders.

## Where to next

- [Agents and roles](roles.md): the orchestrator, the seven subagents and the model tiers.
- [Run a feature](feature-workflow.md): the seven-phase `/feature` workflow and its fix-cycle loop.
- [Autonomous loop](autonomous-loop.md): the optional unattended backlog runner and its safety stops.
- [Memory and research](memory-and-research.md): the `_memory/` store and the `/research` workflow.
- [Developer guide](../../agent-kit/guide/README.md): the full reference, including [getting started](../../agent-kit/guide/getting-started.md) and the [decision guide](../../agent-kit/guide/decision-guide.md) for choosing a workflow.

<!-- include-readme: agent-kit -->
