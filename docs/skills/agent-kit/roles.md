# Agents and roles

The kit splits the work between one orchestrating session and seven specialist subagents. The orchestrator plans and coordinates but never implements; workers build in a fresh context; evaluators verify and never fix. Each role runs on one of three model tiers, so the expensive model decides and checks while cheaper models do the checklist work.

## How it works

The orchestrator is the hub. Every subagent gets a context package from it and returns exactly one report or verdict to it. Workers do not report to evaluators, and evaluators do not talk to workers.

```mermaid
flowchart LR
    Orch["Orchestrator<br/>(your main session, frontier tier)"]
    subgraph Workers["Workers"]
        Impl["implementer (light)"]
        TW["test-writer (light)"]
        EC["evidence-collector (light)"]
    end
    Term["terminal (fast)<br/>runs one command"]
    subgraph Evals["Evaluators"]
        Eval["evaluator (frontier)"]
        QA["qa-evaluator (frontier)"]
    end
    Diag["diagnostician (frontier)<br/>diagnosis only"]

    Orch -->|"context package"| Workers
    Workers -->|"completion report"| Orch
    Orch -->|"command + wanted result"| Term
    Term -->|"only that result"| Orch
    Orch -->|"work + context"| Evals
    Evals -->|"verdict"| Orch
    Orch -->|"task, reports, verdicts"| Diag
    Diag -->|"diagnosis report"| Orch
```

Each subagent starts with no conversation history, sees only what is in its prompt, and returns one response to the orchestrator. The orchestrator itself is one long session, which is why its state lives in files under `_memory/work/goals/<goal>/` rather than in the chat.

## The orchestrator and the seven subagents

| Role | What it does | What it may write |
|------|--------------|-------------------|
| Orchestrator (your main session) | Prepares context packages, spawns subagents, reads verdicts, decides what happens next, and saves each spawn's context and report. Never edits product code. | Goal folders, spawn records and the orchestration log (through `_kit/log-spawn.sh`) |
| `evaluator` | Skeptical reviewer of goals, task results and the final audit. Runs the code before scoring. | Nothing |
| `qa-evaluator` | Skeptical reviewer of user-facing behavior, working only from the evidence it is given. | Nothing |
| `implementer` | Focused worker that builds exactly one task or one fix per invocation. | Only the paths in the task's `writes` set |
| `test-writer` | Writes outcome-verifying tests with all external services mocked. | Only test files in the task's `writes` set |
| `evidence-collector` | Gathers behavioral QA evidence for the optional QA gate. Never issues verdicts. | Only the goal's `qa/` folder |
| `terminal` | Runs one Bash or PowerShell command and returns only the result you asked for, such as an exit code or the last lines. | Nothing by itself: it has no Edit or Write tools |
| `diagnostician` | Root-cause analysis when fix cycles keep failing. Runs the failing check itself and returns a diagnosis report. | Nothing |

Every spawn names its model explicitly, and every agent report states which model produced it, so you can see who did what.

## Model tiers

| Tier | Roles | Why |
|------|-------|-----|
| `frontier` | orchestrator, `evaluator`, `qa-evaluator`, `diagnostician` | Deciding and verifying need the strongest model. |
| `light` | `implementer`, `test-writer`, `evidence-collector` | Checklist-driven work keeps most of its quality at a lower cost when the plan and the checks are strong. |
| `fast` | `terminal` | Running one command and extracting a result needs no deep reasoning. An install without a `fast` pin runs `terminal` on the light model. |

Model IDs live in one file, `models.map.md`, which `/agent-kit` fills in for each harness. Re-run `/agent-kit` when providers rename models.

Retries rotate models so a stuck task isn't reviewed by the same blind spot. On a fix cycle, cycle 1 uses the normal light-tier implementer, cycle 2 uses a different model family at a comparable tier, and cycle 3 uses the frontier tier. Line-patch-only fix cycles do not rotate. See [Run a feature](feature-workflow.md) for the retry loop.

## Go deeper

- [Agents and model configuration](../../agent-kit/guide/agents-and-models.md): each agent's boundaries, the model map and fallback chains.
- [Architecture](../../agent-kit/guide/architecture.md): how the pieces fit together, who writes what, and the spawn audit trail.
