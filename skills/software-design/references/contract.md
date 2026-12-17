# software-design contract

Frozen interfaces for the `software-design` skill. Scripts, templates, hooks, tests and docs build
against this file. A later task never edits it; a gap is reported as a follow-up and fixed in a
contract revision. All scripts are Bash 3.2-compatible, use POSIX tools only, and never need `jq`,
Python or Node.

## 1. Profile

`scripts/detect.sh [root]` inspects `root` (default `.`) and prints one JSON object on stdout. With
`--write` it also writes the same bytes to `<root>/design/profile.json`. It writes JSON without `jq`
and exits 0 even when nothing is detected.

| Key | Type | Values |
| --- | --- | --- |
| `stacks` | array of string | any of `dotnet`, `python`, `typescript`; `[]` when none |
| `unsupported` | array of string | open list of detected-but-unsupported stack names (`java`, `go`, `other`, ...), never gated |
| `hosting` | string | `app-service`, `functions`, `container-apps`, `aks`, `lambda`, `ecs`, `on-prem`, `unknown` |
| `mode` | string | `greenfield` (no source files for any stack) or `brownfield` |
| `signals` | array of string | repo-relative `path` strings that produced the detection |
| `monorepo` | bool | `true` when more than one project root or stack manifest is found |

Hosting precedence when several signals match, by signal source, first wins: (1) the `host:` value in `azure.yaml` (`appservice` → `app-service`, `containerapp` → `container-apps`, `function` → `functions`, `aks` → `aks`); (2) `host.json` → `functions`; (3) Bicep/Terraform resource types (`Microsoft.Web/sites` with kind `functionapp` → `functions`, other `Microsoft.Web/sites` → `app-service`, `Microsoft.App/containerApps` → `container-apps`, `azurerm_kubernetes_cluster`, Kubernetes manifests or Helm `Chart.yaml` → `aks`); (4) `serverless.yml`, a SAM `template.yaml` with `AWS::Serverless`, or `cdk.json` → `lambda`; (5) an ECS task-definition JSON → `ecs`; (6) a `Dockerfile` alone → `container-apps`; otherwise `unknown`. `on-prem` is never auto-detected; it is set only by the user. A root that is not a directory prints one stderr line (`software-design: root not found: <root>`) and exits 1.

`scripts/preflight.sh` checks these tools per detected stack:

- `dotnet`: `dotnet`
- `python`: `python3`, `ruff`, `pyright`, plus `lint-imports` when `.importlinter` exists at the repo root
- `typescript`: `node`, `npx`

Preflight prints one `missing: <tool> (<hint>)` line per absent tool and exits 0.

Example:

```json
{"stacks":["python","typescript"],"unsupported":["go"],"hosting":"container-apps","mode":"brownfield","signals":["pyproject.toml","package.json","go.mod","Dockerfile"],"monorepo":true}
```

## 2. Gate CLI

```
scripts/gate --scope file|closure|full [--harness claude|cursor|copilot|git|none]
             [--timeout SECONDS] [--stack S] [PATH...]
```

Auto-fix runs first (formatters, `--fix` linters), then the checks run. Defaults:

- `--harness none`.
- `--timeout`: 60 for `file`, 600 for `closure`, none (no limit) for `full`. A timeout is an
  infrastructure error (section 3).
- `--stack S`: the name of any adapter file under `scripts/stacks/` (`dotnet`, `python`, `typescript` in v1; `_example` for tests), repeatable. When absent the gate runs every
  stack that `detect.sh` reports (absent means all detected).
- `PATH...`: files to check under `--scope file`. When absent under `--scope file`, the files changed
  in `git diff HEAD` (staged plus unstaged). Without git, or outside a work tree, that is an
  infrastructure error per section 3. `closure` and `full` ignore `PATH...`. A `--stack` naming a stack `detect.sh` did not report runs that adapter anyway when `scripts/stacks/<stack>.sh` exists, else it is an infrastructure error (1) for that stack. An empty change set under `--scope file` exits 0 silently.

Scopes: `file` runs fix and the per-file checks on the named files; `closure` runs the checks over
the changed files and what depends on them; `full` runs every check over the whole repo, plus the
baseline comparison (section 7).

Example: `scripts/gate --scope closure --harness claude`.

## 3. Exit codes

| Code | Meaning |
| --- | --- |
| 0 | Clean. Prints nothing (zero bytes on stdout and stderr). |
| 2 | Actionable failures (section 4 output). |
| 1 | Infrastructure error (missing tool, no git, timeout, bad arguments). Only for `--harness git|none`. |

