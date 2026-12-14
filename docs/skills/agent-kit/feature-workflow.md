# Run a feature

`/feature` is the kit's workflow for any non-trivial piece of work. It runs seven phases, from aligning with you on the problem to an approval-gated pull request. An evaluator gates every phase, so nothing moves forward on the orchestrator's say-so alone. Phases 6 and 7 are optional and are switched on or off by a `phases:` block in the goal file.

To start, type `/feature` in a session inside your installed project. Phase 1 then asks you structured questions about the work. To pick up an unfinished goal, type `/feature resume <goal>`; the orchestrator also lists unfinished goals for you to choose from, and it never resumes one automatically.

## How it works

```mermaid
flowchart TD
    P1["Phase 1: Alignment<br/>questions, no files created"] --> Confirm{"You confirm<br/>My Understanding?"}
    Confirm -- "not yet" --> P1
    Confirm -- "yes" --> P2["Phase 2: Goal creation<br/>_memory/work/goals/name/"]
    P2 --> P3{"Phase 3: Goal evaluation"}
    P3 -- "NEEDS REVISION (max 3 cycles)" --> P2
    P3 -- "REJECT or cycles used up" --> Esc["Escalate to you"]
    P3 -- "PASS" --> P4["Phase 4: Task execution<br/>implement, evaluate, fix"]
    P4 -- "fix cycles used up" --> Esc
    P4 -- "every task PASS" --> P5{"Phase 5: Final audit"}
    P5 -- "ISSUES: fix, then re-audit (max 3 cycles)" --> P5
    P5 -- "cycles used up" --> Esc
    P5 -- "APPROVED" --> QC["Quality Checks<br/>full test suites via terminal"]
    QC --> P6["Phase 6: Align docs<br/>optional"]
    P6 --> P7["Phase 7: Pull request<br/>optional"]
    P7 --> Approve{"You approve the draft?"}
    Approve -- "yes" --> Done["PR created or hand-over printed"]
    Approve -- "no" --> Edit["You edit or decline the draft"]
```

1. **Alignment.** The orchestrator asks 5 to 20 structured multiple-choice questions, including whether to align docs (Phase 6, default no), whether to open a pull request (Phase 7, default yes) and whether to run the optional behavioral QA gate. It summarizes "My Understanding" and waits for your explicit confirmation. No files are created in this phase.
2. **Goal creation.** It creates `_memory/work/goals/<goal>/` with a `goal.md`, one file per task (each with its acceptance criteria and a `writes:` fence listing the only paths that task may change), an append-only orchestration log and a `progress.md` resume checkpoint. When a task has several viable approaches, it presents the tradeoffs and waits for your decision.
3. **Goal evaluation.** An evaluator reviews the goal and every task's acceptance criteria. The only exit to Phase 4 is a PASS. Revisions are always re-evaluated, up to 3 times.
4. **Task execution.** Each task goes to an implementer (or a test-writer), then to an evaluator. See the loop below.
5. **Final audit.** An evaluator audits the whole goal for cross-task integration and regressions. After APPROVED, the full test suites run once through `terminal` as Quality Checks. Fixes are re-audited, up to 3 times. After that, the orchestrator archives what the goal taught into the memory store.
6. **Align docs (optional).** A docs-only pass syncs your documentation to the shipped code, evaluator-gated, and never touches code.
7. **Pull request (optional).** The orchestrator drafts the title and body and shows them to you. The pull request is never created before you approve the draft. It is skipped if you opted out, if work happened directly on the default branch, or if you decline.

### One task's loop

Each task runs through the same loop. A task is only complete after the evaluator returns PASS, and every fix is re-evaluated.

```mermaid
sequenceDiagram
    participant O as Orchestrator
    participant W as implementer or test-writer
    participant E as evaluator

    O->>W: Context package with the task and its acceptance criteria
    W->>O: Completion report
    O->>E: Task, report and criteria
    E->>O: Verdict
    alt PASS
        Note over O: Mark the task complete, start the next
    else NEEDS FIXES (cycle 1 to 3)
        O->>W: Fix cycle with the required-fixes list (models rotate)
        W->>O: Fix report
        O->>E: Re-evaluate every fix
        E->>O: Verdict
        Note over O,E: Repeats up to 3 cycles in total
    end
    Note over O: Still failing after cycle 3: escalate to you, or run the continuation ladder when the goal sets ladder to auto
```

The retry limit is 3 implement-then-evaluate cycles per task. After that, what happens depends on the goal's `ladder` setting. Interactive goals default to `escalate`: the orchestrator escalates to you and offers the continuation ladder as option 1. With `ladder: auto`, it runs the ladder first, then escalates if the ladder is exhausted. The ladder has three rungs: an arbiter checks whether the acceptance criteria themselves are wrong, the diagnostician finds the root cause for one more diagnosis-driven attempt, and a failing task can be split so that only the failing pieces are retried.

Some verdicts do not wait for the cycles to run out. A verdict tagged destructive, security or infra stops the cycles at once and escalates, from cycle 1.

## What you do and where state lives

You answer the Phase 1 questions and confirm the understanding, choose between approaches when asked, approve the pull request draft, and respond to any escalation with a decision from the options the orchestrator presents. You never spawn subagents or run Quality Checks yourself.

All of a goal's state is on disk in `_memory/work/goals/<goal>/`: the goal and task files, `progress.md`, `orchestration-log.md`, and a `spawns/` folder holding every context package and every verbatim report. The log is append-only and is written through `_kit/log-spawn.sh`. This is why a fresh session can resume a goal.

## Go deeper

- [Feature workflow](../../agent-kit/guide/feature-workflow.md): the seven phases in depth, fix-cycle rotation, the continuation ladder and the orchestration log.
- [Evaluation system](../../agent-kit/guide/evaluation-system.md): verdict vocabulary, acceptance criteria and the test ladder.
- [Which workflow when](../../agent-kit/guide/decision-guide.md): choosing between a direct edit, `/feature`, `/research` and the autonomous loop.
