# Changelog

All notable changes to the `terraform-azure-modules` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `terraform-azure-modules/vX.Y.Z`.

Before re-adding with a new tag, read the target version's entry, especially its **Upgrade notes**.

## [Unreleased]

## [2.0.2] - 2026-12-17

### Fixed

- The README's Use it walkthroughs no longer cite internal SKILL.md step names.

## [2.0.1] - 2026-12-17

### Fixed

- The README now has usage walkthroughs under `## Use it`: new module, name validation.

## [2.0.0] - 2026-12-16

### Changed

- **Breaking:** a library module now declares `variable "name"` (required, validated with the type's rule from the naming module's `rules.json`) and writes `name = var.name`. It no longer takes `organization_name`, `resource` or `environment` to build a name; the calling stack passes `module.naming.names.<type>`.
- `references/reference.md` now has a resource-type table generated from `rules.json`: abbreviation, scope, length and character rules for 104 types.

### Upgrade notes

- Modules copied before this version still build their own names. Convert them with the opt-in naming adoption step in `terraform-azure-upgrade`.

## [1.0.2] - 2026-11-13

### Fixed

- Install steps were hard to find. The new `README.md` in the skill folder shows what the skill does, how to install it (skills.sh, GitHub CLI, Claude Code and Copilot CLI plugins, pinned releases), example prompts, and requirements. The skill's behavior is unchanged.

## [1.0.1] - 2026-10-27

### Fixed

- The `description` no longer contains angle brackets (`<name>` is now `{name}`), so claude.ai syncs it without stripping text.

## [1.0.0] - 2026-10-09

### Added

- Imported from [kdcllc/azure-terraform-skills v2.1.0](https://github.com/kdcllc/azure-terraform-skills/tree/v2.1.0). Behaviour is unchanged from that release; earlier history is in its [CHANGELOG](https://github.com/kdcllc/azure-terraform-skills/blob/v2.1.0/CHANGELOG.md).

### Changed

- `reference.md` moved to `references/reference.md`.

### Upgrade notes

- Install from the new repository: `npx skills add kdcllc/skills --skill terraform-azure-modules`. Pin with `#terraform-azure-modules/v1.0.0`.
