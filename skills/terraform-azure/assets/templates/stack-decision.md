---
domain: networking
resource: webapp
environments:
  - dev
  - prod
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
  - ../../modules/subnet
upstream_domains: []
stamp: null                     # manifest name when menu 7 wrote this stack, else null
stamp_revision: null
---
# Stack decision record

One record per **domain stack**. `domain` must be a row from the domain catalog in
[ai-conventions.md](../../references/ai-conventions.md); a record listing two domains means the
stack needs splitting.

`naming_convention` points at the repository's one convention file and `naming_revision`
records which revision the names below were rendered with. Whether region appears in
resource names or state keys is a property of that convention, not of this stack —
`resource_group_name` and `state_keys` are the rendered results
(`module.naming.resource_group["<domain>"]`, `module.naming.state_keys["<domain>"]`), never
typed by hand. `region_in_path` alone stays a stack choice: it only affects the tfvars
filename (`envs/<env>.<region>.tfvars`).

`resource_group_layout` is `per-type` (default — this stack owns `resource_group_name`) or
`single` (the tier-1 `resource-group` stack owns it and this stack reads it). It is chosen once
per workload and must be identical in every stack of that workload. See
[resource-group-layout.md](../../references/resource-group-layout.md). In the `single` layout the
example above would drop `../../modules/resource_group`, set `resource_group_name` to
`rg-acme-webapp-dev`, and list `- resource-group` under `upstream_domains`.

`upstream_domains` lists the lower-tier domains this stack reads through `data.tf`.
Every entry must correspond to an azurerm `data` block — never `terraform_remote_state`,
never a cross-stack module output, never a hardcoded ID in tfvars.

`stamp` / `stamp_revision` name the `stamps/<name>/stamp.json` manifest and revision that
produced this stack through menu 7 (see [stamps.md](../../references/stamps.md)). Both are
`null` for a stack created directly through menu 2; a record without the keys predates
stamps and means the same. Menu 7 reads these to tell created stacks from existing ones and
never rewrites either.

Human-readable notes about subscription choice and pipeline wiring go below.
Do not store storage account keys, SAS tokens, or client secrets in this file.
