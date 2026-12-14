# agent-composer

Designs a custom multi-agent crew from an interview, writes a YAML crew spec, and generates validated Claude Code and Cursor agent files plus an orchestrator skill. Use it when you want custom agents, a designed agent team or crew, a generated orchestration workflow, or subagents for Claude Code or Cursor. It fits when you need distinct roles, explicit handoffs and an orchestrator that schedules steps; if one agent or a single skill is enough, it says so during the interview.

## How it works

```mermaid
flowchart TD
    A["You ask for a custom crew"] --> B["Step 1 Detect: harness folders, existing agents and skills, name collisions"]
    B --> C["Step 2 Interview: goal, roles, handoffs, gates, tools, model tiers"]
    C --> D["Step 3 Spec: write .agent-composer/name.crew.yaml"]
    D --> E["validate.sh spec until exit 0"]
    E --> F["Show you the spec; nothing is generated until you confirm"]
    F -- "You confirm" --> G["Step 4 Generate agent files, orchestrator skill, roles, optional Cursor rule"]
    G --> H["Step 5 Validate: validate.sh tree, then manifest.sh write"]
    H --> I["Step 6 Report: files written and a walk-through of one run"]
```

1. You describe the crew you want. The skill detects `.claude/` and `.cursor/`, lists existing agents, skills and crew specs, and reports name collisions and how many agent files already exist.
2. It interviews you one round at a time: goal, inputs and deliverable, why each extra agent is justified, roles, handoffs, quality gates, tools and model tiers, and it recommends one pattern by name.
3. It writes `.agent-composer/<name>.crew.yaml` and runs `bash <skill-dir>/scripts/validate.sh spec <spec>` until exit 0.
4. It shows you the spec and generates nothing until you confirm it.
5. It generates the agent files and orchestrator skill for each target harness, asking before it overwrites an edited file or touches `.gitignore`.
6. It runs `validate.sh tree <project-root> <spec>` until exit 0, then `manifest.sh write <project-root> <spec>`.
7. It lists every file written and walks through one run of `/<name>`.
8. To change the crew, edit the spec and re-run the skill; `manifest.sh status` guards edited files on re-runs.

<!-- include-readme: agent-composer -->
