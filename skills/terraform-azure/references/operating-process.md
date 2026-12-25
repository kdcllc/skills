# Terraform Azure operating process

Human operators and the `/terraform-azure` skill share this contract. Later tasks, skills, and agents must not invent a second layout, require Azure Developer CLI, skip ask-at-create-time questions, or assemble a resource name outside the naming module.

**Layout freeze:** [ai-conventions.md](ai-conventions.md) · **Naming:** [naming.md](naming.md) · **Resource group layout:** [resource-group-layout.md](resource-group-layout.md)

## Workstation tools

| Tool | Required | Notes |
| --- | --- | --- |
| **Azure CLI (`az`)** | Yes | Only Azure command-line this toolkit requires. Authenticate with `az login`; select subscription with `az account set`. |
| **Terraform 1.15.x** | Yes | CI pins the same line. Match library provider bounds (`azurerm` `>= 5.0.0, < 6.0.0`). |
| **Git** | Yes | Version control for modules, stacks, and pipelines. |
| **bash** or **PowerShell 7** | Yes | Run bootstrap scripts and local validation. |
| **`gh`** | Optional | GitHub Actions workflows and OIDC setup. |
| **`az devops`** | Optional | Azure DevOps pipelines and service connections. |
| **GitLab CLI (`glab`)** | Optional | GitLab CI when that host is used. |

**Azure CLI (`az`) only.** Do **not** use Azure Developer CLI (`azd`) for bootstrap, provisioning, pipelines, skills, or developer setup. `azd` must not appear as a dependency, example command, or menu item.

## `/terraform-azure` menu

The skill exposes eight entry points. Each follows this document and the validation ladder below.

| Menu item | Delivers | Primary path |
| --- | --- | --- |
| **Naming convention (intake)** | The client's convention as data, once per repository, plus the module that renders every name | `modules/naming/` |
| **New module (interface)** | Reusable library module | `modules/<name>/` |
| **New stack (class)** | One root module per domain | `resources/<domain>/` |
| **New pipeline** | CI for fmt / validate / plan / apply | Azure DevOps, GitHub Actions, or GitLab CI templates |
| **Bootstrap state storage** | One-shot out-of-band state RG + storage + container | Checked-in `az` / PowerShell scripts (not Terraform-managed) |
| **Create Azure connections** | Service connections / OIDC for CI | Host-specific (`az devops`, `gh`, GitLab variables) |
| **Upgrade existing modules** | Bounded azurerm 5.x pins, current schema, optional naming adoption | Hand-off to `terraform-azure-upgrade` |
| **New stamp (solution)** | Every domain stack of one solution blueprint, written through the stack flow from a manifest; one instance per repository | `stamps/<name>/stamp.json` → `resources/<domain>/` |

The naming intake is a **prerequisite** for modules and stacks: neither is scaffolded until `modules/naming/convention.json` exists. Skills and agents may run menu flows through **tier 2 (plan)** only. They never run `terraform apply` or `terraform destroy`.

## Interface vs class

| Term | Meaning | Location |
| --- | --- | --- |
| **Interface (module)** | Reusable Terraform module for one primary Azure resource type; receives its `name` | `modules/<name>/` |
| **Class (stack)** | Root module owning **one domain**, consuming library modules via relative `source`, shared across environments; renders every name through `module "naming"` | `resources/<domain>/` |
| **Naming module** | Library module with no resources; turns the client convention plus the stack's four naming inputs into every name and state key | `modules/naming/` |

### Interface files (`modules/<name>/`)

Every library module includes:

