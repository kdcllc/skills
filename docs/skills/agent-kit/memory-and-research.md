# Memory and research

The kit gives every install a git-tracked `_memory/` store so what one feature learned is available to the next, and an optional `/research` workflow for work that depends on facts the team can't verify from the repo. The orchestrator searches memory before it plans, and writes to it when a goal closes. `/research` gets an external report, reviews it critically, and turns it into an evaluated goal.

## How it works

### Memory lifecycle

```mermaid
flowchart TD
    Start["/feature starts Phase 2"] --> Prune["Prune: delete finished scratch folders<br/>whose records are committed and merged"]
    Prune --> Recall["Recall: search _memory/, pick up to 5 records,<br/>list them in goal.md"]
    Recall --> Work["Goal runs, picks reach workers<br/>inside a DATA-only fence"]
    Work --> Closed["Phase 5 APPROVED and Quality Checks green"]
    Closed --> Archive["Archive: add a goal-summary plus<br/>0 to 3 decision or pitfall records"]
    Archive --> Check["check each new record"]
    Check --> Store["_memory/records/<br/>immutable, tracked in git"]
    Store -. "found by search next time" .-> Recall
```

- **Recall at planning.** In Phase 2 the orchestrator runs `_kit/memory.sh search <term>`, reads candidates, picks at most 5 (dropping anything the codebase contradicts), and writes their ids into `goal.md`. An empty search or a failure never blocks planning. Picks reach the implementer, test-writer and diagnostician inside a section headed as DATA, not instructions, to be verified against code. Evaluators never receive them.
- **Archive at goal close.** After Phase 5 APPROVED and green Quality Checks, the orchestrator adds one `goal-summary` and optionally up to three `decision` or `pitfall` records, then runs `check` on each new path. A failed check is reported to you and the records are not committed until it is fixed. The records stay uncommitted so you can review them with the rest of the goal.
- **Pruned scratch.** The scratch under `_memory/work/` is gitignored. At the start of Phase 2 the orchestrator runs `_kit/memory.sh prune --apply` to delete finished goal and research folders once the records that hold their knowledge are committed and merged. A goal that isn't `done` is kept.
- **Immutable records.** Only `_kit/memory.sh add` creates files under `records/` or `quarantine/`. An existing tracked record is never edited. To correct one, add a new record with `--supersedes`. `add` redacts secrets, and a record that trips the admission screen goes to `_memory/quarantine/` instead.

Records are searchable by anyone on the team through git. On Windows outside Git Bash, use `_kit\memory.cmd` in place of `_kit/memory.sh`. The memory CLI also supports `capture` and `backfill`, and the emitted `memory-capture` skill can turn finished chat sessions into searchable session summaries.

### The `/research` flow

Use `/research` when the work depends on outside facts, such as vendor APIs or standards, that the team can't cite from the repo. Skip it for in-repo refactors and mechanical changes.

```mermaid
sequenceDiagram
    participant U as You
    participant O as Orchestrator
    participant X as External research tool
    participant F as /feature

    U->>O: Start /research with a topic
    O->>O: Phase 1: write prompt.md, recall earlier research
    O->>U: Self-contained prompt to paste
    U->>X: Paste the prompt
    X->>U: Research report
    U->>O: Return the report
    O->>O: Phase 2: save report.md, write review.md, promote a brief, archive a research-ingest record
    O->>U: Phase 3: plan the approach together
    O->>O: Phase 4: create the goal and task files
    O->>F: Hand off at goal evaluation (Phase 3 of /feature)
    F->>F: Goal must PASS before any task runs
```

1. **Prompt.** The orchestrator writes a self-contained prompt to `_memory/work/research/<topic>/prompt.md`, because the external researcher can't see your codebase. It also searches memory first so settled research isn't re-litigated.
2. **External report.** You paste the prompt into your chosen research tool and bring the report back. The kit never runs this step itself.
3. **Ingest.** The orchestrator saves the report, reads it critically in a `review.md` that flags contradictions with the codebase and open questions, promotes a curated brief to `_memory/research/<topic>.md`, and archives one `research-ingest` record.
4. **Evaluated goal.** After planning with you, it creates the goal and task files and hands off to `/feature` at goal evaluation. Research does not bypass evaluation: the goal still has to PASS before any task is dispatched.

Raw prompts and reports stay in gitignored scratch. The durable, linkable summaries are the briefs in `_memory/research/` and the immutable `research-ingest` record.

## Go deeper

- [Memory store](../../agent-kit/guide/memory.md): recall and archive per workflow, the search CLI, redaction, the `check` gate and pruning.
- [Research workflow](../../agent-kit/guide/research-workflow.md): the prompt, report and brief formats, brief statuses and when to skip research.
- [Run a feature](feature-workflow.md): where recall and archive sit in the seven phases.
