# Stamps — solution blueprints (menu 7)

A **stamp** is a named, revisioned composition of domain stacks for **one workload**: which domains, which library modules in each, which lower tiers each reads. It is Rule 0 of menu 2 (*decompose before you write*) captured as data, so a solution the practice has built before is scaffolded from a manifest instead of re-derived in an interview.

**Not the Deployment Stamps pattern.** Azure uses "stamp" for a replicated scale unit (stamp 01, 02, … each serving a slice of tenants or load). This pack does not: a stamp here is a blueprint, instantiated once. Nothing in it indexes replicas, and the naming `instance` token is unaffected.

## Contract

| Rule | Why |
| --- | --- |
| **One stamp instance per repository.** | `resources/<domain>/` has no workload segment, so a repository holds one workload; a second workload is a second repository. `stamp-decision.md` at the repository root records the one instance. |
| **A manifest holds no HCL, no names, no SKUs, no tfvars values.** | Stacks come from [assets/templates/stack/](../assets/templates/stack/) through menu 2; names come from `module "naming"`. A stamp that carried HCL would be a second stack template that drifts from the first. |
| **`naming` and `resource_group` are never listed.** | `module "naming"` is always first in every stack; the resource group is decided by the layout (`per-type`: a module in each stack; `single`: the tier-1 `resource-group` stack). Listing either would let a manifest contradict the layout. |
| **Every domain is a catalog row.** | Pack rows carry their tier and `rg_segment`; a domain the pack catalog lacks declares its `rg_segment` and lands in `convention.json` `domains` — an additive menu 0 edit — before any stack is written. |
| **A stack reads lower tiers only, and only domains in the stamp.** | Rule 2 of menu 2, enforced by the validator so the `data.tf` set is acyclic and complete within the workload. |
| **Existing stacks are never rewritten.** | Menu 7 adds what is missing and reports drift; it does not converge a live repository onto a manifest. Renames and moves are destroy-and-create. |

## Where manifests live

| Location | Owner | Purpose |
| --- | --- | --- |
| [assets/templates/stamps/`<name>`/stamp.json](../assets/templates/stamps/) | the skills pack | Catalog of compositions proven on an engagement. **Ships empty** until one is contributed — see [Contributing a catalog entry](#contributing-a-catalog-entry). |
| `stamps/<name>/stamp.json` (consumer repo) | the client | The stamp this repository was built from, copied from the catalog or composed here. Editing it makes a repository stamp; bump `revision`. |
| `stamp-decision.md` (consumer repo root) | the client | Which stamp and revision, the answers given once, and per domain what was created, found existing, or found outside the stamp. Template: [assets/templates/stamp-decision.md](../assets/templates/stamp-decision.md). |

Schema, rules and an example manifest: [assets/templates/stamps/README.md](../assets/templates/stamps/README.md).

## Tooling

`scripts/stamp.py` in this skill folder (Python 3, standard library only):

```bash
python3 <skill>/scripts/stamp.py list                                     # catalog entries; says so when empty
python3 <skill>/scripts/stamp.py validate stamps/<name>/stamp.json \
        --convention modules/naming/convention.json                        # schema + catalog + upstream tiers + domains rows
python3 <skill>/scripts/stamp.py render   stamps/<name>/stamp.json         # decomposition table + modules required
```

`validate` fails on any rule above and lists every problem at once; `render` prints the table the operator confirms in step 3 and the union of modules the stamp needs.

## Menu 7 procedure

### Gate

`modules/naming/convention.json` must exist (menu 0). If `stamp-decision.md` already exists at the repository root, the repository has its stamp instance: offer only to add stacks the manifest lists that are missing (step 3 onward), or an additive change to the repository stamp with `revision` bumped. Never a second stamp, never a different workload token.

### 1. Choose

- `stamp.py list`. If a catalog entry fits, copy `<name>/stamp.json` to `stamps/<name>/stamp.json` in the consumer repository.
- Otherwise **compose** one with the operator: list the resources, map each onto a catalog row exactly as menu 2 Rule 0 does, decide the modules per domain and the upstream reads, write `stamps/<name>/stamp.json` with `revision: 1`. A domain the catalog lacks gets a `tier` and an `rg_segment`. Validate before going on. This is the decomposition menu 2 would do anyway — the difference is that it is written down once and reused.

### 2. Ask once

The menu 2 create-time questions, once for the whole stamp: workload token (`resource`), environments, location, subscription, region in the tfvars filename, and the resource group layout (the manifest may fix it; otherwise the convention default or a per-workload override). Domains are answered by the manifest.

### 3. Reconcile

- `stamp.py render` — show the table; the operator confirms it.
- `stamp.py validate --convention modules/naming/convention.json` — a missing domain row is offered as an additive menu 0 edit (`domains`, `revision`, `naming-decision.md`); stop if declined.
- For each manifest domain that already has `resources/<domain>/`: compare its `stack-decision.md` `module_sources` and `upstream_domains` to the manifest, report every difference, mark it **existing** — it is never rewritten. Stacks under `resources/` that the manifest does not list are reported as **outside** the stamp and left alone.

### 4. Modules

For every `module` in the manifest with no `modules/<name>/`: menu 1, in the order `render` lists them. An unnamed module (`"type": null`) still follows menu 1; it simply has no `name` input.

### 5. Stacks

For each domain not marked existing, in tier order: menu 2 with the step 2 answers pre-filled. From the manifest: `qualifiers` go into `module "naming"`; `upstream` becomes the `data.tf` blocks (drop the template's other commented blocks); each listed module gets a `module` block whose `name` is `module.naming.names.<type>` or `module.naming.qualified.<type>["<q>"]`. Tier 1 on each stack before the next.

### 6. Record

- `stamp-decision.md` at the repository root from the template: stamp, revision, source, the step 2 answers, per domain `created` / `existing` / `outside`, modules created and reused.
- `stamp` and `stamp_revision` in every `stack-decision.md` written in step 5.

### 7. Validate and hand off

Tier 1 in every created stack; `stamp.py validate --convention` once more; then offer menu 3 with the list of created stacks — their `stack-decision.md` records carry what a pipeline needs.

## Must not

- Write a stack by any path other than menu 2 — the manifest is menu 2's input, not a replacement for it.
- Put HCL, resource names, SKUs, tfvars values, the naming module or the resource-group module into a manifest.
- Rewrite, move or delete an existing `resources/<domain>/` to match a manifest.
- Instantiate a second stamp in a repository, or change the workload token between stacks.
- Read a domain the stamp does not own, or one of equal or higher tier.
- Run `terraform apply` or `destroy` — tier 2 (plan) is the limit, as everywhere in this skill.

## Contributing a catalog entry

From a repository that reached plan on every stack of the stamp: build the manifest from its `stack-decision.md` records (`module_sources` minus `naming` and `resource_group` → `modules`; `upstream_domains` → `upstream`), run `validate`, place it at `assets/templates/stamps/<name>/stamp.json` with `revision: 1`, and add an `### Added` line under `## [Unreleased]` — a new catalog entry is a MINOR release. A manifest is data about a composition and needs no client detail.
