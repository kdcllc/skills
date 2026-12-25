# Naming: the convention intake and the naming module

Every client names Azure resources differently. This pack captures a client's convention **once**, as data, and renders **every** resource name, resource group name and state key from it through one library module. No stack, module, pipeline or document types a name by hand.

Companions: [ai-conventions.md](ai-conventions.md) (layout freeze), [operating-process.md](operating-process.md) (menu and decision records), [resource-group-layout.md](resource-group-layout.md). The module ships in this skill under [../assets/templates/naming/](../assets/templates/naming/) with its own [README](../assets/templates/naming/README.md).

## Why a naming module

| Gain | How |
| --- | --- |
| **One convention per client, captured once** | Menu 0 intake writes `modules/naming/convention.json`; every later menu reads it |
| **Cross-stack lookups need no state coupling** | Every stack instantiates the module with the same four inputs, so `data.tf` renders an upstream resource's name exactly as the upstream stack did — no `terraform_remote_state`, nothing passed between stacks |
| **One expression for both resource group layouts** | `module.naming.resource_group["observability"]` is the upstream domain's RG in `per-type` and the workload RG in `single` |
| **Azure character rules applied automatically** | A storage account or registry loses its separators with no per-type override; case is forced where Azure forces it |
| **Nothing is truncated silently** | Over-length or invalid names surface in `output.violations` and as a plan warning; the intake resolves them before anything is scaffolded |
| **Proven at tier 1 against real names** | The client's pasted example names become `terraform test` assertions in `tests/convention.tftest.hcl` — no credentials needed |
| **Deterministic global uniqueness** | The `unique` token is a hash any stack can recompute, replacing `random_string` and its state |
| **State keys and RG names from the same source** | `module.naming.state_keys[domain]` and `module.naming.resource_group[domain]` feed `stack-decision.md` and pipelines |
| **Library modules get simpler** | They take `name`; they no longer need `organization_name`, `resource`, `environment` or `name_segment` |
| **Portable data** | `convention.json` and `rules.json` are plain JSON, readable by scripts, pipelines and documentation tooling |

## Files in the consumer repository

```
modules/naming/
  main.tf                     # rendering engine — copied verbatim from the skill
  variables.tf                # copied verbatim
  outputs.tf                  # copied verbatim
  providers.tf                # required_version only; no provider, no resources
  rules.json                  # Azure constraints per type — pack-owned, copied verbatim
  convention.json             # THIS CLIENT — written by the intake
  naming-decision.md          # THIS CLIENT — human-readable record of the intake
  README.md                   # module usage
  tests/
    convention.tftest.hcl     # THIS CLIENT — asserts the client's example names
```

`tests/engine.tftest.hcl` and `tests/fixtures/` exercise the engine in the pack's own CI and are **not** copied.

## Token vocabulary

A name is an ordered list of tokens joined by a separator. Empty tokens drop out, so one `order` serves resource groups with a domain segment and resources without one.

| Token | Value | Source |
| --- | --- | --- |
| `abbr` | resource-type abbreviation (`rg`, `kv`, `st`) | `rules.json`, overridable per client in `abbreviations`, per type in `types.<key>.abbr` |
| `org` | client / organization | `var.organization_name` |
| `workload` | the workload (`webapp`) — identical in every stack of the workload | `var.resource` |
| `env` | environment token (`dev`, `d`, `prd`) | `var.environment` mapped through `environments`; unknown = error |
| `region` | region token (`eus`, `weu`) | `var.location` mapped through `regions`; unknown = error only when a token order uses `region` |
| `instance` | zero-padded number (`001`) | `var.instance` padded to `instance.width` |
| `qualifier` | distinguishes several resources of one type (`app`, `data`) and carries the **domain segment** for per-type resource groups | `var.qualifiers` / `domains` |
| `unique` | deterministic hash for globally-scoped types (`scope: "all"` extends to every type) | md5 of org, workload, environment, location, `unique_suffix.seed` |
| any other | client-specific static token (business unit, cost centre, subscription code) | `extra_tokens` default in the convention, overridable per stack |

The domain never appears in a resource name except as the resource group's qualifier in the `per-type` layout — `rg-acme-webapp-kv-dev` holds `kv-acme-webapp-dev`.

## `convention.json`

```json
{
  "schema_version": 1,
  "client": "acme",
  "revision": 1,
  "description": "free text",
  "order": ["abbr", "org", "workload", "qualifier", "env"],
  "separator": "-",
  "case": "lower",
  "environments": { "dev": "dev", "test": "test", "prod": "prod" },
  "regions": { "eastus": "eus", "westeurope": "weu" },
  "instance": { "width": 3 },
  "unique_suffix": { "length": 4, "seed": "", "scope": "global" },
  "extra_tokens": {},
  "abbreviations": { "resource_group": "rsg" },
  "types": { "key_vault": { "order": ["abbr", "workload", "env"], "separator": "-", "abbr": "kvt" } },
  "ignore_violations": ["key_vault_managed_hsm"],
  "resource_group_layout": "per-type",
  "domains": { "resource-group": "", "networking": "net", "key-vaults": "kv" },
  "state_key": { "prefix": "tfstate", "order": ["workload", "domain", "env"], "separator": "." }
}
```

