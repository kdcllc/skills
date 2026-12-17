# terraform-azure-upgrade

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/terraform-azure-upgrade)

Upgrades existing Azure Terraform library modules, and optionally stacks, to the current bounded azurerm 5.x schema and the pack's Terraform version pins. Use it when `terraform validate` fails after an azurerm major bump, when `providers.tf` has unbounded or old constraints, or when you need to migrate `skip_provider_registration`.

## Install

```bash
npx skills add kdcllc/skills --skill terraform-azure-upgrade
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Install the four Azure Terraform skills together:

```bash
npx skills add kdcllc/skills --skill terraform-azure terraform-azure-modules terraform-azure-pipelines terraform-azure-upgrade
```

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills terraform-azure-upgrade` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#terraform-azure-upgrade/vX.Y.Z --skill terraform-azure-upgrade` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (Azure bundle) | `/plugin install kdcllc-azure@kdcllc` (the four Azure Terraform skills plus azure-rbac-least-privilege) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

The agent inventories `modules/`, shows you the list, and upgrades one module at a time. It only touches the modules you name (or all of them, if you say so after seeing the inventory). It checks argument names against the current HashiCorp azurerm docs and the 5.0 upgrade guide, then runs tier 1 validation.

On request it also converts modules written before the shared naming module to take a validated `name` input, and updates the stacks that call them. That pass is opt-in, needs the `terraform-azure` naming convention captured first, and requires a no-change plan per stack, so no resource is renamed.

Example prompts:

- "Upgrade the key_vault and storage_account modules to azurerm 5.x."
- "Fix the validate errors after bumping azurerm."
- "Replace skip_provider_registration in our stacks."
- "Convert the key_vault module to take its name from modules/naming."

Target pins: `azurerm` `>= 5.0.0, < 6.0.0`, Terraform `required_version` `>= 1.9.0, < 2.0.0`. The skill never removes the upper bound, and never runs `terraform apply`, `terraform destroy` or `azd`.

### Upgrade named modules to azurerm 5.x

**You say:** "Upgrade the key_vault and storage_account modules to azurerm 5.x."

**What the agent does:**

1. Lists `modules/` with each module's current `azurerm` and `required_version` constraints and shows you the list (SKILL.md, "1. Inventory").
2. For each agreed module, sets the pins to `>= 5.0.0, < 6.0.0` and `>= 1.9.0, < 2.0.0`, then checks every resource type against the current azurerm docs and the 5.0 upgrade guide and fixes renamed or removed arguments (SKILL.md, "2. One module at a time").
3. Runs `terraform fmt -check -diff <path>` and `terraform init -backend=false && terraform validate` per module, fixing the first validate error each time (SKILL.md, "4. Validate (tier 1 only)").
4. Reports old and new constraints, the arguments changed with the registry URL used, and any remaining validate errors (SKILL.md, "6. Report").

**What you get:** edited `providers.tf` and resource files in those two modules only. Apply stays a human step.

### Replace `skip_provider_registration` in stacks

**You say:** "Replace skip_provider_registration in our stacks."

**What the agent does:**

1. Includes the stacks under `resources/` you name and keeps the empty `backend "azurerm" {}` (SKILL.md, "3. Stacks (optional)").
2. Replaces `skip_provider_registration` with `resource_provider_registrations` on the root `provider "azurerm"`: `"legacy"` by default, `"none"` only when providers are pre-registered.
3. Validates each stack as in tier 1. If it finds a superseded `resources/environments/<env>/<resource>/` tree or a mega-stack, it reports that and stops (restructuring is `terraform-azure` menu 2).

**What you get:** stacks that set `resource_provider_registrations` and no `skip_provider_registration`.

### Convert a module to take its name from the naming module

**You say:** "Convert the key_vault module to take its name from modules/naming."

**What the agent does:**

1. Checks that `terraform-azure` menu 0 has already captured `modules/naming/convention.json`; if not, it stops and sends you there first (SKILL.md, "2b. Naming adoption (optional, operator-requested)").
2. Adds a required `name` variable with the type's `min_length`, `max_length` and `regex` from `modules/naming/rules.json`, and replaces the interpolated name with `name = var.name`.
3. In each stack that calls the module, passes `name = module.naming.names.<type>`.
4. Runs tier 1, then a plan per stack that must show no changes. A rename in the plan means the convention is wrong, so it stops and reports.

**What you get:** the converted module and stacks, reported separately from any schema changes.

## Requirements

- Terraform and Azure CLI as listed in `terraform-azure`
- Access to current azurerm provider docs

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/reference.md](references/reference.md) — common azurerm 5.x argument renames (examples; confirm against current docs)
