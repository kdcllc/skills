# Changelog

All notable changes to the `terraform-azure-upgrade` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `terraform-azure-upgrade/vX.Y.Z`.

Before re-adding with a new tag, read the target version's entry, especially its **Upgrade notes**.

## [Unreleased]

## [1.1.2] - 2026-12-17

### Fixed

- The README's Use it walkthroughs no longer cite internal SKILL.md step names.

## [1.1.1] - 2026-12-17

### Fixed

- The README now has usage walkthroughs under `## Use it`: azurerm 5.x upgrade, provider registration, naming adoption.

## [1.1.0] - 2026-12-16

### Added

- Step 2b, naming adoption, runs only when you ask for it. It converts a module that builds its own name to take a validated `name` input and updates the stacks that call it. It needs the live convention captured by `terraform-azure` menu 0 and requires a no-change plan per stack.

## [1.0.1] - 2026-11-13

### Fixed

- Install steps were hard to find. The new `README.md` in the skill folder shows what the skill does, how to install it (skills.sh, GitHub CLI, Claude Code and Copilot CLI plugins, pinned releases), example prompts, and requirements. The skill's behavior is unchanged.

## [1.0.0] - 2026-10-09

### Added

- Imported from [kdcllc/azure-terraform-skills v2.1.0](https://github.com/kdcllc/azure-terraform-skills/tree/v2.1.0). Behaviour is unchanged from that release; earlier history is in its [CHANGELOG](https://github.com/kdcllc/azure-terraform-skills/blob/v2.1.0/CHANGELOG.md).

### Changed

- `reference.md` moved to `references/reference.md`.

### Upgrade notes

- Install from the new repository: `npx skills add kdcllc/skills --skill terraform-azure-upgrade`. Pin with `#terraform-azure-upgrade/v1.0.0`.
