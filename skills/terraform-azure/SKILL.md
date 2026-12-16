---
name: terraform-azure
description: >-
  Guides operators through the Terraform Azure operating process — client
  naming-convention intake and the shared naming module, new library modules,
  environment stacks, solution stamps, CI pipelines (Azure DevOps, GitHub
  Actions, GitLab), remote-state bootstrap, and Azure OIDC connections — using
  Azure CLI only and stopping at plan. Use when scaffolding or walking through
  naming, module, stack, stamp, pipeline, bootstrap, or connection work in a
  consumer Azure Terraform repository.
license: MIT
metadata:
  version: "2.0.0"
---

# Terraform Azure (`terraform-azure`)

Human operators and agents share one contract: [references/operating-process.md](references/operating-process.md). Layout freeze: [references/ai-conventions.md](references/ai-conventions.md). Naming: [references/naming.md](references/naming.md). Resource group layout: [references/resource-group-layout.md](references/resource-group-layout.md). Stamps: [references/stamps.md](references/stamps.md). Operator guide (model, versions, updating): [references/using-the-pack.md](references/using-the-pack.md). End-to-end walkthroughs: [references/deep-dive.md](references/deep-dive.md).

**Workstation tools:** Azure CLI (`az`), Terraform **1.15.8**, Git, bash or PowerShell 7. Optional: `gh`, `az devops`, `glab`.

For extra **file-shape** patterns only (not version pins), read sibling skills on demand:

- [../terraform-azure-modules/SKILL.md](../terraform-azure-modules/SKILL.md) — library module layout
- [../terraform-azure-pipelines/SKILL.md](../terraform-azure-pipelines/SKILL.md) — pipeline layout

After writing HCL, run **tier 1** (`terraform fmt -check`, `terraform init -backend=false`, `terraform validate`, and `terraform test` where tests exist) in the module or stack directory. Never run a full-library sweep from this skill.

This skill ships templates under [assets/templates/](assets/templates/) and helper scripts under [scripts/](scripts/). Paths below are **relative to this skill folder** unless they name a path in the **consumer** repository (`modules/`, `resources/`, `.github/workflows/`, `pipelines/`).

## Step 0 — Ask which menu item

**Before any scaffolding**, present the menu and ask which path to take:

| # | Menu item | Delivers |
| --- | --- | --- |
| **0** | **Naming convention (intake)** | `modules/naming/` — the client's convention as data, once per repository |
| **1** | **New module (interface)** | Reusable library module under `modules/<name>/` |
| **2** | **New stack (class)** | One root module **per domain** under `resources/<domain>/` |
| **3** | **New pipeline** | CI for fmt / validate / plan (ADO + GHA + GitLab) |
| **4** | **Bootstrap state storage** | One-shot remote state RG + storage + container |
| **5** | **Create Azure connections** | OIDC / service connections for CI |
| **6** | **Upgrade existing modules** | Hand-off to the `terraform-azure-upgrade` skill |
| **7** | **New stamp (solution)** | Every domain stack of one solution blueprint, from `stamps/<name>/stamp.json` — one instance per repository |

Do not assume a menu choice. Wait for the operator to pick **0–7**, then follow only that section. **Menus 1, 2 and 7 require menu 0 to have been completed** — if `modules/naming/convention.json` is missing from the consumer repository, run menu 0 first.

---

## Must NOT (binding prohibitions)

This skill and agents using it **must not**:

