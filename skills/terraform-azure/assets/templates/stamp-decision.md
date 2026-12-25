---
stamp: example-web
stamp_file: stamps/example-web/stamp.json
stamp_source: repository          # pack-catalog | repository
stamp_revision: 1
schema_version: 1
date: 2026-01-01
workload: webapp                  # var.resource — identical in every stack
environments: [dev, prod]
location: eastus
subscription_id: "00000000-0000-0000-0000-000000000000"
region_in_path: false
resource_group_layout: per-type   # effective layout, identical in every stack of the workload
naming_convention: modules/naming/convention.json
naming_revision: 1
stacks:                           # every manifest domain, plus anything under resources/ the manifest does not list
  networking:    { tier: 2, status: created }
  observability: { tier: 2, status: existing, drift: [] }
  key-vaults:    { tier: 3, status: created }
  storage:       { tier: 3, status: outside }   # under resources/, not in the manifest; left alone
modules_created: [virtual_network, subnet]
modules_reused: [key_vault, log_analytics_workspace]
---
# Stamp decision record

One record per repository, at the repository root, written by `terraform-azure`
menu 7. A repository holds **one** stamp instance: the layout `resources/<domain>/`
has no workload segment, so a second workload is a second repository.

`stamp_file` is the manifest this tree was built from — a copy of a pack catalog
entry (`stamp_source: pack-catalog`) or one composed for this client
(`repository`). `stamp_revision` is the manifest revision at the time; when the
manifest changes, bump its `revision`, run menu 7 again (it only adds what is
missing) and update this record.

`stacks` lists what menu 7 found and did, per domain:

- `created` — written in this run through menu 2, with `stamp` / `stamp_revision`
  in its `stack-decision.md`.
- `existing` — was already under `resources/` and was **not rewritten**; `drift`
  lists the differences between its `stack-decision.md` (`module_sources`,
  `upstream_domains`) and the manifest, empty when it matches.
- `outside` — under `resources/` but not in the manifest; reported and left alone.

The answers given once (`workload`, `environments`, `location`, `subscription_id`,
`region_in_path`, `resource_group_layout`) are the same values recorded in every
created stack's `stack-decision.md`; the naming keys mirror those records.

Human-readable notes (why this stamp, what was declined, follow-ups) go below.
Do not store storage account keys, SAS tokens, or client secrets in this file.