Under `--harness claude|cursor|copilot` an infrastructure error exits 0 and prints exactly one stderr
line, `software-design: skipped <entry>[; <entry>...]`, for example `software-design: skipped python: ruff not found`.
An entry is `<unit>: <reason>` or a bare `<reason>`. A unit is a stack name, `diff-guard` or `ratchet`; a bare reason marks a gate-level condition (bad arguments, no temp dir, not a git repo), for example `software-design: skipped not a git repo`.
Hooks never block on infrastructure problems.

**Precedence for mixed multi-stack runs.** The gate runs every selected adapter, then decides:

1. Any adapter returned 2 (violations): exit 2, print the section 4 output. Skip notices for adapters
   that returned 1 are printed before the violation output (stderr for claude|cursor|copilot, stdout for git|none), so `rerun:` stays the final line.
2. Else any adapter returned 1: apply the harness rule above (`git|none` exit 1; `claude|cursor|copilot`
   exit 0 plus the notice).
3. Else exit 0, silent.

A timeout counts as infrastructure (1) for that adapter. The violation lines it already emitted pass
through the section 7 baseline filter first; only the non-baselined lines are kept, and they make the
run exit 2.

An adapter that returns 2 but also had a tool fail without diagnostics writes one stderr line,
`software-design: skipped <reason>` (section 6). The gate turns such a line into a skip entry
`<unit>: <reason>` (printed before the violations per the precedence rule); the unit's non-baselined violations are still kept and make the run exit 2.
When every violation line of that unit is baselined, the unit counts as an infrastructure result
(harness rule above), never silent.

Outside a git work tree, `--scope file` with no paths reports the bare entry `not a git repo`.
`--scope closure|full` still runs the adapters, and diff-guard reports the entry
`diff-guard: not a git repo`, so `--harness git|none` exits 1 there and the hook harnesses exit 0
with the notice.

Skip notices are aggregated into one line in total:
`software-design: skipped <entry>[; <entry>...]` (entries as above).

Worked examples (`--harness claude`):

- python returns 2, typescript returns 1 (biome missing): exit 2; stderr has `software-design: skipped typescript: biome not found`, then the
  violation lines and the `rerun:` line.
- python returns 1 (ruff missing), typescript returns 1 (tsc missing): exit 0; stderr is exactly
  `software-design: skipped python: ruff not found; typescript: tsc not found`. Under `--harness git`
  the same run exits 1 with that line on stdout.
- python emits 2 violation lines, then hits `--timeout`: exit 2; `software-design: skipped python: timeout after 60s` precedes the
  2 kept lines.
- python returns 0, typescript returns 0: exit 0, zero bytes.

## 4. Failure output

On exit 2 the gate prints deduplicated violation lines in this shape, one per line:

```
path:line rule message
```

At most 20 violation lines and 2048 bytes of violation lines (the `… N more` and `rerun:` lines are not counted). Deduplication keeps the first occurrence; lines are sorted by path, then numeric line. When truncated it adds `… N more` (N = lines omitted), and
it always ends with one final line, `rerun: <exact command>`, the command that reproduces the result.

```
src/app/orders.py:42 reportGeneralTypeIssues "str" is not assignable to "int"
src/app/orders.py:57 F401 `os` imported but unused
… 3 more
rerun: scripts/gate --scope closure --harness claude
```

Where it goes, by harness:

| Harness | Destination |
| --- | --- |
| `claude` | stderr (hook exit 2 feeds stderr back to the agent) |
| `cursor` | `stop` hook JSON on stdout: `{"followup_message":"<text, newlines escaped>"}` |
| `copilot` | the format task 08 records in `references/hooks.md` from verified vendor docs |
| `git`, `none` | stdout |

## 5. Caller dedupe

Under `--harness claude`, a Cursor caller exits 0 silently without running, because Cursor's native
hook runs the gate. A Cursor caller is: env `CURSOR_PROJECT_DIR` set, or stdin JSON containing
`"cursor_version"` (the signals `skills/agent-kit/templates/tools/kit-guard.sh` `is_cursor_caller`
uses). The `hook_event_name` + `preToolUse` signal at `kit-guard.sh:247` is deliberately not used,
because Copilot sends the same shape.

There is no result cache and no lock. Every other invocation runs the adapters and renders its own
result for its own harness. Copilot also runs `.claude/settings.json` hooks, so a repo with Claude
and Copilot hooks may run the gate twice per change. That costs time only and is documented in
`references/hooks.md` and the README.

