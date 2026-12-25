# AI conventions freeze

One-page layout and naming rules for agents and skills. Later skills must not re-export contradictions of these rules.

Companions: [operating-process.md](operating-process.md), [naming.md](naming.md) and [resource-group-layout.md](resource-group-layout.md). Module file templates live in this skill's `assets/templates/module/` folder; the naming module in `assets/templates/naming/`.

## Stacks: one domain per stack

**A stack owns exactly one domain.** Never author a single stack that provisions a resource group *and* a virtual network *and* a key vault *and* a container registry. That mega-stack shape is the most common failure of this pack — it couples unrelated lifecycles into one state file and one blast radius.

Terraform is written **once per domain** and reused across environments; only tfvars vary:

```
resources/<domain>/
  main.tf            # module "naming" first, then module blocks for THIS domain only
  data.tf            # lookups of resources owned by OTHER domains
  variables.tf
  providers.tf
  backend.tf
  stack-decision.md
  envs/
    dev.tfvars       # one file per environment
    prod.tfvars
```

Working directory is `resources/<domain>/`. Terraform runs there for every environment; `-var-file` and the injected backend key select the environment.

```bash
cd resources/networking
terraform plan -var-file=envs/dev.tfvars
```

**Rejected layouts:** `resources/environments/<env>/<resource>/` (superseded), flat `resources/<resource>/` with no domain meaning, `infra/resources/`, and any layout that duplicates `.tf` per environment.

## Domain catalog

Map every requested Azure resource onto exactly one domain folder before writing files. Tier is dependency order — a stack may read from lower tiers, never from equal or higher.

| Tier | Domain folder | `rg_segment` | Typical Azure resources |
| --- | --- | --- | --- |
| 1 | `resource-group` | — (`single` layout only) | `azurerm_resource_group` |
| 2 | `networking` | `net` | virtual network, subnets, NSGs, private DNS zones, private endpoints |
| 2 | `identity` | `id` | user-assigned managed identities, role assignments |
| 2 | `observability` | `obs` | Log Analytics workspace, Application Insights |
| 3 | `key-vaults` | `kv` | key vault, key vault secrets |
| 3 | `container-registry` | `acr` | container registry |
| 3 | `storage` | `st` | storage accounts, blob containers |
| 3 | `databases` | `db` | SQL, PostgreSQL, Cosmos DB |
| 4 | `container-apps` | `aca` | Container Apps environment, container apps |
| 4 | `app-services` | `app` | service plans, web apps, function apps |

The repository's operative copy of this table is `domains` in `modules/naming/convention.json`, which is what makes a per-type resource group name reconstructible from any stack. Operators may add rows there, and a new row must carry an `rg_segment`. Agents may **not** invent a folder name when a catalog row already covers the resource, and may not merge two rows into one stack.

A **stamp** (menu 7, [stamps.md](stamps.md)) is a named composition of catalog rows for one workload — which domains, which modules in each, which lower tiers each reads — kept as data in `stamps/<name>/stamp.json`. It adds no rule of its own: every stack it yields is written by the stack flow and obeys this page, and a repository holds **one** stamp instance because the layout has no workload segment.

## Resource group layout

Two layouts, chosen **once per workload** and identical in every stack of that workload:

| Layout | Resource group | Owner |
| --- | --- | --- |
| **`per-type`** (default) | One RG per domain — `module.naming.resource_group["key-vaults"]` (`rg-acme-webapp-kv-dev` under the pack default convention) | The domain's own stack, via `module "resource_group"`. No `resource-group` stack exists. |
| **`single`** | One RG for the whole workload — `module.naming.names.resource_group` (`rg-acme-webapp-dev`) | The tier-1 `resource-group` stack; every other stack reads it with `data "azurerm_resource_group" "this"`. |

The convention sets the default (`resource_group_layout` in `convention.json`); a workload overrides it through the naming module's input. A stack that creates its own resource group in `per-type` is still **one domain per stack** — the RG is that domain's container, not a second domain. Record the effective choice as `resource_group_layout` in `stack-decision.md`; a record without the key means `single`.

Full rules, HCL for both layouts, and the migration stance: [resource-group-layout.md](resource-group-layout.md).

## Cross-stack references: data blocks only

A stack reads another domain's resources with an **azurerm `data` block**, never with module outputs, never with `terraform_remote_state`, never with a hardcoded ID pasted into tfvars.

Every stack instantiates `module "naming"` with the same four inputs, so a downstream stack renders an upstream name **exactly as the upstream stack did** — no extra inputs, no state coupling, no name typed as a string:

```hcl
# resources/key-vaults/data.tf — correct in both resource group layouts
data "azurerm_log_analytics_workspace" "this" {
  name                = module.naming.names.log_analytics_workspace
  resource_group_name = module.naming.resource_group["observability"]
}
```

`module.naming.resource_group["<domain>"]` is the upstream domain's own RG in `per-type` and the workload RG in `single`, so `data.tf` needs no layout-specific branches.

**No exceptions.** If azurerm publishes no data source for a resource type, its dependents belong in the **same stack** as that resource — do not reach for `terraform_remote_state` to work around the gap.

