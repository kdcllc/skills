---
client: acme
convention_file: modules/naming/convention.json
schema_version: 1
revision: 1
date: 2026-01-01
source: pack-default            # pack-default | client-standard-document | inferred-from-examples
examples:                       # real names the client supplied; each becomes an assertion in tests/convention.tftest.hcl
  - name: rg-acme-webapp-dev
    type: resource_group
    tokens: { org: acme, workload: webapp, env: dev }
  - name: stacmewebappdev
    type: storage_account
    tokens: { org: acme, workload: webapp, env: dev }
decisions:
  order: [abbr, org, workload, qualifier, env]
  separator: "-"
  case: lower
  environments: { dev: dev, test: test, prod: prod }
  region_in_names: false
  regions_used: []
  instance: { used: false, width: 3 }
  unique_suffix: { used: false, length: 4, scope: global }
  extra_tokens: []
  abbreviation_overrides: {}
  type_overrides: {}
  resource_group_layout: per-type
  domains: { resource-group: "", networking: net, identity: id, observability: obs, key-vaults: kv, container-registry: acr, storage: st, databases: db, container-apps: aca, app-services: app }
  state_key: { prefix: tfstate, order: [workload, domain, env], separator: "." }
violations_reviewed:            # every entry in output.violations at intake time, and what was decided
  - type: key_vault_managed_hsm
    decision: ignore            # ignore (added to ignore_violations) | fixed (how)
    reason: client has no Managed HSM
preview_tokens: { org: acme, workload: webapp, env: prod, location: eastus }
---
# Naming decision record

One record per repository, kept beside `convention.json`. It is the human-readable
half of the convention: where it came from, what was decided and why, and what the
names look like. The machine-readable half is `convention.json`; the executable half
is `tests/convention.tftest.hcl`. Update all three together and bump `revision`.

`examples` are the names the client pasted during intake, each labelled with the
resource type the agent identified and the token values it read out of the name.
They are the evidence the token order was inferred from, and they are asserted by
the test file — a convention that cannot reproduce them is wrong.

`violations_reviewed` lists every type the convention could not name within Azure's
rules using the preview tokens, and the decision taken: shorten a token, add a
per-type order, change an abbreviation, or declare the type never used and add it to
`ignore_violations`. Nothing is truncated silently.

## Preview

Rendered with `preview_tokens`, unqualified, for the domain-catalog types:

| Type | Name |
| --- | --- |
| resource_group (single / workload) | rg-acme-webapp-prod |
| resource_group (per-type, key-vaults) | rg-acme-webapp-kv-prod |
| virtual_network | vnet-acme-webapp-prod |
| subnet[app] | snet-acme-webapp-app-prod |
| user_assigned_identity | id-acme-webapp-prod |
| log_analytics_workspace | log-acme-webapp-prod |
| key_vault | kv-acme-webapp-prod |
| container_registry | cracmewebappprod |
| storage_account | stacmewebappprod |
| mssql_server | sql-acme-webapp-prod |
| container_app_environment | cae-acme-webapp-prod |
| container_app | ca-acme-webapp-prod |
| service_plan | asp-acme-webapp-prod |
| web_app | app-acme-webapp-prod |
| state key (networking) | tfstate.webapp.networking.prod |

Human-readable notes (who approved the convention, links to the client's naming
standard, open questions) go below. Do not store secrets or subscription IDs here.