| Key | Required | Meaning |
| --- | --- | --- |
| `schema_version` | yes | `1` |
| `client`, `revision`, `description` | yes | Identification. Bump `revision` on every change and mirror it in `stack-decision.md` (`naming_revision`) |
| `order` | yes | Default token order for every type |
| `separator` | no (`-`) | Default separator |
| `case` | no (`lower`) | `lower`, `upper` or `none`; Azure-forced lowercase wins |
| `environments` | yes | environment → `env` token, for **every** environment the repository will ever deploy |
| `regions` | when `region` is used | location → `region` token |
| `instance.width` | no (`3`) | zero padding; `1` disables padding |
| `unique_suffix` | no | `length` (default 4), `seed` (rotates every global name), `scope` (`global` or `all`) |
| `extra_tokens` | no | default values of client-specific tokens |
| `abbreviations` | no | type key → abbreviation, replacing the CAF default |
| `types` | no | type key → `{ order, separator, abbr }` partial override |
| `ignore_violations` | no | type keys the client will never create with this convention; suppressed from the warning, still listed in `ignored_violations` |
| `resource_group_layout` | no (`per-type`) | default layout; a stack may override per **workload** |
| `domains` | yes | domain folder → `rg_segment`. This **is** the domain catalog for the repository; a new domain row is added here first |
| `state_key` | no | `prefix`, `order` (tokens plus `domain`), `separator` |

Type keys are the keys of `rules.json` (`resource_group`, `key_vault`, `storage_account`, `virtual_network`, `subnet`, `container_app`, …). Unknown keys in `abbreviations`, `types`, `ignore_violations` or `qualifiers` are reported; unknown tokens in any `order` are an error.

## `rules.json`

Pack-owned. One entry per type key: `abbr` (CAF default), `azure_type`, `scope` (`global`, `resource-group`, `parent`, `subscription`, `region`), `min_length`, `max_length`, `allowed` (character class the engine strips to), `lowercase`, `regex` (RE2-safe validation), optional `note` where the Learn rules page had no row and a conservative rule was used. Source: Microsoft Learn *Naming rules and restrictions for Azure resources* and the Cloud Adoption Framework abbreviation list.

Never edit `rules.json` to fit a client — that is what `abbreviations` and `types` are for. A missing type is a pack change: add the entry with its Learn-verified rule, or add it locally with the same shape and say so in `naming-decision.md`.

## Module interface

Inputs: `organization_name`, `resource`, `environment`, `location` (the four every stack declares), plus `instance` (1), `qualifiers` (`{}`), `extra_tokens` (`{}`), `resource_group_layout` (`null` = convention). Outputs: `names`, `qualified`, `resource_group`, `state_keys`, `tokens`, `abbreviations`, `violations`, `ignored_violations`, `resource_group_layout`. Full tables: [module README](../assets/templates/naming/README.md).

### In a stack

```hcl
module "naming" {
  source = "../../modules/naming"

  organization_name = var.organization_name
  resource          = var.resource
  environment       = var.environment
  location          = var.location
  qualifiers        = { subnet = ["app", "data"] }
}

module "resource_group" {
  source   = "../../modules/resource_group"
  name     = module.naming.resource_group["key-vaults"] # own domain
  location = var.location
}

module "key_vault" {
  source              = "../../modules/key_vault"
  name                = module.naming.names.key_vault
  resource_group_name = module.resource_group.resource_group.name
  location            = var.location
}
```

```hcl
# data.tf — upstream domain, both layouts
data "azurerm_log_analytics_workspace" "this" {
  name                = module.naming.names.log_analytics_workspace
  resource_group_name = module.naming.resource_group["observability"]
}
```

`stack-decision.md` records `resource_group_name` and `state_keys` as rendered (`terraform plan` in the stack shows them under `module.naming`, or run the module alone with `-var` values).

### In a library module

Library modules **never** build names. They declare `name` as a required input with a `validation` block carrying the type's rule from `rules.json`, and use `var.name`. They no longer take `organization_name`, `resource`, `environment` or `name_segment`. See [../assets/templates/module/](../assets/templates/module/).

## Menu 0 — the intake

Run **once per consumer repository**, before menu 1 or 2. If `modules/naming/convention.json` exists, the intake is closed: a changed convention renames live resources, which Terraform executes as destroy-and-create. Offer **additive** edits only (a new environment, region, domain row, abbreviation or per-type override) and bump `revision`.

