# Changelog

All notable changes to the `ollama-local-setup` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `ollama-local-setup/vX.Y.Z`.

## [Unreleased]

## [0.1.2] - 2026-12-17

### Fixed

- The README now has usage walkthroughs: full setup, free disk space, fix `Error: EOF`, bootstrap a project.

## [0.1.1] - 2026-12-11

### Fixed

- Documented the `CLAUDE_CODE_AUTO_MODE_SERVER=0` workaround for Claude Code on local models printing "auto mode unavailable" messages inside a running turn when the auto-mode safety classifier times out: a Known issues section in `SKILL.md` and a troubleshooting entry with `.claude/settings.local.json` and VS Code `claudeCode.environmentVariables` snippets ([#25](https://github.com/kdcllc/skills/issues/25)).

## [0.1.0] - 2026-12-01

### Added

- Initial version: hardware detection (NVIDIA GPU, VRAM, RAM, hybrid graphics, Ollama runner health, disk), a data-driven model plan (`assets/model-tiers.tsv`) covering coding agents and chat, a systemd drop-in writer that refuses to restart during a pull, a resumable model installer that clears stale `-partial` files, an installed-model audit, an ordered `doctor.sh`, and a Claude Code + agent-kit project bootstrap rendered from `assets/project-template/`.
