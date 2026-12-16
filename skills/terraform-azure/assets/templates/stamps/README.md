# `assets/templates/stamps/` — stamp catalog and manifest schema

A **stamp** is a solution blueprint: a named, revisioned composition of domain stacks for **one workload** — which domains, which library modules in each, which lower tiers each reads. It is menu 2's *Rule 0 — decompose before you write* captured as data, so a solution the practice has built before is scaffolded from a manifest instead of re-derived in an interview. Procedure and contract: [../../references/stamps.md](../../../references/stamps.md).

It is **not** the Azure Deployment Stamps pattern (a replicated scale unit). Nothing here indexes replicas.

## This folder

| Path | Owner | Purpose |
| --- | --- | --- |
| `<name>/stamp.json` | the skills pack | **The catalog.** One folder per stamp proven on an engagement. It ships **empty**: a manifest is added when a repository built from it has reached plan on every stack. |
| `tests/cases.json`, `tests/fixtures/*.json` | the skills pack | Fixtures that prove the validator. They are *not* catalog entries and are never copied to a consumer repository. |
| `README.md` | the skills pack | This schema. |

In a consumer repository the manifest lives at **`stamps/<name>/stamp.json`** — copied from the catalog, or composed there when no catalog entry fits. Editing the copy makes it a repository stamp; bump its `revision`. The record of the one instance is `stamp-decision.md` at the repository root ([../stamp-decision.md](../stamp-decision.md)).

## Schema (`schema_version: 1`)

| Key | Required | Meaning |
| --- | --- | --- |
| `schema_version` | yes | `1` |
| `stamp` | yes | Lowercase hyphenated name; must equal the folder name (`container-apps-web`) |
| `revision` | yes | Positive integer; bump on **any** change |
| `description` | yes | What solution this is. The first line is what `stamp.py list` prints |
| `resource_group_layout` | no | `null` (the convention decides; default), or `"per-type"` / `"single"` when the blueprint itself requires one |
| `stacks` | yes | Object keyed by **domain folder** (`resources/<domain>/`); one entry per stack |
| `stacks.<domain>.tier` | yes | Dependency tier, `>= 2`. For a pack catalog row it must equal the catalog tier |
| `stacks.<domain>.rg_segment` | only when the pack catalog has no row for the domain | Lowercase, 2–4 characters, unique across the catalog and the stamp. Lands in `convention.json` `domains` before any stack is written |
| `stacks.<domain>.modules[]` | yes | Library modules this stack instantiates, in order (see below) |
| `stacks.<domain>.upstream[]` | yes | Domains this stack reads through `data.tf`. Each must be a stack of this stamp of a **lower** tier. `[]` when it reads nothing |

Module entry:

| Key | Required | Meaning |
| --- | --- | --- |
| `module` | yes | `modules/<name>` folder in the consumer repository (lowercase, underscores). Never `naming` or `resource_group` — both are implied |
| `type` | no | The `rules.json` type key whose name this module receives. Defaults to `module`. **`"type": null`** marks a module whose resource has no Azure name (role assignments, diagnostic settings) |
| `qualifiers` | no | Several resources of this type in one stack: `["app", "data"]` → `module.naming.qualified.<type>["app"]`. Needs a named type |

Unknown keys anywhere are an error: a manifest carries **no** HCL, resource names, SKUs, tfvars values or inputs. Those are the stack templates' and the naming module's job.

## What is implied, and why it is not in the manifest

- **`module "naming"`** is the first block of every stack (menu 2). Listing it would let a manifest omit it.
- **The resource group** follows the layout: `per-type` puts `module "resource_group"` in every stack, `single` puts it in the tier-1 `resource-group` stack that every other stack reads. Listing either would let a manifest contradict the layout — so neither `resource_group` as a module nor `resource-group` as a stack is allowed.
- **Names** come from `module.naming.names.<type>` / `qualified.<type>[...]` / `resource_group["<domain>"]` — that is what `type` and `qualifiers` feed.

## Example

`tests/fixtures/valid-custom-domain.json` — a domain the catalog lacks, qualifiers, a differently named module folder, an unnamed module, a forced layout:

```json
{
  "schema_version": 1,
  "stamp": "fixture-custom-domain",
  "revision": 2,
  "description": "...",
  "resource_group_layout": "single",
  "stacks": {
    "networking":        { "tier": 2, "modules": [ { "module": "virtual_network" },
                                                    { "module": "subnet", "qualifiers": ["app", "data"] } ],
                           "upstream": [] },
    "identity":          { "tier": 2, "modules": [ { "module": "user_assigned_identity" } ], "upstream": [] },
    "app-configuration": { "tier": 3, "rg_segment": "cfg",
                           "modules": [ { "module": "appcs", "type": "app_configuration" },
                                        { "module": "role_assignment", "type": null } ],
                           "upstream": ["identity"] },
    "container-apps":    { "tier": 4, "modules": [ { "module": "container_app_environment" },
                                                    { "module": "container_app" } ],
                           "upstream": ["networking", "identity", "app-configuration"] }
  }
}
```

## Tooling

`../../scripts/stamp.py` (Python 3, standard library). It reads the pack domain catalog from `references/ai-conventions.md` and the type keys from `assets/templates/naming/rules.json`, both beside it in the skill.

```bash
python3 <skill>/scripts/stamp.py list                                     # catalog entries; says so when empty
python3 <skill>/scripts/stamp.py validate stamps/<name>/stamp.json \
        --convention modules/naming/convention.json                        # schema, catalog, upstream tiers, domains rows
python3 <skill>/scripts/stamp.py render   stamps/<name>/stamp.json         # decomposition table + modules required
python3 <skill>/scripts/stamp.py self-test                                 # the fixtures in tests/
```

`validate` reports every problem at once. `--convention` adds the menu 7 gate: every stamp domain must have its `rg_segment` in the repository's `domains`.

### What the validator rejects

Unknown keys · `stamp` ≠ folder name · `tier < 2` · a catalog domain with a different tier or `rg_segment` · a non-catalog domain without `rg_segment`, or with one outside `[a-z0-9]{2,4}` or already taken · the `resource-group` stack · `naming` / `resource_group` as modules · a module listed twice (use `qualifiers`) · a `type` that is not a `rules.json` key · `qualifiers` on an unnamed module · `upstream` that is not a stack of the stamp, is the stack itself, or is of equal or higher tier.

## Contributing a catalog entry

From a repository that reached **plan** on every stack of the stamp: build the manifest from its `stack-decision.md` records (`module_sources` minus `naming` and `resource_group` → `modules`; `upstream_domains` → `upstream`), run `validate`, place it at `<name>/stamp.json` with `revision: 1`, and add an `### Added` line under `## [Unreleased]` in the changelog — a new catalog entry is a MINOR release. A manifest is data about a composition, so it needs no client detail: no names, no subscription, no SKUs.