- `main.tf` — resource definitions, `name = var.name`
- `variables.tf` — inputs (`name` with the type's validation, `location`, `resource_group_name` where scoped, …)
- `output.tf` or `outputs.tf` — IDs and names for composition
- `providers.tf` — bounded `required_providers` (not `provider.tf`)

Library modules do **not** declare a backend and do **not** assemble names.

### Class files (domain stack)

Every stack includes at minimum:

- `main.tf` — `module "naming"` first, then `module` blocks with relative `source`, **for one domain only**
- `data.tf` — azurerm `data` lookups of other domains, named through `module.naming` (omit when `upstream_domains` is empty)
- `variables.tf` — stack inputs including **`location`**
- `providers.tf` — root `provider "azurerm"` with explicit `resource_provider_registrations`
- `backend.tf` — empty `backend "azurerm" {}` (pipeline or CLI injects settings)
- `envs/<env>.tfvars` — one tfvars file per environment, all in a single `envs/` folder

## Stack layout (canonical path)

**One domain per stack.** A stack that provisions a resource group *and* a VNet *and* a key vault is a defect — split it. Map requested resources onto the domain catalog in [ai-conventions.md](ai-conventions.md) before writing files.

In the default **`per-type`** resource group layout the domain's own resource group belongs to that domain's stack — it is the domain's container, not a second domain, and the stack stays single-domain. In the **`single`** layout the tier-1 `resource-group` stack owns the one RG and the others read it. See [resource-group-layout.md](resource-group-layout.md).

Terraform is written **once per domain** and shared by every environment; only tfvars vary:

```
resources/<domain>/
  main.tf            # module "naming", then modules for THIS domain only
  data.tf            # lookups of other domains (omit when there is no upstream)
  variables.tf
  providers.tf
  backend.tf
  stack-decision.md
  envs/
    dev.tfvars
    prod.tfvars
```

Working directory is `resources/<domain>/` for every environment:

```bash
cd resources/networking
terraform plan -var-file=envs/dev.tfvars
```

**Optional region segment** (opt-in — affects the **tfvars filename only**):

```
resources/<domain>/envs/<env>.<region>.tfvars
```

**Rejected:** `resources/environments/<env>/<resource>/` (superseded), flat `resources/<resource>/` with no domain meaning, `infra/resources/`, and any layout that duplicates `.tf` per environment.

### Cross-stack references

A stack reads another domain through an azurerm `data` block only. Names are rendered by the same naming module the upstream stack used, because `var.resource` (the workload) is identical across a workload's domain stacks and the convention is one file:

```hcl
data "azurerm_log_analytics_workspace" "this" {
  name                = module.naming.names.log_analytics_workspace
  resource_group_name = module.naming.resource_group["observability"]
}
```

`module.naming.resource_group["observability"]` is the observability domain's own RG in `per-type` and the workload RG in `single`; the data block is identical in both layouts. The `single` layout additionally reads the workload RG itself:

```hcl
data "azurerm_resource_group" "this" {
  name = module.naming.names.resource_group
}
```

**Forbidden:** `terraform_remote_state`, cross-stack module outputs, upstream IDs hardcoded in tfvars, names typed as strings. If azurerm publishes no data source for a type, its dependents belong in the **same** stack as that resource.

### Relative module `source` (frozen)

Every stack sits at `resources/<domain>/`, so the depth never varies — `envs/` holds tfvars, not `.tf`:

```hcl
module "naming" {
  source = "../../modules/naming"

  organization_name = var.organization_name
  resource          = var.resource
  environment       = var.environment
  location          = var.location
}

module "virtual_network" {
  source = "../../modules/virtual_network"

  name                = module.naming.names.virtual_network
  location            = var.location
  resource_group_name = module.resource_group.resource_group.name # single: data.azurerm_resource_group.this.name
  tags                = var.tags
}
```

## Naming convention intake (before any module or stack)

Run **once per consumer repository**. The operator supplies the client's naming standard or three to five real resource names; the agent infers token order, separator, case, environment and region tokens and abbreviation deviations, confirms them, previews every type with the longest expected tokens, resolves every violation explicitly, and writes:

| File | Content |
| --- | --- |
| `modules/naming/convention.json` | the convention as data |
| `modules/naming/naming-decision.md` | source, examples with token splits, decisions, violations reviewed, preview |
| `modules/naming/tests/convention.tftest.hcl` | the client's examples as `terraform test` assertions |
| `modules/naming/{main,variables,outputs,providers}.tf`, `rules.json`, `README.md` | copied verbatim from the skill |

A convention is **closed** once it exists: changing it renames live resources. Additive changes only (new environment, region, domain row, abbreviation, per-type override), with `revision` bumped. Procedure and schema: [naming.md](naming.md).

## Ask at create time

When creating a **new stack (class)**, the operator or `/terraform-azure` skill **must ask** before writing files:

1. **Domains** — which Azure resources are in scope, so each maps to exactly one domain-catalog row (and therefore one stack).
2. **Environments** — e.g. `dev`, `test`, `prod` (one `envs/<env>.tfvars` file each). Each must be present in `convention.json` `environments`.
3. **Azure region (location)** — e.g. `eastus`, `westeurope`. Must be present in `convention.json` `regions` when the convention uses the region token.
4. **Subscription** — current `az account show` subscription, or another subscription/tenant ID the stack will target.
5. **Region in tfvars filename** — `envs/<env>.<region>.tfvars` or not. Region in resource names and state keys is decided by the convention, not per stack.
6. **Resource group layout** — the convention's default, or a per-workload override (`per-type`: one RG per domain owned by that domain's stack; `single`: one RG for the workload owned by the tier-1 `resource-group` stack). Chosen once per workload and identical in every stack of that workload. Details: [resource-group-layout.md](resource-group-layout.md).

