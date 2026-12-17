# terraform-azure-modules

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/terraform-azure-modules)

Creates or updates one reusable Azure Terraform module under `modules/<name>/`, using azurerm and a `providers.tf` file. The module takes its resource name as a validated `name` input, rendered by the repository's shared `modules/naming` module, and never builds a name itself. Use it to author a new library module, change an existing one, or add name validation.

## Install

```bash
npx skills add kdcllc/skills --skill terraform-azure-modules
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Install the four Azure Terraform skills together:

```bash
npx skills add kdcllc/skills --skill terraform-azure terraform-azure-modules terraform-azure-pipelines terraform-azure-upgrade
```

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills terraform-azure-modules` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#terraform-azure-modules/vX.Y.Z --skill terraform-azure-modules` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (Azure bundle) | `/plugin install kdcllc-azure@kdcllc` (the four Azure Terraform skills plus azure-rbac-least-privilege) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask for a module in your consumer repository. The agent checks `modules/` first and updates an existing module instead of duplicating it. A new module gets its own snake_case folder with `main.tf`, `variables.tf`, `outputs.tf` (or `output.tf`, matching siblings) and `providers.tf`.

Example prompts:

- "Create a key_vault module for Azure."
- "Add name validation to the storage_account module."
- "Wrap azurerm_container_app as a library module."

This skill covers one module only. It does not write environment stacks, CI pipelines, or make live Azure changes; use `terraform-azure` for stacks.

### Create a new module

**You say:** "Create a key_vault module for Azure."

**What the agent does:**

1. Lists `modules/` in your repository; if a key vault module already exists it updates that one instead (SKILL.md, "1. Reuse first").
2. Creates `modules/key_vault/` in snake_case with `main.tf`, `variables.tf`, `outputs.tf` (or `output.tf`, matching siblings) and `providers.tf`, copied from the module templates in `terraform-azure` (SKILL.md, "2. Name the folder", "3. Files").
3. Looks up the current azurerm schema and the type's length and character rule in `references/reference.md` or `modules/naming/rules.json` (SKILL.md, "4. Research the resource").
4. Makes `name` a required, validated input and uses `name = var.name` in `main.tf`; pins azurerm `>= 5.0.0, < 6.0.0` (SKILL.md, "5. Naming", "6. Providers").
5. Runs `terraform fmt` and `terraform init -backend=false && terraform validate` in the module folder, and stops there (SKILL.md, "8. Format and validate (never apply)").

**What you get:** the four files under `modules/key_vault/`. The module never builds a name; the calling stack passes `name = module.naming.names.key_vault`.

### Add name validation to an existing module

**You say:** "Add name validation to the storage_account module."

**What the agent does:**

1. Updates `modules/storage_account/` in place rather than creating a copy (SKILL.md, "1. Reuse first").
2. Copies the type's `min_length`, `max_length` and `regex` from `modules/naming/rules.json` into the `name` variable's `validation` block (SKILL.md, "5. Naming").
3. Runs `terraform fmt` and `terraform init -backend=false && terraform validate` (SKILL.md, "8. Format and validate (never apply)").

**What you get:** a `name` variable shaped like this documented example for a key vault (SKILL.md, "5. Naming"); the numbers and regex come from the rule for your resource type:

```hcl
variable "name" {
  description = "Resource name, rendered by modules/naming in the calling stack."
  type        = string

  validation {
    condition     = length(var.name) >= 3 && length(var.name) <= 24 && can(regex("^[a-zA-Z](-?[a-zA-Z0-9])*$", var.name))
    error_message = "name must satisfy the Azure rule for Microsoft.KeyVault/vaults (3-24 characters, letters, digits and single hyphens, starting with a letter)."
  }
}
```

## Requirements

- The other three Azure Terraform skills, installed together; this one reads templates and conventions from `terraform-azure`
- Access to current azurerm provider docs and Microsoft Learn (the HashiCorp Registry and Microsoft Learn in a browser also work)

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/reference.md](references/reference.md) — Azure resource abbreviations, file templates, name character-set exceptions