## 6. Stack adapter interface

`scripts/stacks/<stack>.sh` is sourced by `gate` and defines these shell functions (`<stack>` is
`dotnet`, `python` or `typescript`). The working directory is the repo root; every path passed in and
printed out is repo-relative with `/` separators. For `closure` and `full` the changed files come from
env `SD_CHANGED_FILES` (newline-separated, repo-relative), set by `gate` from `git diff --name-only HEAD` plus
untracked files (`git ls-files --others --exclude-standard`).

| Function | Arguments | Returns | stdout |
| --- | --- | --- | --- |
| `sd_<stack>_applies` | `PATH...` (optional; the files in scope) | 0 yes, 1 no | nothing |
| `sd_<stack>_fix` | `PATH...` | always runs the fixer; 0 even if issues remain; 1 only when the tool is missing or crashes | nothing (leftovers are reported by check) |
| `sd_<stack>_check_file` | `PATH...` | 0 clean, 2 violations, 1 infra | `path:line rule message` lines |
| `sd_<stack>_check_closure` | none (uses `SD_CHANGED_FILES`) | 0 / 2 / 1 | `path:line rule message` lines |
| `sd_<stack>_check_full` | none | 0 / 2 / 1 | `path:line rule message` lines |
| `sd_<stack>_fingerprints` | none (whole repo) | 0 on success, 1 infra | one section 7 fingerprint line per violation |
| `sd_<stack>_mutation` | none; optional; called only under `--scope full` when env `SD_MUTATION=1` (default unset = off) | same 0 / 2 / 1 as check | `path:line rule message` lines |

Adapters print nothing else on stdout; diagnostics go to stderr and are not shown to the agent. The
one exception: an adapter that returns 2 and also had a tool fail without diagnostics writes one stderr
line, `software-design: skipped <reason>`, which the gate reads (section 3).

## 7. Baseline fingerprint

Existing violations in a brownfield repo are recorded once and only new ones fail.

- `design/baseline/<stack>-<tool>.txt`: one line per violation, sorted and unique, in the form
  `tool|rule|path|normalized-message`. Line numbers are excluded and whitespace in the message is
  collapsed to single spaces, so moving code does not create a new violation.
- `design/baseline/<stack>.baselined`: an empty file meaning "this stack has been baselined, possibly with zero violations". It adds no lines, so diff-guard never flags it; `ratchet.sh` reads it as a baselined stack; `baseline.sh` refuses to overwrite a stack that has one unless `--force` is given.
- `design/baseline/counts.txt`: one `tool count` line per tool (for example `ruff 14`); the count may
  only go down.

Example line: `ruff|F401|src/app/orders.py|`os` imported but unused`.

## 8. Profiles

Chosen at install with `scripts/install.sh --profile lean|strict` (default `lean`).

| Profile | For | Hooks |
| --- | --- | --- |
| `lean` | frontier models | Stop/stop closure gate per harness plus lefthook pre-push full gate (`--scope full --harness git`), and nothing else |
| `strict` | lower-tier models | everything in `lean`, plus the post-edit file gate (Claude `PostToolUse` matcher `Edit|Write|MultiEdit`; Cursor `afterFileEdit` auto-fix only) and lefthook pre-commit file scope |

## 9. State paths

In a target repo, `gate`, `ratchet.sh`, `postmortem.sh` and preflight write only these paths:

- `design/profile.json`
- `design/baseline/`
- `design/adr/`
- `design/replay/` (postmortem output)
- `design/.preflight-<hash>` (preflight cache)

`scripts/install.sh` writes more:

- the `design/` paths above (`design/profile.json`, `design/adr/0001-architecture.md`)
- hook config files per harness (`.claude/settings.json`, `.cursor/hooks.json`,
  `.github/hooks/software-design.json`, and the lefthook config)
- stack templates (including `.github/workflows/software-design-<stack>.yml` and `lefthook-<stack>.yml`)
- a `.gitignore` append (`design/.preflight-*`)

Install rule: it creates missing files, prints a `merge:` snippet for an existing file whose rendered
content differs, appends `.gitignore` entries, and writes `design/profile.json` only when absent
(printing `merge: design/profile.json` when the detected profile differs).

`gate` writes no state of its own. Under `--scope full` it calls `ratchet.sh`, which may only lower
`design/baseline/` (section 7). Other than that, `gate` writes nothing outside stack-native config
files and hook configs; `design/adr/` and `design/replay/` are written by install and postmortem, not by `gate`.
