# Changelog

All notable changes to the `skill-versioning` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `skill-versioning/vX.Y.Z`.

## [Unreleased]

## [0.1.5] - 2026-12-17

### Fixed

- The README's Use it walkthroughs no longer cite internal SKILL.md step names.

## [0.1.4] - 2026-12-17

### Fixed

- The README now has usage walkthroughs: record a change, check status, release a skill.

## [0.1.3] - 2026-11-13

### Fixed

- Install steps were hard to find. The new `README.md` in the skill folder shows what the skill does, how to install it (skills.sh, GitHub CLI, Claude Code and Copilot CLI plugins, pinned releases), example prompts, and requirements. The skill's behavior is unchanged.

## [0.1.2] - 2026-11-12

### Fixed

- A skill whose version was raised and recorded in its changelog but not yet tagged now shows `release prepared (tag <name>/vX.Y.Z pending)` in the status script's `NEXT` column instead of the misleading `record changes under Unreleased`.

## [0.1.1] - 2026-10-27

### Fixed

- The `description` no longer contains angle brackets (`<name>` is now `{name}`), so claude.ai syncs it without stripping text.

## [0.1.0] - 2026-10-09

### Added

- Workflow for recording each skill change under `## [Unreleased]` in that skill's `CHANGELOG.md`.
- Workflow for picking the MAJOR, MINOR, or PATCH bump and cutting a per-skill release tagged `<name>/vX.Y.Z`, using `scripts/release-skill.sh` when the repo has one.
- `scripts/skill-status.sh`, a read-only report of each skill's version, latest tag, pending changes, and next step.
- `references/changelog-and-release.md` with entry-writing guidance, adopting versioning for an existing skill, and manual release steps.
