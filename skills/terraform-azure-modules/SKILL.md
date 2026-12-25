---
name: terraform-azure-modules
description: >-
  Creates or updates a reusable Azure Terraform module under modules/{name}/
  using azurerm and providers.tf, taking its resource name from the shared
  modules/naming module instead of building one. Use when asked to create
  module folders, author or change an Azure Terraform module, add name
  validation, or wrap an azurerm resource as a library module.
license: MIT
metadata:
  version: "2.0.2"
---

# Terraform Azure modules

Playbook for **one reusable module** under `modules/<snake_name>/` in the **consumer** repository. This skill does **not** author environment stacks, CI pipelines, or live Azure changes, and it does **not** author `modules/naming/` — that is `terraform-azure` menu 0.

## Read on demand

Load these only when needed (do not paste them into this playbook):

- [reference.md](references/reference.md) — Azure resource-type table (abbreviations, scopes, length and character rules generated from the naming module's `rules.json`), file templates.
- [../terraform-azure/references/naming.md](../terraform-azure/references/naming.md) — the naming contract: what the stack renders, what the module receives.
- [../terraform-azure/references/ai-conventions.md](../terraform-azure/references/ai-conventions.md) — layout freeze (`providers.tf`, env-stack paths).
- [../terraform-azure/assets/templates/module/](../terraform-azure/assets/templates/module/) — copy these templates into the consumer module folder.

Domain stacks (`resources/<domain>/`) are a different workflow — use the sibling `terraform-azure` skill (menu 2). That skill decomposes a request into one stack per domain; this one never authors stacks.

## When to use

- Create a new library module for an Azure resource type that is not already under `modules/`.
- Update an existing library module in place (do **not** duplicate it).
- Add or correct the `name` input and its validation on a module.

Do **not** use this skill to bulk-rewrite a consumer's `modules/` tree, and do not use it to convert pre-naming-module modules in bulk — that is the opt-in step in `terraform-azure-upgrade`.

## Tools (by role)

Name documentation tools by **role**, never by host-specific IDs:

- **Query current azurerm provider docs** for the resource schema, arguments, and current provider behavior.
- **Search Microsoft Learn** for Azure naming limits and service constraints when `rules.json` lacks the type.

If those roles are unavailable, use the HashiCorp Registry azurerm docs and Microsoft Learn in the browser. Do not invent editor-specific tool names.

## Steps

### 1. Reuse first

List `modules/` in the consumer repo. If a sibling already covers the resource, **update that module**. Never re-implement a resource that already has a module.

**Composition scope:** a module may consume another module with a relative `source` only when both belong to the **same domain** (see the domain catalog in [../terraform-azure/references/ai-conventions.md](../terraform-azure/references/ai-conventions.md)). Never build a module that spans domains so a stack can call one block — that recreates the mega-stack this pack forbids. Across domains, the consuming **stack** uses an azurerm `data` block instead. Library modules do **not** call `modules/naming` themselves; the stack does, once.

### 2. Name the folder

Create `modules/<snake_name>/` using snake_case (`key_vault`, `resource_group`). One primary Azure resource type per module. Prefer the type key used in `modules/naming/rules.json` so `module.naming.names.<key>` reads naturally.

### 3. Files

Copy from [../terraform-azure/assets/templates/module/](../terraform-azure/assets/templates/module/) and match siblings in the consumer repo. Required files:

| File | Role |
| --- | --- |
| `main.tf` | Resource definitions; `name = var.name` |
| `variables.tf` | Inputs — `name` first, with validation |
| `output.tf` **or** `outputs.tf` | Outputs — match siblings; expose the name |
| `providers.tf` | Terraform + provider versions (**never** `provider.tf`) |

Reusable modules do **not** need `backend.tf`. That file belongs to domain stacks.

Templates also live in [reference.md](references/reference.md).

### 4. Research the resource

Before writing HCL:

1. Query current azurerm provider docs for the resource type.
2. Read the type's row in [reference.md](references/reference.md) (or `modules/naming/rules.json`) for its length and character rule. If the type is missing, search Microsoft Learn for its rule and report that `rules.json` needs the entry.

Prefer **azurerm**. Use **azapi** only when azurerm cannot represent the resource; add a comment on the `azapi` block explaining why.

### 5. Naming

**The module receives its name; it never builds one.**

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

```hcl
resource "azurerm_key_vault" "this" {
  name = var.name
  # ...
}
```

The validation copies `min_length`, `max_length` and `regex` for the type from `rules.json`, so a wrong name fails at tier 1 inside the module that would create it. The stack passes `name = module.naming.names.key_vault` (or `module.naming.qualified.<type>["<q>"]`, or `module.naming.resource_group["<domain>"]` for resource groups).

**Forbidden:** any string interpolation that assembles a name (`"kv-${var.organization_name}-..."`, `join("-", [...])`, `name_segment`), and `organization_name` / `resource` / `environment` inputs used for naming. A module that still needs the environment for sizing declares it as a plain input and documents why.

**Resource-group module:** takes `name` like every other module. Stacks pass `module.naming.resource_group["<domain>"]`, which is the domain's RG in `per-type` and the workload RG in `single` — the module has no layout logic.

### 6. Providers

Pin:

```hcl
azurerm = {
  source  = "hashicorp/azurerm"
  version = ">= 5.0.0, < 6.0.0"
}

required_version = ">= 1.9.0, < 2.0.0"
```

Match that constraint unless the target repository already uses a stricter floor inside 5.x. Include `provider "azurerm" { features {} }` in `providers.tf`. Do **not** set `resource_provider_registrations` on library modules.

### 7. Variables, outputs, secrets

- Parameterize configurable values. Do **not** hardcode secrets, subscription IDs, tenant IDs, or access keys.
- Mark secret inputs `sensitive = true`.
- Prefer Microsoft abbreviations as output names (`kv`, `rg`, `ca`) when siblings do; otherwise match the sibling's output style.
- Place `source` first in any `module` block that composes another library module.
- Expose the resource **name** as an output, not just the ID. Same-domain wiring reads it; other domains look the resource up by name in `data` blocks using the naming module.

### 8. Format and validate (never apply)

From `modules/<snake_name>/`:

```bash
terraform fmt
terraform init -backend=false && terraform validate
```

Stop there. **Never apply** and never destroy. Do not mutate live Azure from this skill.

## Checklist

- [ ] Folder is `modules/<snake_name>/` with `main.tf`, `variables.tf`, `output.tf` or `outputs.tf`, and `providers.tf`
- [ ] `variable "name"` is required and carries the type's rule from `rules.json`; `main.tf` uses `name = var.name`
- [ ] No name is assembled inside the module; no `name_segment`; no naming inputs
- [ ] Provider is azurerm (or azapi with a why-comment); version `>= 5.0.0, < 6.0.0`
- [ ] No hardcoded secrets, subscription IDs, or access keys
- [ ] `terraform fmt` and `terraform init -backend=false && terraform validate` succeeded in the module dir
