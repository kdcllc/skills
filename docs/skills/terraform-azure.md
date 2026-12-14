# terraform-azure

This skill guides operators through the Terraform Azure operating process in a consumer repository, covering library modules, per-domain environment stacks, CI pipelines for Azure DevOps, GitHub Actions and GitLab, remote-state bootstrap, and Azure OIDC connections. It works with the Azure CLI alone and never goes past `terraform plan`. Reach for it when you need to scaffold or step through any of those five menu paths.

## How it works

```mermaid
flowchart TD
    A["You ask for Terraform Azure work"] --> B["Skill presents the five-item menu and waits for 1-5"]
    B --> C1["1 New module: modules/name/"]
    B --> C2["2 New stack: resources/domain/"]
    B --> C3["3 New pipeline"]
    B --> C4["4 Bootstrap state storage"]
    B --> C5["5 Create Azure connections"]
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

1. Ask for Terraform Azure work; the skill presents the menu (module, stack, pipeline, bootstrap state storage, Azure connections) before any scaffolding and waits for you to pick 1-5.
2. For a new module it copies templates from `assets/templates/module/` into `modules/<snake_name>/` and reuses an existing sibling module when one covers the resource.
3. For a new stack it first asks which domains, environments, location, subscription, region-in-layout and resource group layout, then writes one stack per domain plus a `stack-decision.md`.
4. For a pipeline it copies the assets from the sibling `terraform-azure-pipelines` skill, one pipeline or caller job per domain stack.
5. For bootstrap and connections it runs the checked-in scripts `scripts/bootstrap-tfstate.sh` and `scripts/create-azure-oidc.sh` (or the `.ps1` versions) rather than inlining the logic.
6. After writing HCL it validates at tier 1 (`terraform fmt -check`, `init -backend=false`, `validate`), then optionally tier 2 plan after `az login`, and stops. It never runs `terraform apply` or `terraform destroy`.

<!-- include-readme: terraform-azure -->