- Run or instruct **Azure Developer CLI** (`azd`) — including deploy/up workflows, package-manager invocation, or adding it as a documented dependency.
- Run **`terraform apply`** or **`terraform destroy`** — stop at tier 2 (plan). Apply and destroy are for humans or gated CI only.
- Reference host-specific editor extension tool IDs — name documentation tools by role only.
- Inline a second bootstrap implementation — use the checked-in scripts (menu items 4 and 5).
- Create a populated `resources/` tree during skill authoring; templates only unless the operator chose menu item 2 and confirmed paths.
- Author a **mega-stack** — one `main.tf` holding modules from more than one domain-catalog row. One domain per stack, always.
- Write a stamp's stacks by any path other than menu 2, rewrite an existing `resources/<domain>/` to match a manifest, or instantiate a second stamp in a repository — one stamp instance per repository; existing stacks are reported, never rewritten.
- Wire one stack to another with `terraform_remote_state`, a cross-stack module output, or an upstream ID hardcoded in tfvars. Cross-stack reads are azurerm `data` blocks only.
- **Assemble a resource name by string interpolation** anywhere — every name is an output of `module.naming`. Never edit `rules.json` to fit a client, never truncate a name, never change a live repository's `convention.json` in a way that renames resources.
- Emit the superseded `resources/environments/<env>/<resource>/` layout, or duplicate `.tf` files per environment.
- Use filename **`provider.tf`** — this library standard is **`providers.tf`** only.

---

## Menu 0 — Naming convention (intake)

**Target (consumer repo):** `modules/naming/` — **once per repository**, before menu 1 or 2. Full procedure, schema and token vocabulary: [references/naming.md](references/naming.md). Module usage: [assets/templates/naming/README.md](assets/templates/naming/README.md).

Every client names Azure resources differently. The intake captures the client's convention as `convention.json`; one library module renders every resource name, resource group name and state key from it, so every stack derives identical names and `data.tf` never types one by hand.

### Gate

If `modules/naming/convention.json` exists, the intake is **closed**: changing a convention renames live resources. Offer additive edits only (new environment, region, domain row, abbreviation, per-type override), bump `revision`, update `naming-decision.md` and the test file.

### Intake (ask, then wait)

1. **Source of truth** — written naming standard (paste/link), existing resources to match (paste names), or none (propose pack default / CAF).
2. **Real names** — three to five, each labelled with type, environment and region: a resource group, a storage account, a key vault, a virtual network, one unusual resource.
3. **Infer and confirm** — present token order, separator, case, environment and region tokens, instance numbers, abbreviation deviations, static tokens, with each example split into tokens (`rg-acme-webapp-dev` → `abbr=rg org=acme workload=webapp env=dev`). An example the inference cannot reproduce means the inference is wrong.
4. **Fill the gaps** — environments and tokens; region in names and which locations; CAF or client abbreviations; resource group layout and domain segments; instance numbers; hash suffix for globally unique names; client-specific tokens; state key shape; case.

### Preview, resolve, write

Copy [assets/templates/naming/](assets/templates/naming/) (`main.tf`, `variables.tf`, `outputs.tf`, `providers.tf`, `rules.json`, `README.md` — **verbatim**; not `tests/engine.tftest.hcl` or `tests/fixtures/`) to `modules/naming/`, write the draft `convention.json`, then preview with the **longest** tokens the repository will use:

```bash
cd modules/naming && terraform init -backend=false
terraform plan -var organization_name=<org> -var resource=<longest workload> -var environment=<env> -var location=<location>
```

Show the names for the domain-catalog types and every entry of `violations`. Resolve each violation explicitly — shorter token, per-type `order`, different abbreviation, or `ignore_violations` for a type the client will never create — and record it under `violations_reviewed`. Then write:

| File | From |
| --- | --- |
| `modules/naming/convention.json` | the confirmed convention |
| `modules/naming/naming-decision.md` | [assets/templates/naming-decision.md](assets/templates/naming-decision.md) — source, examples with token splits, decisions, violations reviewed, preview table |
| `modules/naming/tests/convention.tftest.hcl` | [assets/templates/naming/tests/convention.tftest.hcl](assets/templates/naming/tests/convention.tftest.hcl) with expected values replaced by the client's examples |

### Validation (tier 1)

```bash
cd modules/naming && terraform fmt -check -recursive && terraform init -backend=false && terraform validate && terraform test
```

`terraform test` fails when an example does not reproduce or `violations` is non-empty. Fix the convention, not the test.

---

## Menu 1 — New module (interface)

**Target (consumer repo):** `modules/<snake_name>/` — one primary Azure resource type per folder. **Prerequisite:** menu 0 completed.

