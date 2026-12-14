# orchestration-advisor

Inspects a project and its workload and either recommends an agent orchestration shape (a single agent plus skills by default) or audits an existing orchestration system, then produces a report. It is read-only: it counts harness folders, agents, skills, hooks, rules, MCP servers, tests and CI, asks six workload questions, and reports evidence, a cost note and a next step. Use it when you ask which orchestration pattern fits, whether you need multiple agents, or want your agents, orchestrators or hooks audited for overlap.

## How it works

```mermaid
flowchart TD
    A["You ask which pattern fits or for an audit"] --> B["Step 1 Detect harness folders, agents, skills, hooks, crews"]
    B --> C["Step 2 Run scripts/inspect.sh, read key=value signals"]
    C --> D{"Mode question: recommend a setup or audit the existing one?"}
    D -- "Design" --> E["Step 3 Ask six workload questions"]
    D -- "Audit" --> F["Step 3 Ask six workload questions"]
    F --> G["Step 4 Map each system, its gates and enforcers"]
    E --> H["Step 5 Decide: single agent plus skills unless one of four reasons holds"]
    G --> I["Step 5 Audit rules, including the enforcer rule"]
    H --> J["Step 6 Report in chat: seven headings"]
    I --> K["Step 6 Short summary, then offer to save the full report"]
```

1. You ask which orchestration pattern fits, or ask for an audit. The skill lists the harness folders, agents, skills, MCP configuration, hook configs and existing `agent-kit` or `agent-composer` installs, and tells you what it found.
2. It runs `bash <skill-dir>/scripts/inspect.sh <project-root>`, which prints one `key=value` line per signal and changes nothing; a value of `unknown` is reported as unknown.
3. It asks one question, "Recommend a setup, or audit the existing one?", and pre-selects audit when `agent_files`, `agent_kit_installed`, `composer_crews` or `orchestrator_skills` show an existing system.
4. It asks six workload questions, one round at a time.
5. Design mode: the default is a single agent plus skills; another shape needs at least one of four reasons, each backed by a signal or workload answer. Audit mode first maps each system and the enforcer of each gate.
6. Design mode reports in chat under seven headings, from Recommendation to How to check this. Audit mode gives a short chat summary and offers to save the full report; nothing is written without your yes.

<!-- include-readme: orchestration-advisor -->
