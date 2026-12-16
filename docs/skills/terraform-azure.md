# terraform-azure

This skill guides operators through the Terraform Azure operating process in a consumer repository, covering the client's naming convention, library modules, per-domain environment stacks, solution stamps, CI pipelines for Azure DevOps, GitHub Actions and GitLab, remote-state bootstrap, and Azure OIDC connections. It works with the Azure CLI alone and never goes past `terraform plan`. Reach for it when you need to scaffold or step through any of its menu paths (0-7).

## How it works

```mermaid
flowchart TD
    A["You ask for Terraform Azure work"] --> B["Skill presents the menu and waits for 0-7"]
    B --> C0["0 Naming convention: modules/naming/"]
    C0 --> N["Infer tokens from real names, preview, resolve violations"]
    N --> V
    B --> C1["1 New module: modules/name/"]
    B --> C2["2 New stack: resources/domain/"]
    B --> C3["3 New pipeline"]
    B --> C4["4 Bootstrap state storage"]
    B --> C5["5 Create Azure connections"]
    B --> C6["6 Upgrade: hand off to terraform-azure-upgrade"]
    B --> C7["7 New stamp: stamps/name/stamp.json"]
    C7 --> S["stamp.py validate and render, then menu 2 per domain in tier order"]
    S --> E
    C2 --> D["Asks domains, environments, location, subscription, region layout, RG layout"]
    D --> E["Writes stack files and stack-decision.md per domain"]
    C3 --> F["Copies terraform-azure-pipelines assets"]
    C4 --> G["Runs scripts/bootstrap-tfstate.sh or .ps1"]
    C5 --> H["Runs scripts/create-azure-oidc.sh or .ps1"]
    C1 --> V["Tier 1: fmt -check, init -backend=false, validate"]
    E --> V
    V --> W["Tier 2: plan, requires az login"]
    W --> X["Stop at plan: never apply or destroy"]
```

1. Ask for Terraform Azure work; the skill presents the menu (naming convention, module, stack, pipeline, bootstrap state storage, Azure connections, upgrade, stamp) before any scaffolding and waits for you to pick 0-7.
2. Menu 0 runs once per repository. You paste the client's written standard or three to five real resource names; the skill infers token order, separator, case and abbreviations, previews every resource type, resolves each Azure-rule violation with you, and writes `modules/naming/` (the `convention.json` data, the module, a `naming-decision.md` and a `terraform test` file that asserts your example names). Menus 1, 2 and 7 refuse to start without it.
3. For a new module it copies templates from `assets/templates/module/` into `modules/<snake_name>/`, declares a validated `name` input, and reuses an existing sibling module when one covers the resource.
4. For a new stack it first asks which domains, environments, location, subscription, region-in-tfvars-filename and resource group layout, then writes one stack per domain that instantiates `module "naming"` first, plus a `stack-decision.md`.
5. For a new stamp it validates `stamps/<name>/stamp.json` with `scripts/stamp.py`, shows the decomposition table, creates any missing modules, runs the stack flow per domain in tier order, and records the instance in `stamp-decision.md`. Existing stacks are reported, never rewritten.
6. For a pipeline it copies the assets from the sibling `terraform-azure-pipelines` skill, one pipeline or caller job per domain stack.
7. For bootstrap and connections it runs the checked-in scripts `scripts/bootstrap-tfstate.sh` and `scripts/create-azure-oidc.sh` (or the `.ps1` versions) rather than inlining the logic.
8. After writing HCL it validates at tier 1 (`terraform fmt -check`, `init -backend=false`, `validate`, and `terraform test` where tests exist), then optionally tier 2 plan after `az login`, and stops. It never runs `terraform apply` or `terraform destroy`.

<!-- include-readme: terraform-azure -->