Read [../terraform-azure-modules/SKILL.md](../terraform-azure-modules/SKILL.md) for file-shape details, then follow this section.

### Reuse first

List `modules/` in the **consumer** repository. If a sibling already covers the resource, **update that module** instead of duplicating.

### Files (from this skill's templates)

Copy and adapt from [assets/templates/module/](assets/templates/module/):

| File | Template |
| --- | --- |
| `main.tf` | `assets/templates/module/main.tf.tmpl` — `name = var.name` |
| `variables.tf` | `assets/templates/module/variables.tf.tmpl` — `name` required, with the type's `validation` from `modules/naming/rules.json` |
| `outputs.tf` or `output.tf` | `assets/templates/module/outputs.tf.tmpl` — match sibling modules in the consumer repo; expose the **name** |
| `providers.tf` | `assets/templates/module/providers.tf.tmpl` |

**Required conventions:**

- **`providers.tf`** with `azurerm` `>= 5.0.0, < 6.0.0` and `required_version = ">= 1.9.0, < 2.0.0"`.
- **`name`** is a required input on every library module; the module **never** assembles a name from organization, workload or environment and does not take those inputs for naming.
- **No** `provider.tf` filename. **No** `backend.tf`. **No** `resource_provider_registrations` on library modules.

### Naming

The calling stack renders the name with `module.naming` (`names.<type>`, `qualified.<type>["<q>"]`, `resource_group["<domain>"]`) and passes it in. Copy the type's `min_length`, `max_length` and `regex` from `rules.json` into the `name` validation block. Use placeholders like `acme` in examples — never real org names, subscription IDs, or keys.

### Validation (tier 1)

```bash
terraform fmt -check -diff modules/<name>
cd modules/<name> && terraform init -backend=false && terraform validate
```

---

## Menu 2 — New stack (class)

**Target (consumer repo):** one root module **per domain**, consuming library modules via relative `source`, written once and reused across environments. **Prerequisite:** menu 0 completed.

### Rule 0 — decompose before you write

An operator asking for "a resource group, VNet, container apps, ACR, key vault, storage and Log Analytics" is asking for **six or seven stacks (by layout), not one file**. Before creating anything:

1. Map every requested Azure resource onto exactly one row of the **domain catalog** below.
2. Create one stack folder per distinct domain.
3. Wire lower-tier domains into higher-tier ones with `data` blocks (Rule 2).

**Never** emit a single `main.tf` holding modules from more than one domain. If you catch yourself adding a second domain's module to an existing stack, stop and create that domain's own folder instead.

#### Domain catalog

Tier is dependency order — a stack may read from **lower** tiers only. The repository's operative copy of this table is `domains` in `modules/naming/convention.json`; a new row is added there first.

| Tier | Domain folder | `rg_segment` | Typical Azure resources |
| --- | --- | --- | --- |
| 1 | `resource-group` | — (`single` only) | resource group |
| 2 | `networking` | `net` | virtual network, subnets, NSGs, private DNS zones, private endpoints |
| 2 | `identity` | `id` | user-assigned managed identities, role assignments |
| 2 | `observability` | `obs` | Log Analytics workspace, Application Insights |
| 3 | `key-vaults` | `kv` | key vault, key vault secrets |
| 3 | `container-registry` | `acr` | container registry |
| 3 | `storage` | `st` | storage accounts, blob containers |
| 3 | `databases` | `db` | SQL, PostgreSQL, Cosmos DB |
| 4 | `container-apps` | `aca` | Container Apps environment, container apps |
| 4 | `app-services` | `app` | service plans, web apps, function apps |

Operators may add rows, and a new row needs an `rg_segment`. Do **not** invent a folder name when a row already covers the resource, and do **not** merge two rows into one stack.

Worked example — the request above in the default `per-type` layout becomes six stacks, each owning `module.naming.resource_group["<domain>"]` (`rg-acme-webapp-<rg_segment>-dev` under the pack default convention):

```
resources/networking/           (tier 2)
resources/observability/        (tier 2)
resources/key-vaults/           (tier 3)
resources/container-registry/   (tier 3)
resources/storage/              (tier 3)
resources/container-apps/       (tier 4)
```

