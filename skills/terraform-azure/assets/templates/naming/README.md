# `modules/naming`

The single source of every Azure resource name, resource group name and remote-state key in this repository. No resources, no provider — pure rendering from two data files:

| File | Owner | Purpose |
| --- | --- | --- |
| `convention.json` | **this client** (written by the naming intake, `terraform-azure` menu 0) | Token order, separator, case, environment and region tokens, abbreviation and per-type overrides, domain segments, resource group layout, state key shape |
| `rules.json` | the skills pack | Azure's constraints per resource type: default CAF abbreviation, length, character set, scope. Do not edit to fit a client — override abbreviations in `convention.json` |
| `naming-decision.md` | this client | Human-readable record of the intake: source examples, decisions, preview, reviewed violations |
| `tests/convention.tftest.hcl` | this client | Proves the convention against the client's own example names at tier 1 |

## Use in a stack

```hcl
module "naming" {
  source = "../../modules/naming"

  organization_name = var.organization_name
  resource          = var.resource
  environment       = var.environment
  location          = var.location

  qualifiers = { subnet = ["app", "data"] } # only when a stack owns several of one type
}

module "resource_group" {
  source   = "../../modules/resource_group"
  name     = module.naming.resource_group["networking"] # this stack's domain
  location = var.location
}

module "virtual_network" {
  source              = "../../modules/virtual_network"
  name                = module.naming.names.virtual_network
  resource_group_name = module.resource_group.resource_group.name
  location            = var.location
}

module "subnet_app" {
  source = "../../modules/subnet"
  name   = module.naming.qualified.subnet["app"]
  # ...
}
```

Cross-stack lookups in `data.tf` use the same outputs, so no name is ever typed by hand:

```hcl
data "azurerm_log_analytics_workspace" "this" {
  name                = module.naming.names.log_analytics_workspace
  resource_group_name = module.naming.resource_group["observability"] # correct in BOTH resource group layouts
}
```

## Inputs

| Input | Type | Default | Meaning |
| --- | --- | --- | --- |
| `organization_name` | string | — | `org` token |
| `resource` | string | — | `workload` token — identical in every stack of the workload |
| `environment` | string | — | mapped to `env` via `environments`; unknown values are an error |
| `location` | string | — | mapped to `region` via `regions`; enforced only when a token order uses `region` |
| `instance` | number | `1` | `instance` token, zero-padded to `instance.width` |
| `qualifiers` | map(set(string)) | `{}` | `{ subnet = ["app"] }` renders `qualified.subnet["app"]` |
| `extra_tokens` | map(string) | `{}` | values for client-specific tokens (business unit, cost centre, …) |
| `resource_group_layout` | string | `null` (convention) | `per-type` or `single`; override per **workload**, identically in every stack |
| `convention_file` | string | `convention.json` | tests only |

## Outputs

| Output | Shape | Example |
| --- | --- | --- |
| `names` | type → name | `names.key_vault` = `kv-acme-webapp-dev` |
| `qualified` | type → qualifier → name | `qualified.subnet["app"]` = `snet-acme-webapp-app-dev` |
| `resource_group` | domain → RG name for the effective layout | `resource_group["key-vaults"]` = `rg-acme-webapp-kv-dev` (per-type) or `rg-acme-webapp-dev` (single) |
| `state_keys` | domain → blob key | `state_keys["networking"]` = `tfstate.webapp.networking.dev` |
| `tokens` | resolved token values | `tokens.env`, `tokens.region`, `tokens.unique` |
| `abbreviations` | type → effective abbreviation | after convention overrides |
| `violations` | label → messages | names that break Azure rules (also a plan warning) |
| `ignored_violations` | label → messages | suppressed by `ignore_violations` |
| `resource_group_layout` | string | `per-type` / `single` |

Type keys are the keys of `rules.json` (`resource_group`, `key_vault`, `storage_account`, `virtual_network`, `subnet`, `container_app`, …). List them with `terraform output -json abbreviations` after a plan, or read `rules.json`.

## Rendering rules

1. Tokens are joined in the convention's `order` with its `separator`; empty tokens drop out (no double separators). Per-type `types.<key>.order` / `separator` / `abbr` override the defaults.
2. Case: the convention's `case` (`lower` default), except types Azure forces to lowercase.
3. Character set: characters the type does not allow are stripped — storage accounts and registries lose their separators with no per-type override.
4. Validation against `rules.json` (length, regex). **Nothing is truncated.** Problems land in `violations` and a plan warning. Fix the convention; do not accept a truncated name.
5. `unique` renders a deterministic hash (`unique_suffix.length` characters of md5 over org, workload, environment, location and `seed`) for globally-scoped types (`scope: "all"` extends it to every type). Any stack can recompute it — no `random_string`, no state coupling.

## Preview and test

```bash
cd modules/naming
terraform init -backend=false
terraform plan -var organization_name=acme -var resource=webapp -var environment=dev -var location=eastus   # prints every name
terraform test                                                                                               # asserts the client's examples
```

## Changing the convention

Names are identifiers; changing them recreates resources. Edit `convention.json` only for a repository with no applied workloads, or add per-type overrides that leave existing names untouched. Bump `revision` and update `naming-decision.md` and the test file every time.