Ask the questions below, wait for answers, and do not write files until the preview is confirmed.

### 1. Source of truth

Ask which applies: the client has a **written naming standard** (paste or link it), the client has **existing resources** to match (paste names), or there is **no standard** (propose the pack default or CAF and confirm).

### 2. Collect real names

Ask for **three to five real names** covering a resource group, a storage account, a key vault, a virtual network and one unusual resource, each labelled with what it is and which environment/region it lives in. Real names beat descriptions: clients rarely state their convention as a token list, but they can paste examples.

### 3. Infer, show, confirm

From the examples, infer and present as a table: token order, separator, case, environment tokens (`prod` → `p`?), region presence and tokens, instance numbers, abbreviation deviations from CAF (`rsg` for resource group), types that drop separators, any static token (business unit, cost centre). Write each example next to the inferred token split: `rg-acme-webapp-dev` → `abbr=rg org=acme workload=webapp env=dev`. Ask the operator to confirm or correct every row. Examples that the inferred convention cannot reproduce are a wrong inference, not an exception.

### 4. Fill the gaps

Ask only what the examples did not settle:

| Question | Convention key | Default |
| --- | --- | --- |
| Environments and their tokens | `environments` | `dev`, `test`, `prod` as themselves |
| Region in names? Which locations, which tokens? | `order` contains `region`; `regions` | no region; shipped short-code table |
| Abbreviations: CAF defaults or the client's list? | `abbreviations` | CAF |
| Resource group layout and domain segments | `resource_group_layout`, `domains` | `per-type`; catalog segments |
| Instance numbers? Padding? | `order` contains `instance`; `instance.width` | none; `3` |
| Hash suffix on globally unique names? | `order` contains `unique`; `unique_suffix` | none; 4 |
| Client-specific tokens? | `extra_tokens`, `order` | none |
| State key shape | `state_key` | `tfstate.{workload}.{domain}.{env}` |
| Upper case anywhere? | `case` | `lower` |

### 5. Preview and resolve violations

Copy the module (step 6 files) into `modules/naming/`, write the draft `convention.json`, then render every type with the **longest** tokens the repository will use (longest environment token, longest region token, longest planned workload):

```bash
cd modules/naming && terraform init -backend=false
terraform plan -var organization_name=<org> -var resource=<longest workload> -var environment=<env> -var location=<location>
```

Show the operator the names for the domain-catalog types plus anything they asked about, and every entry of `violations`. Resolve each one explicitly — shorten a token, add a per-type `order`, change an abbreviation, or add the type to `ignore_violations` because the client will never create it — and record the decision in `naming-decision.md` under `violations_reviewed`. Never leave a violation for a type the client will use, and never truncate.

### 6. Write the files

| File | From |
| --- | --- |
| `modules/naming/main.tf`, `variables.tf`, `outputs.tf`, `providers.tf`, `rules.json`, `README.md` | copied **verbatim** from [../assets/templates/naming/](../assets/templates/naming/) |
| `modules/naming/convention.json` | the confirmed convention |
| `modules/naming/naming-decision.md` | [../assets/templates/naming-decision.md](../assets/templates/naming-decision.md): source, examples with token splits, decisions, violations reviewed, preview table |
| `modules/naming/tests/convention.tftest.hcl` | [../assets/templates/naming/tests/convention.tftest.hcl](../assets/templates/naming/tests/convention.tftest.hcl) with the expected values replaced by the client's examples (one `assert` per example; variables per example's environment and location) |

Do not copy `tests/engine.tftest.hcl` or `tests/fixtures/`.

### 7. Validate (tier 1)

```bash
cd modules/naming
terraform fmt -check -recursive && terraform init -backend=false && terraform validate && terraform test
```

`terraform test` fails when an example does not reproduce or when `violations` is non-empty (a failed `check` fails a test run). Fix the convention, not the test.

## Existing repositories (built before the naming module)

The pack default convention **is** the previous canonical pattern: `rg-acme-webapp-dev`, `rg-acme-webapp-kv-dev`, `stacmewebappdev`, `tfstate.webapp.networking.dev`. Adopting the module in a repository built to that pattern changes no name:

1. Run menu 0 with the pack default as the source and the repository's live names as examples.
2. Convert library modules one at a time with `terraform-azure-upgrade` (opt-in step): add `name`, remove the internal interpolation and the naming inputs.
3. Update each stack to instantiate `module "naming"` and pass names; replace `local.upstream_rg` in `data.tf`.
4. `terraform plan` per stack must show **no changes**. A rename in the plan means the convention or an example is wrong — stop.

A repository whose live names do **not** follow one convention cannot be brought under the module without renames. Record the real pattern in `convention.json` where one exists; for the rest, use per-type overrides where they fit and leave the workload on hand-written names with a note in `naming-decision.md`. Never rename live resources from a skill.