The `single` layout adds `resources/resource-group/` (tier 1), which owns the workload's one RG.

### Rule 1 — directory layout

`.tf` is written **once per domain**; only tfvars vary per environment.

```
resources/<domain>/
  main.tf            # module "naming" first, then modules for THIS domain only
  data.tf            # lookups of other domains (omit when there is no upstream)
  variables.tf
  providers.tf
  backend.tf
  stack-decision.md
  envs/
    dev.tfvars
    prod.tfvars
```

Working directory is `resources/<domain>/` for every environment.

**Rejected:** `resources/environments/<env>/<resource>/` (superseded), `infra/resources/`, and any layout that duplicates `.tf` per environment.

**Module `source` (frozen — one row):** `source = "../../modules/<name>"`.

### Rule 2 — cross-stack reads are data blocks only

A stack reads another domain through an azurerm `data` block. Every stack instantiates `module "naming"` with the same four inputs, and `var.resource` is identical across a workload's stacks, so the downstream stack **renders** the upstream name exactly as the upstream stack did:

```hcl
# resources/key-vaults/data.tf — correct in both resource group layouts
data "azurerm_log_analytics_workspace" "this" {
  name                = module.naming.names.log_analytics_workspace
  resource_group_name = module.naming.resource_group["observability"]
}
```

**Forbidden:** `terraform_remote_state`, cross-stack module outputs, upstream IDs hardcoded into tfvars, and names typed as strings. If azurerm publishes no data source for a type, its dependents belong in the **same** stack as that resource — that is the only merge this skill allows.

Stack `outputs.tf` is optional, for humans and CI logs only — never a cross-stack contract.

### Resource group layout

| Layout | Resource group | Owner |
| --- | --- | --- |
| **`per-type`** (default) | One per domain — `module.naming.resource_group["key-vaults"]` = `rg-acme-webapp-kv-dev` | The domain's own stack, `module "resource_group"`. No `resource-group` stack. |
| **`single`** | One per workload — `module.naming.names.resource_group` = `rg-acme-webapp-dev` | Tier-1 `resource-group` stack; others read it with a `data` block. |

The convention sets the default; a workload may override it through the naming module's `resource_group_layout` input, chosen **once per workload** and identical in every stack of that workload. Full rules and HCL: [references/resource-group-layout.md](references/resource-group-layout.md).

### Ask at create time (required)

Before writing files, ask:

1. **Domains** — which resources are in scope, so they can be mapped to catalog rows.
2. **Environments** — e.g. `dev`, `test`, `prod` (one `envs/<env>.tfvars` file each). Each must exist in `convention.json` `environments`.
3. **Azure region (location)** — e.g. `eastus`, `westeurope`. Must exist in `convention.json` `regions` when the convention uses the region token.
4. **Subscription** — current `az account show` subscription, or another subscription ID.
5. **Region in tfvars filename** — whether tfvars are `envs/<env>.<region>.tfvars`. Region in **names** and **state keys** is the convention's decision, not the stack's.
6. **Resource group layout** — the convention default, or a per-workload override. Same answer for every stack of the workload.

**location is always** a stack variable in `variables.tf` and **is always** passed into `module "naming"` and every resource module. Modules never infer region from path alone.

### Naming

`var.resource` is the **workload** (`webapp`), identical in every domain stack for that workload. The domain lives in the folder, the state key and — in `per-type` — the resource group's qualifier, never in any other resource name. All names come from `module "naming"`:

- Own resource group: `module.naming.resource_group["<this domain>"]`
- Each resource: `module.naming.names.<type>`; several of one type: `qualifiers = { subnet = ["app"] }` then `module.naming.qualified.subnet["app"]`
- Upstream resources in `data.tf`: the same expressions

### State keys

Rendered by the naming module: `module.naming.state_keys["<domain>"]` — `tfstate.webapp.networking.dev` under the pack default `state_key` shape. One state file per domain per environment. Copy the rendered values into `stack-decision.md`; the pipeline injects them at init.