**location is always** a stack variable (`variables.tf`) and **is always** passed into the naming module and every resource module, even when region appears nowhere in a name. Modules never infer region from path alone.

Record answers in **`stack-decision.md`** inside each domain stack (see below).

## Stamps (solution blueprints)

A **stamp** is a named, revisioned composition of domain stacks for one workload, kept as data in `stamps/<name>/stamp.json`: which domains, which library modules in each, which lower tiers each reads. Menu 7 asks the create-time questions above **once** for the whole solution, validates the manifest against the convention's `domains`, creates missing modules, then writes each stack through the stack flow in tier order — the manifest is Rule 0 written down, never a substitute for the stack rules. **One stamp instance per repository** (`stamp-decision.md` at the root records it); existing stacks are reported, never rewritten. The pack's catalog of stamps ships empty; a repository composes its own until an engagement contributes one. Contract: [stamps.md](stamps.md).

## Naming and state keys

Every name comes from `module "naming"`:

| Need | Expression |
| --- | --- |
| this stack's resource group | `module.naming.resource_group["<this domain>"]` |
| a resource | `module.naming.names.<type>` |
| several resources of one type | `qualifiers = { subnet = ["app", "data"] }` → `module.naming.qualified.subnet["app"]` |
| an upstream resource in `data.tf` | the same expressions |
| this stack's state key | `module.naming.state_keys["<this domain>"]` |

`{resource}` is the **workload** and is identical across every domain stack for that workload. The domain lives in the folder, the state key and — in `per-type` — the resource group's qualifier, never in another resource name. Under the pack default convention that gives `kv-acme-webapp-dev` inside `rg-acme-webapp-kv-dev`; under a client convention, whatever the intake recorded. Nothing is truncated; a name the convention cannot fit is a `violations` entry to resolve in the convention.

Default remote state blob key shape (`state_key` in the convention):

```
tfstate.{resource}.{domain}.{environment}
```

Example: `tfstate.webapp.networking.dev`. A convention with `region` in `state_key.order` appends it: `tfstate.webapp.networking.dev.eus`.

One state file per domain per environment. The working directory is shared across environments; the injected backend key is what separates them.

## Root provider: `resource_provider_registrations`

Domain-stack `provider "azurerm"` **must** set `resource_provider_registrations` explicitly. On azurerm 5.x, provider registration no longer happens implicitly.

- **Templates / first-time stacks:** default to `"legacy"` so a non-expert first `plan` behaves like azurerm 4.x.
- **Production / pre-registered subscriptions:** use `"none"` when a platform team has already registered required resource providers.

**Forbidden:** `skip_provider_registration` (removed in azurerm 5.x).

```hcl
provider "azurerm" {
  features {}

  resource_provider_registrations = "legacy" # or "none" when RPs are pre-registered
}
```

## Stack decision record

Each domain stack includes **`stack-decision.md`** in its working directory. Required keys (YAML front matter or equivalent structured block):

| Key | Description |
| --- | --- |
| `domain` | Exactly one domain-catalog row (`networking`, `key-vaults`, …). Two domains means the stack needs splitting. |
| `resource` | Workload token used in resource names (`webapp`) |
| `environments` | List of environments with a file in `envs/` |
| `region` | Azure region slug if used in the tfvars path or by the convention; empty if not |
| `location` | Azure location string always used as stack variable |
| `subscription_id` | Target subscription GUID — use placeholder `00000000-0000-0000-0000-000000000000`, not a real secret |
| `naming_convention` | Path of the repository's convention file: `modules/naming/convention.json` |
| `naming_revision` | The convention `revision` the names below were rendered with |
| `region_in_path` | `true` / `false` — `envs/<env>.<region>.tfvars` filename |
| `resource_group_layout` | `per-type` (default) or `single`. Identical in every stack of the workload. A record without this key is a v2.0.0 record and means `single`. |
| `resource_group_name` | The resource group this stack **owns** (`per-type`) or **reads** (`single`), as rendered by `module.naming.resource_group["<domain>"]` |
| `working_directory` | Repo-relative stack root, e.g. `resources/networking` |
| `tfvars` | Map of environment to tfvars path, e.g. `dev: envs/dev.tfvars` (relative to `working_directory`) |
| `state_keys` | Map of environment to blob key as rendered by `module.naming.state_keys["<domain>"]` |
| `module_sources` | Relative paths consumed, e.g. `../../modules/naming`, `../../modules/virtual_network` |
| `upstream_domains` | Lower-tier domains read through `data.tf`; each needs a matching `data` block |

