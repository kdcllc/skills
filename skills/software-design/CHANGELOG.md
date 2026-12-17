# Changelog

All notable changes to the `software-design` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `software-design/vX.Y.Z`.

## [Unreleased]

## [0.2.0] - 2026-12-17

### Added

- Opt-in mutation testing: `SD_MUTATION=1` with `gate --scope full` runs mutmut (Python) and StrykerJS (TypeScript) on changed files and reports surviving mutants, and Stryker.NET on code changed since HEAD, failing when a test project's mutation score is below `SD_MUTATION_MIN` (default 60). Off by default; available since 0.1.0, missing from its notes.
- A `<unit>: <reason>` skip entry when an adapter prints `software-design: skipped <reason>` and exits 2, so a skipped check is reported instead of looking clean.
- Preflight checks `lint-imports` when the repo has an `.importlinter` file.
- The TypeScript adapter reports location-less tsc errors as `tsconfig.json:1 TSnnnn ...` and writes a `skipped` line when a tool fails alongside other violations.
- The README lists optional tools and the .NET SDK 8 minimum; the docs page diagram shows preflight and thin trigger adapters for Functions.

### Changed

- Stack CI fragments run the gate through the path `install.sh` renders, with `--harness git --stack <stack>`, and pin current action majors (`checkout@v7`, `setup-python@v6`, `setup-node@v7`, `setup-dotnet@v6`).
- The gate normalises a unit's output in one pass, so a baseline of 2000 lines filters in under 1 s instead of up to about 20 seconds.
- The baseline filter now also applies to timed-out units, keeping only non-baselined lines.
- A unit whose violations are all baselined but which reported a skip reason counts as an infrastructure result, not clean.
- `install.sh` no longer rewrites an existing `design/profile.json`; it prints `merge: design/profile.json` when the detected profile differs. Rerun `detect.sh --write` after that notice.
- `contract.md` and `hooks.md` document per-stack preflight tools, outside-git closure and full behaviour, baseline-filtered timeout output and the exit-2 `skipped <reason>` line; the write set covers everything `install.sh` writes, and `hooks.md` qualifies "never edits an existing file" with the `.gitignore` append.
- Docs say `baseline.sh --force` is for the user to run, qualify the strict profile per harness, and note the TypeScript 7 limit (pin `typescript@5` for dependency-cruiser and knip 5) and both missing-runner messages.
- Every script passes `shellcheck -S warning -x`, with a stated reason on each remaining `shellcheck disable`; no behaviour change.

### Fixed

- `detect.sh` reads `.sln` and `.slnx` project lists, so a solution plus an unlisted `.csproj` is a monorepo.
- A doubled unit prefix in skip notices (`ratchet: ratchet:`) is stripped to `ratchet:`.
- `diff-guard.sh` no longer flags a newly added `design/baseline/counts.txt` as a rise from 0.
- The TypeScript adapter names the missing package-manager runner (`npx`, `pnpm`, `yarn` or `bunx`) instead of blaming node.
- The Python adapter strips the leading `./` from flake8 paths so they match baseline keys.
- The README now has usage walkthroughs under `## Use it`: set up gates, adopt in an existing repo, fix a failing gate, turn an escaped defect into a rule.

## [0.1.0] - 2026-12-16

### Added

- Stack and hosting detection: `scripts/detect.sh --write` reports .NET, Python and TypeScript, hosting target, greenfield or brownfield and monorepo, and writes `design/profile.json`. Java, Go and other stacks are listed as `unsupported` and never gated. `scripts/preflight.sh` prints one `missing: <tool> (<hint>)` line per missing tool.
- The design gate: `scripts/gate --scope file|closure|full` auto-fixes, then checks, and prints nothing when clean. Failures print at most 20 `path:line rule message` lines and a final `rerun:` line, exit 2. Missing tools, timeouts and no git exit 1 under `git|none`; under editor hooks they print one `software-design: skipped ...` notice and exit 0.
- Diff-guard, run inside the closure and full gates: flags removed assertions, added `.skip` and `.only` markers, and a growing baseline.
- Baseline and ratchet for brownfield repos: `scripts/baseline.sh` records existing violations once (`--hotspots` previews the worst files, `--force` re-records), baselined violations stay quiet, and `gate --scope full` fails on any new violation and lowers the baseline when violations are fixed.
- Stack adapters for .NET, Python (ruff, pyright) and TypeScript (Biome, or ESLint and Prettier when the repo already uses them), with architecture, dead-code and test checks and starter configs.
- Hooks for four surfaces: Claude Code, Cursor, GitHub Copilot and lefthook (git). A Cursor caller is deduplicated under the Claude hook.
- `lean` and `strict` profiles: lean runs a closure gate when the agent stops plus a full gate on pre-push; strict adds a post-edit file gate (auto-fix only under Cursor) and a pre-commit file gate.
- `scripts/install.sh` (`--dry-run`, `--profile`, `--stack`, `--hooks`) writes hook configs, stack configs and CI workflows only where absent, prints `merge: <path>` with a snippet for files that already exist, and refuses a skill folder outside the target repo unless `--allow-absolute` is given.
- Review checklist for critical surfaces and new bounded contexts, ADR template, and reference pages for architecture styles, invariants, hooks and each stack.
- Post-mortems and a replay harness: `scripts/postmortem.sh <slug> --artifact <path>` turns an escaped defect into a replay task under `design/replay/` and refuses a prose-only fix.