### Stack files (from this skill's templates)

Copy and adapt from [assets/templates/stack/](assets/templates/stack/), once per domain:

| File | Template |
| --- | --- |
| `main.tf` | `assets/templates/stack/main.tf.tmpl` — `module "naming"` first, then one domain's modules |
| `data.tf` | `assets/templates/stack/data.tf.tmpl` — omit when `upstream_domains` is empty |
| `variables.tf` | `assets/templates/stack/variables.tf.tmpl` — **must** declare `location` |
| `providers.tf` | `assets/templates/stack/providers.tf.tmpl` — sets `resource_provider_registrations = "legacy"` |
| `backend.tf` | `assets/templates/stack/backend.tf.tmpl` — empty `backend "azurerm" {}` |
| `envs/<env>.tfvars` | `assets/templates/stack/dev.tfvars.tmpl` — one per environment, all in `envs/` |

### Stack decision record

Write **`stack-decision.md`** in each domain stack using [assets/templates/stack-decision.md](assets/templates/stack-decision.md). Required keys: `domain`, `resource`, `environments`, `region`, `location`, `subscription_id`, `naming_convention`, `naming_revision`, `region_in_path`, `resource_group_layout`, `resource_group_name`, `working_directory`, `tfvars`, `state_keys`, `module_sources`, `upstream_domains`.

`domain` must be a single catalog row — two domains in one record means the stack needs splitting. `resource_group_name` and `state_keys` are the values the naming module rendered. Every `upstream_domains` entry must have a matching `data` block in `data.tf`.

Do **not** store storage account keys, SAS tokens, or client secrets in this file.

### Root provider

Stack `providers.tf` **must** set `resource_provider_registrations` explicitly (default `"legacy"` in template). Use `"none"` only when a platform team has pre-registered providers. **Forbidden:** `skip_provider_registration`.

### Validation

Run per domain stack. Tier 1 (no Azure credentials):

```bash
terraform fmt -check -diff resources/<domain>
cd resources/<domain> && terraform init -backend=false && terraform validate
```

Tier 2 (plan only — requires `az login`):

```bash
cd resources/<domain>
terraform init \
  -backend-config=resource_group_name=<RG> \
  -backend-config=storage_account_name=<SA> \
  -backend-config=container_name=tfstate \
  -backend-config=key=<state_key for this domain+env> \
  -backend-config=use_oidc=true \
  -backend-config=use_azuread_auth=true
terraform plan -var-file=envs/<env>.tfvars
```

Plan tier-1 domains before higher tiers — a `data` block fails until the upstream stack has been applied by a human or gated CI. A downstream plan that fails on a missing data source is expected, not a defect; report it and stop. A naming `check` warning in the plan means the convention names a type it cannot fit — report it and stop.

Stop at plan. Do not apply or destroy.

---

## Menu 3 — New pipeline

Read [../terraform-azure-pipelines/SKILL.md](../terraform-azure-pipelines/SKILL.md) and **copy assets** from that sibling skill into the consumer repo. Do not invent YAML; do not copy older Terraform pins.

Wire CI **per domain stack** — each domain gets its own pipeline (or its own caller job) because each has its own working directory and its own state key. Do not wire seven domains into one job.

Read values from that stack's **`stack-decision.md`**:

- `working_directory` → pipeline working directory (`resources/<domain>`)
- `state_keys.<env>` → backend blob key
- `tfvars.<env>` → tfvars parameter (`envs/<env>.tfvars`)

Trigger paths should watch `resources/<domain>/**` so an unrelated domain's change does not run every plan.

**Terraform CLI pin:** **1.15.8**.

### Azure DevOps

Copy `../terraform-azure-pipelines/assets/azure-pipelines.yaml` to `pipelines/azure_dev_ops/shared/azure-pipelines.yaml` in the consumer repo. Copy `../terraform-azure-pipelines/assets/examples/dev-azure-pipelines.yaml` as a starting wrapper under `pipelines/azure_dev_ops/<env>/`.