Records written before the naming module carry `region_in_name` and `region_in_key`; leave them in place — they describe what the convention now records — and add `naming_convention` and `naming_revision` when the stack is next touched.

Do **not** store storage account keys, SAS tokens, or client secrets in this file.

Example:

```yaml
---
domain: networking
resource: webapp
environments: [dev, prod]
region: eastus
location: eastus
subscription_id: "00000000-0000-0000-0000-000000000000"
naming_convention: modules/naming/convention.json
naming_revision: 1
region_in_path: false
resource_group_layout: per-type
resource_group_name: rg-acme-webapp-net-dev
working_directory: resources/networking
tfvars:
  dev: envs/dev.tfvars
  prod: envs/prod.tfvars
state_keys:
  dev: tfstate.webapp.networking.dev
  prod: tfstate.webapp.networking.prod
module_sources:
  - ../../modules/naming
  - ../../modules/resource_group
  - ../../modules/virtual_network
upstream_domains: []
---
# Stack decision record — human-readable notes optional below.
```

## Validation ladder

Run checks in order. Stop on first failure.

| Tier | Who | Commands / scope |
| --- | --- | --- |
| **1 — Offline** | Humans, skills, CI | `terraform fmt -check`, `terraform init -backend=false`, `terraform validate`, `terraform test` where tests exist (`modules/naming` always has them). Optional static scan (TFLint / Trivy / Checkov). No Azure credentials required. |
| **2 — Plan** | Humans, skills, CI | `terraform init` with injected backend config, then `terraform plan`. Requires authenticated Azure access. A naming `check` warning in the plan means the convention cannot fit a type — stop and report. |
| **3 — Apply** | Humans or gated CI only | `terraform apply` behind manual approval. **Skills and unattended agents never apply or destroy.** |

Portable skills and `/terraform-azure` stop at tier 2.

### Library check (consumer modules)

In the consumer repository, run tier 1 on each module or stack you just authored (`terraform fmt -check`, `terraform init -backend=false`, `terraform validate`; plus `terraform test` in `modules/naming`). No Azure credentials, `az`, or `azd` are involved. Include this check in tier 1 before tier 2.

## Backend (reminder)

Stacks use an empty backend block; pipelines inject storage settings at init:

```hcl
terraform {
  backend "azurerm" {}
}
```

Bootstrap the state storage account **out of band** with Azure CLI (`az`) — see **Bootstrap state storage** menu item. Never commit real account names, keys, or populated backend-config files.

## Quick checklist

1. Pick a menu item (naming, module, stack, pipeline, bootstrap, connections, upgrade, stamp).
2. Naming intake first: `modules/naming/convention.json`, `naming-decision.md`, `tests/convention.tftest.hcl`. Closed once it exists.
3. For stacks: map every requested resource onto the **domain catalog** first — one stack per domain, never a mega-stack.
4. Ask domains, environments, location, subscription, region-in-path and layout; write `stack-decision.md` per domain.
5. A **stamp** (menu 7) answers 3 and 4 once for a whole solution from `stamps/<name>/stamp.json`, then still writes every stack through the stack flow — one stamp instance per repository, existing stacks never rewritten.
6. Use canonical path `resources/<domain>/` with `.tf` written once and one `envs/<env>.tfvars` per environment; `module "naming"` first in `main.tf`.
7. Set `source = "../../modules/<name>"`.
8. Read other domains with azurerm `data` blocks only, named through `module.naming` — no `terraform_remote_state`, no cross-stack module outputs.
9. Declare `location` on the stack and pass it into the naming module and every resource module.
10. State key is `module.naming.state_keys["<domain>"]` (`tfstate.{resource}.{domain}.{environment}` by default).
11. Set `resource_provider_registrations` on root `provider "azurerm"`.
12. Run tier 1, then tier 2 — lower tiers before higher; leave tier 3 to humans or approved CI.
