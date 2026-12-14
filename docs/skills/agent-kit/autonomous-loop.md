# Autonomous loop

The autonomous loop is an optional part of the kit. Instead of one interactive feature at a time, a loop driver works through a backlog of small stories without you in the chat. Each story gets a fresh-context iteration that follows the same evaluator-gated flow as `/feature`, and a run ends with one pull request for you to approve. The loop is only present on installs where you chose it during `/agent-kit`.

!!! warning "Sandbox it first"
    Run the loop inside a sandbox (a worktree or container) with minimal credentials. A worktree only separates the git tree; it gives no filesystem, network or credential isolation. Any CLI flag that skips permission prompts or disables the CLI's own sandbox needs a container or VM. The driver never pushes and never bypasses permission prompts by itself.

## How it works

You write stories in the backlog, start the driver, and review the result. The driver owns story selection and every backlog change; the agent in each iteration only does the one story it was given.

```mermaid
flowchart TD
    Backlog["Backlog story<br/>_memory/loop/backlog.md"] --> Select["Driver picks the next eligible story"]
    Select --> Admit{"Write-set admission:<br/>protected paths?"}
    Admit -- "refused" --> Select
    Admit -- "admitted" --> Iter["Fresh-context iteration<br/>one story, feature flow"]
    Iter --> Gate{"Evaluator PASS and<br/>test rungs 1-2 green?"}
    Gate -- "yes" --> Commit["Commit lands, story marked done"]
    Gate -- "no" --> Retry["Attempt counted, story retried<br/>(3 attempts, then blocked)"]
    Commit --> Breakers["Driver checks the circuit breakers"]
    Retry --> Breakers
    Breakers -- "healthy" --> Select
    Breakers -- "backlog drained or max iterations" --> Result["Run ends with an exit code"]
    Result --> PR["You review the commits and ship one PR<br/>(you approve the draft)"]
```

1. **Backlog.** Stories live in `_memory/loop/backlog.md`. Each has a priority, `passes`, `attempts` and `blocked` fields, a `writes` list of path globs, a description that replaces Phase 1 alignment, and concrete acceptance criteria. Good stories are small, well specified and independently verifiable, sized to one context window. Whether work belongs in the loop at all is a choice covered in [which workflow when](../../agent-kit/guide/decision-guide.md).
2. **Story.** The driver picks the highest-priority eligible story and dispatches a fresh CLI session for it. Nothing carries over between iterations; state lives in the backlog, git and outbox files.
3. **Feature run.** The iteration follows the `/feature` phases with the story's acceptance criteria standing in for alignment. It inherits the continuation ladder for stuck stories. Phase 6 (docs alignment) runs per story unless the story opts out, and the loop never pushes during iterations.
4. **Result.** A commit lands only after an evaluator PASS and green test rungs 1 and 2, and the story's final audit runs the full suites before its commit. At the end of the run, you review the commits and run the ship step once to open a single pull request, which you approve.

## Starting a run

After `/agent-kit` has emitted `_loop/` and seeded the backlog, start a run from the repository root. The number is the maximum number of iterations, 10 if omitted.

```bash
_loop/loop.sh 10
```

On Windows outside Git Bash, use `_loop\loop.cmd 10` from cmd or PowerShell (Git for Windows is required). To give each concurrent slot its own git worktree, set `LOOP_WORKTREE=1`; `LOOP_SLOTS` (default 2, range 1 to 3) is only honored in that mode.

```bash
LOOP_WORKTREE=1 LOOP_SLOTS=2 _loop/loop.sh 10
```

The default `LOOP_CLI` is `claude -p`; unattended iterations still need a permission mode (project settings such as `permissions.defaultMode`, or `--permission-mode` in `LOOP_CLI`), or they may stall or refuse edits. Every CLI, the default included, needs the permission and sandbox setup in the guide's [CLI recipes](../../agent-kit/guide/autonomous-loop.md#cli-recipes), so follow that recipe form rather than copying a flag from elsewhere. To check the backlog without running anything, use `_loop/loop.sh --lint`.

## Safety stops

These guards are enforced by the driver and the `auto-loop` skill, not left to the agent's judgment.

| Guard | What it does |
|-------|--------------|
| Protected paths | The loop may not modify `_loop/`, the kit's agents and skills, `orchestration-kit.manifest.json` or `.gitattributes`. A violation reverts the iteration and stops the whole run immediately (exit 4). |
| Circuit breakers | Per slot: retire after 3 consecutive reaps with no commit, or 5 identical failure signatures. The run continues while other slots remain, and stops when all are retired (exit 2 or 3). |
| Per-story attempt cap | 3 attempts, then the story is marked `blocked` and an escalation entry is written. |
| Merge gate | Evaluator PASS and green test rungs 1 and 2 before any commit. |
| No pushing | The loop never pushes. One approval-gated pull request ships at the end of the run. |
| Budgets and timeouts | Opt-in knobs cap an iteration's wall clock and the token or dollar spend of a story or run. |
| Tamper check | Warns, or in worktree mode can quarantine, when a slot deletes tests, adds skip markers or removes assertions. |

Exit code 0 means the driver's own re-scan found no eligible story and no branch was quarantined. Anything else means the run stopped early, so check the run summary before trusting the backlog. A missing or unreadable backlog is a loud exit 5, never an empty run. Loops can burn large budgets without converging, so prefer more, smaller stories and let the breakers stop a drifting run early.

## Go deeper

- [Autonomous loop guide](../../agent-kit/guide/autonomous-loop.md): the iteration lifecycle, every driver knob, exit codes, quarantine markers and the unattended-run rules.
- [Run a feature](feature-workflow.md): the flow each iteration follows.