Parameterize from the decision record. Use placeholder names like `acme` — never real subscription IDs or keys in committed YAML.

### GitHub Actions

Copy `../terraform-azure-pipelines/assets/tf-deploy-base.yaml` once to `.github/workflows/tf-deploy-base.yaml`, then copy `../terraform-azure-pipelines/assets/examples/terraform-domain.yaml` **per domain** to `.github/workflows/terraform-<domain>.yaml`. One caller per domain stack, one shared base:

```
.github/workflows/
  tf-deploy-base.yaml
  terraform-resource-group.yaml
  terraform-networking.yaml
  terraform-key-vaults.yaml
```

In each caller set `working_directory`, `tfvars_file`, and `backend_state_key` from the decision record (the asset shows the `inputs`-driven shape), and scope `on.pull_request.paths` to `resources/<domain>/**`.

Default `terraform_action` is **plan**. Apply is opt-in only — this skill never triggers apply. Destroy is offered but requires the `confirm_destroy` checkbox in addition to picking `destroy`; the run fails on its first step, before checkout and Azure login, if the box is unticked.

`terraform fmt -check -recursive` runs before init and **fails the job**. Never soften it with `continue-on-error`.

Backend storage settings come from repository/environment **variables** (`TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`, `TFSTATE_CONTAINER`), not hardcoded in workflows.

### GitLab CI

Copy `../terraform-azure-pipelines/assets/gitlab-ci-terraform-template.yml` to `.gitlab/pipelines/gitlab-ci-terraform-template.yml`. Pin image `hashicorp/terraform:1.15.8`.

Set from the decision record and CI/CD variables:

```yaml
variables:
  TF_ROOT: "resources/networking"
  TFVARS_FILE: "envs/dev.tfvars"
  TFSTATE_KEY: "tfstate.webapp.networking.dev"
```

Backend init flags must include `use_oidc=true` and `use_azuread_auth=true`. Never commit account names, keys, or subscription IDs.

### Pipeline validation

Confirm fmt, init, validate, and plan stages reference the decision-record paths. Do not run apply from this skill.

---

## Menu 4 — Bootstrap state storage

**Do not inline bootstrap logic.** Run or instruct the script in **this skill folder**:

```bash
chmod +x scripts/bootstrap-tfstate.sh
./scripts/bootstrap-tfstate.sh --help
```

```powershell
./scripts/bootstrap-tfstate.ps1 -Help
```

**Prerequisites:** `az` on PATH; `az login`; `az account set` to the target subscription.

Example (placeholders):

```bash
./scripts/bootstrap-tfstate.sh \
  --resource-group-name rg-acme-tfstate-dev \
  --location eastus \
  --storage-account-name stacmetfstatedev \
  --container-name tfstate \
  --resource webapp \
  --environment dev
```

The script creates RG, storage account, and container out of band and prints suggested `terraform init -backend-config` flags with Entra ID auth — no access keys.

Record printed values in host secrets/variables for pipelines; never commit keys or populated backend-config files.

---

## Menu 5 — Create Azure connections

**Do not reimplement OIDC setup.** Run or instruct the script in **this skill folder**:

```bash
chmod +x scripts/create-azure-oidc.sh
./scripts/create-azure-oidc.sh --help
```

```powershell
./scripts/create-azure-oidc.ps1 -Help
```

Follow the runbook: [references/azure-connections.md](references/azure-connections.md).

**Prerequisites:** `az login`; bootstrap complete when assigning state-container RBAC.

### Host summary

| Host | Script `--host` | Notes |
| --- | --- | --- |
| **GitHub Actions** | `github` | `--github-org`, `--github-repo`, `--github-environment` |
| **Azure DevOps** | `ado` | Draft ARM service connection in ADO UI first; copy **Issuer** and **Subject identifier** into `--ado-issuer` / `--ado-subject` |
| **GitLab** | `gitlab` | `--gitlab-project-path` |

Pass state container details when bootstrap exists:

```bash
./scripts/create-azure-oidc.sh --host github \
  --github-org myorg --github-repo myrepo --github-environment prod \
  --state-resource-group rg-acme-tfstate-prod \
  --state-storage-account stacmetfstateprod \
  --assign-state-role
```

