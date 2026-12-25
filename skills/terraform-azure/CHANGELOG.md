# Changelog

All notable changes to the `terraform-azure` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `terraform-azure/vX.Y.Z`.

Before re-adding with a new tag, read the target version's entry, especially its **Upgrade notes**.

## [Unreleased]

## [2.0.2] - 2026-12-17

### Fixed

- The README's Use it walkthroughs no longer cite internal SKILL.md step names.

## [2.0.1] - 2026-12-17

### Fixed

- The README now has usage walkthroughs under `## Use it`: naming convention, state bootstrap, stamp list.

## [2.0.0] - 2026-12-16

### Added

- Menu 0, naming convention intake. Paste the client's written standard or three to five real resource names; the agent infers token order, separator, case, environment and region tokens and abbreviations, previews every resource type, resolves each Azure-rule violation with you, and writes `modules/naming/`. Menus 1, 2 and 7 refuse to start without it. Contract: `references/naming.md`.
- The naming module ships as tested Terraform under `assets/templates/naming/`: `rules.json` (Azure name rules for 104 resource types), `convention.json` (the client's convention), and `terraform test` files. Names are normalised to each type's character set and never truncated; violations surface as an output and a plan warning.
- Menu 7, new stamp. A stamp is a solution blueprint kept as data in `stamps/<name>/stamp.json`: which domains, which modules in each, which lower tiers each reads. `scripts/stamp.py` validates and renders it, then the stack flow runs per domain in tier order. One stamp instance per repository; existing stacks are reported, never rewritten. Contract: `references/stamps.md`. The stamp catalog ships empty.
- Menu 6, upgrade existing modules, now appears in the menu as a hand-off to `terraform-azure-upgrade`.
- Templates `naming-decision.md` and `stamp-decision.md`.

### Changed

- **Breaking:** library modules take a validated `name` input and never build one. The module templates drop `organization_name`, `resource`, `environment` and `name_segment`.
- **Breaking:** stacks instantiate `module "naming"` first and pass every name from it. `data.tf` reads upstream resource groups through `module.naming.resource_group["<domain>"]`, and `local.upstream_rg` is gone.
- `stack-decision.md` gains `naming_convention`, `naming_revision` and the optional `stamp` / `stamp_revision` keys, and drops `region_in_name` and `region_in_key` (the convention decides those). Create-time question 5 is now only "region in the tfvars filename?".
- The operative domain catalog is `domains` in `convention.json`; the tables in the references are the defaults.

### Upgrade notes

- Nothing is renamed by taking this version. The pack default convention renders exactly the earlier names (`rg-acme-webapp-dev`, `rg-acme-webapp-kv-dev`, `stacmewebappdev`, `tfstate.webapp.networking.dev`).
- New repositories start with menu 0.
- Existing repositories adopt the naming module only when they choose to: run menu 0 with the pack default and live names as examples, ask `terraform-azure-upgrade` for the naming adoption step module by module, and require a no-change plan for each stack.
- Never edit a live repository's `convention.json` in a way that changes rendered names, and never change `rules.json` to fit a client. Use `abbreviations`, `types` and `ignore_violations` instead.
- Ported from kdcllc/azure-terraform-skills v3.0.0 and v3.1.0.

## [1.0.2] - 2026-11-13

### Fixed

- Install steps were hard to find. The new `README.md` in the skill folder shows what the skill does, how to install it (skills.sh, GitHub CLI, Claude Code and Copilot CLI plugins, pinned releases), example prompts, and requirements. The skill's behavior is unchanged.

## [1.0.1] - 2026-11-12

### Fixed

- The maintainer release section of `references/using-the-pack.md` now describes the bump-in-pull-request and tag-on-merge flow.

## [1.0.0] - 2026-10-09

### Added

- Imported from [kdcllc/azure-terraform-skills v2.1.0](https://github.com/kdcllc/azure-terraform-skills/tree/v2.1.0). Behaviour is unchanged from that release; earlier history is in its [CHANGELOG](https://github.com/kdcllc/azure-terraform-skills/blob/v2.1.0/CHANGELOG.md).
- Operator guide and end-to-end walkthroughs ship with the skill: [references/using-the-pack.md](references/using-the-pack.md) and [references/deep-dive.md](references/deep-dive.md).

### Changed

- Module and stack templates moved from `templates/` to `assets/templates/`.

### Upgrade notes

- Install from the new repository: `npx skills add kdcllc/skills --skill terraform-azure`. Pin with `#terraform-azure/v1.0.0`.
- If you pinned `kdcllc/azure-terraform-skills#v2.1.0`, the content is the same; only the repository, the template path, and the version number changed.
