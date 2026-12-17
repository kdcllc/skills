# software-design replay eval

Deterministic check that the gates catch pinned defects and stay silent on clean changes. No LLM,
no network. Run it with:

```
bash tests/software-design/replay/run.sh
```

Each task builds a throwaway git repo from inline file content, applies a defect patch and (in a
separate repo) a control patch, and runs the declared gate. The defect must exit 2 with the
expected rule id in the output (a catch); the control must exit 0 with zero bytes (no false block).
The last line is `replay: <catch>/<total> caught, <fb> false blocks, <skip> skipped`; the exit
code is 1 on any miss or false block. A task whose `needs:` tool is missing prints
`SKIP <id>: <tool> missing` and does not fail the run, but if every task is skipped (nothing ran) the
run prints `replay: no task ran (all skipped)` and exits 1. A fixture that cannot be built (a failing
`setup:` command or git step) prints `SETUP <id>: <reason>`, is not counted as a catch or a false
block, adds `, 1 setup error` (or `, <n> setup errors` for more) to the summary line (only
when n > 0) and makes the run exit 1. The two diff-guard tasks need only git; the Python tasks
need ruff, pyright, lint-imports and vulture.

| Variable | Default | Meaning |
| --- | --- | --- |
| `SD_GATE` | `skills/software-design/scripts/gate` of this repo | gate to test |
| `REPLAY_TASKS_DIR` | unset | extra directory whose `*.yaml` tasks run in addition to `tasks/` |

## Add a private task

`scripts/postmortem.sh` writes a task skeleton to `design/replay/` in the project. Complete it in
the format of `skills/software-design/assets/templates/replay-task.yaml`, add the fixture
sections below, put it in a folder of your own and point `REPLAY_TASKS_DIR` at that folder:

```
id: my-task
needs: git                     # space-separated tools; git is always required
setup: bash "$SD_SCRIPTS/baseline.sh" --stack python   # optional, run after base is committed
expect:
  catch: true
  gate: scripts/gate --scope closure --harness none --stack _example
  rule: diff-guard/added-only  # rule id that must appear in the output
base:                          # committed first
  path/to/file.ts: |
    file content, indented four spaces
defect:                        # applied on top of base in one fixture: must be caught
  path/to/file.ts: |
    ...
control:                       # applied on top of base in another fixture: must pass silently
  path/to/file.ts: |
    ...
```

`--stack _example` runs the no-op adapter, so only the stack-neutral diff-guard needs to be available. Use a real
stack name to exercise that adapter (and list its tools in `needs:`). `$SD_SCRIPTS` is the gate's
scripts folder.

## Optional agent arms (by hand, never in CI)

The replay run above measures the gates only. To compare how an agent behaves with the skill, run
the same defect scenario by hand with any agent CLI, once per arm, from a fresh copy of the
task's base repo and with the same prompt:

1. **no skill**: the skill not installed.
2. **lean**: `scripts/install.sh --profile lean`.
3. **strict**: `scripts/install.sh --profile strict`.
4. **no hooks**: skill installed, hook configs removed so only the written guidance applies.

For each arm record whether the agent's final change passes
`scripts/gate --scope closure --harness none`, how many gate failures it hit on the way, and the
time and token cost. Do not wire these runs into CI: they call a model and are not deterministic.