Store output client/tenant/subscription IDs in the host secret store — never in git.

---

## Menu 6 — Upgrade existing modules

Hand off to [../terraform-azure-upgrade/SKILL.md](../terraform-azure-upgrade/SKILL.md): inventory `modules/`, bounded azurerm 5.x pins, current schema, stop at validate. Its optional **naming adoption** step converts a module built before menu 0 existed to take `name` — only when the operator asks, and only after menu 0 has captured the repository's live convention.

---

## Menu 7 — New stamp (solution)

**Target (consumer repo):** every domain stack of one solution blueprint, from a manifest — `stamps/<name>/stamp.json`, copied from this skill's catalog ([assets/templates/stamps/](assets/templates/stamps/), which ships empty) or composed for the client. **Prerequisite:** menu 0. Procedure and contract: [references/stamps.md](references/stamps.md); manifest schema: [assets/templates/stamps/README.md](assets/templates/stamps/README.md).

A stamp is Rule 0 captured as data — which domains, which modules in each, which lower tiers each reads. It is **not** the Azure Deployment Stamps scale-unit pattern. **One stamp instance per repository** (the layout has no workload segment). A manifest never holds HCL, names, SKUs, the naming module or the resource-group module; menu 2's templates and the layout decide those.

1. **Choose** — `python3 scripts/stamp.py list` (this skill folder); otherwise compose `stamps/<name>/stamp.json` with the operator by mapping resources onto catalog rows, and `stamp.py validate` it before anything is written.
2. **Ask once** — the six menu 2 questions, for the whole stamp.
3. **Reconcile** — `stamp.py render` prints the decomposition for confirmation; `stamp.py validate --convention modules/naming/convention.json` fails on a domain the convention lacks (offer the additive domain row). Existing `resources/<domain>/` are compared to the manifest, reported, and **never rewritten**; stacks outside the manifest are reported and left alone.
4. **Modules** — menu 1 for every manifest module missing from `modules/`.
5. **Stacks** — menu 2 per domain in tier order with the answers pre-filled; `qualifiers` and `upstream` (the `data.tf` blocks) come from the manifest.
6. **Record** — `stamp-decision.md` at the repository root from [assets/templates/stamp-decision.md](assets/templates/stamp-decision.md); `stamp` and `stamp_revision` in each new `stack-decision.md`.
7. **Validate** tier 1 per stack, then offer menu 3 with the created stacks.

---

## Quick checklist

1. Ask which menu item (**0–7**).
2. **Naming:** menu 0 once per repository — real names in, `convention.json` + `naming-decision.md` + `tests/convention.tftest.hcl` out, violations resolved, never truncated. Closed once a convention exists.
3. **Module:** `modules/<name>/`, templates in this skill, `providers.tf`, `name` input with validation, no naming logic, no backend.
4. **Stack:** map resources to the **domain catalog** first — one stack per domain, never a mega-stack. Ask domains, environments, location, subscription, region-in-path, layout. `module "naming"` first in `main.tf`; every name from it, including `data.tf`. `.tf` once at `resources/<domain>/`, tfvars at `envs/<env>.tfvars`. `source = "../../modules/<name>"`. Write `stack-decision.md` per domain.
5. **Stamp:** menu 7 — `stamps/<name>/stamp.json` validated first; ask the stack questions once; menu 1 for missing modules, menu 2 per domain in tier order; `stamp-decision.md` at the root. One instance per repository; existing stacks never rewritten.
6. **Pipeline:** one per domain stack; copy sibling `terraform-azure-pipelines` assets; parameterize from decision record; Terraform **1.15.8**.
7. **Bootstrap:** `scripts/bootstrap-tfstate.sh` or `.ps1` in this skill folder.
8. **Connections:** `scripts/create-azure-oidc.sh` or `.ps1` + [references/azure-connections.md](references/azure-connections.md).
9. Validate tier 1, then tier 2 (plan). **Never apply or destroy.**
