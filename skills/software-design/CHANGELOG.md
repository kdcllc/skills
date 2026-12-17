# Changelog

All notable changes to the `software-design` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `software-design/vX.Y.Z`.

## [Unreleased]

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