Stack `outputs.tf` is optional and for humans and pipeline logs only. It is never a cross-stack contract.

## Module library

Reusable modules stay under `modules/<snake_name>/` with `main.tf`, `variables.tf`, `output.tf` or `outputs.tf`, and **`providers.tf`**.

| Rule | Standard | Rejected alias |
| --- | --- | --- |
| Provider versions file | `providers.tf` | `provider.tf` |
| Resource name | required `name` input, validated against the type's rule | assembled inside the module |

**This library standard is `providers.tf` only.** Do not create `provider.tf`. `modules/naming` is the one module with no provider and no resources; every other module pins azurerm.

### Module source depth (frozen — one row)

Every stack sits at `resources/<domain>/`, so the depth never varies:

```hcl
source = "../../modules/<name>"
```

## Resource naming

**Names are data, rendered by one module.** The client's convention lives in `modules/naming/convention.json`, written once by the naming intake (`terraform-azure` menu 0). Every stack instantiates `module "naming"` and takes every resource name, resource group name and state key from its outputs. Library modules take `name` and never build one. No file in a consumer repository assembles a name by string interpolation.

The pack **default** convention is the pattern this pack has always produced — token order `abbr, org, workload, qualifier, env`, hyphen-separated, lowercase:

| Output | Default convention renders |
| --- | --- |
| `module.naming.names.key_vault` | `kv-acme-webapp-dev` |
| `module.naming.names.storage_account` | `stacmewebappdev` (separators stripped where Azure forbids them) |
| `module.naming.resource_group["key-vaults"]` (per-type) | `rg-acme-webapp-kv-dev` |
| `module.naming.names.resource_group` (single) | `rg-acme-webapp-dev` |
| `module.naming.qualified.subnet["app"]` | `snet-acme-webapp-app-dev` |
| `module.naming.state_keys["networking"]` | `tfstate.webapp.networking.dev` |

A client convention may reorder tokens, change separators and case, map environments and regions to short tokens, override abbreviations, add instance numbers, a deterministic unique hash, or client-specific tokens. Those are properties of the convention, recorded once, not per-stack choices.

Invariants that hold under **every** convention:

- `var.resource` is the **workload** (`webapp`) and stays identical across every domain stack for that workload. The domain enters a name only as the resource group's qualifier in `per-type`.
- Names are normalised to Azure's character set per type but **never** truncated. A name the convention cannot fit is a `violations` entry and a plan warning, resolved in the convention — not by shortening the rendered string.
- A convention is closed once resources exist under it. Changing it renames resources; skills never do that.

Full contract, token vocabulary, schema and intake: [naming.md](naming.md).

**Superseded (do not use):** `"rg-${var.organization_name}-${var.resource}-${var.environment}"` and every other interpolated name; `name_segment`; `local.upstream_rg`; `kv-${environment}-${resource}`.

## State keys

One state file per stack per environment, rendered by the naming module (`module.naming.state_keys["<domain>"]`) from the convention's `state_key` shape. Default:

```
tfstate.{resource}.{domain}.{environment}
```

Example: `tfstate.webapp.networking.dev`. A convention that puts `region` in `state_key.order` appends it. Copy the rendered keys into `stack-decision.md`; pipelines inject them at init.

## Backend (stacks)

`backend.tf` uses an empty block; the pipeline injects storage settings. No secrets or hardcoded account names in repo code:

```hcl
terraform {
  backend "azurerm" {}
}
```

## Create-time options

Before any module or stack: `modules/naming/convention.json` must exist (menu 0). When adding a **new stack**, ask before creating files: which domains are in scope; environments (each present in the convention); Azure region (`location`, present in the convention's `regions` when the region token is used); subscription; whether region appears in the tfvars **filename**; and the **resource group layout** (convention default or a per-workload override). Region in names and state keys is the convention's decision. **`location` is always** a stack variable and is always passed into the naming module and every resource module.

Full menu, tooling, region rules, provider registration, and `stack-decision.md` keys: [operating-process.md](operating-process.md).

## Quick checklist for agents

1. `modules/naming/convention.json` exists — otherwise run menu 0 before anything else.
2. Map requested resources onto the **domain catalog** — one stack per domain, never a mega-stack.
3. New stack → `resources/<domain>/` with `.tf` once and one `envs/<env>.tfvars` per environment; `module "naming"` first in `main.tf`.
4. Cross-domain reads → azurerm `data` blocks only, named through `module.naming`; no `terraform_remote_state`, no cross-stack module outputs.
5. Module source → `../../modules/<name>`.
6. Provider file → `providers.tf`, never `provider.tf`.
7. Names → outputs of `module.naming`, never interpolated; library modules take `name`; `resource` = workload.
8. State key → `module.naming.state_keys["<domain>"]`.
9. Backend → empty `backend "azurerm" {}`.
10. Resource group layout → convention default unless the operator overrides per workload; the same layout in every stack of the workload, recorded as `resource_group_layout`.
11. Stamp → `stamps/<name>/stamp.json` validated first, then menu 2 per domain in tier order; one stamp instance per repository; existing stacks reported, never rewritten.
