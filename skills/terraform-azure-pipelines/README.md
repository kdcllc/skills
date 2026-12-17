# terraform-azure-pipelines

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/terraform-azure-pipelines)

Creates Terraform CI pipelines for Azure that run fmt, validate and plan, using GitHub Actions reusable workflows, Azure DevOps templates, or GitLab CI, with OIDC and parameterized backends. Use it when adding Terraform CI, a plan job, a gated destroy workflow, or OIDC access to azurerm state.

## Install

```bash
npx skills add kdcllc/skills --skill terraform-azure-pipelines
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Install the four Azure Terraform skills together:

```bash
npx skills add kdcllc/skills --skill terraform-azure terraform-azure-modules terraform-azure-pipelines terraform-azure-upgrade
```

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills terraform-azure-pipelines` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#terraform-azure-pipelines/vX.Y.Z --skill terraform-azure-pipelines` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (Azure bundle) | `/plugin install kdcllc-azure@kdcllc` (the four Azure Terraform skills plus azure-rbac-least-privilege) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask for a pipeline for a domain stack under `resources/<domain>/`. The agent copies its YAML from the skill's `assets/` folder rather than inventing a new template. One pipeline (or caller job) is created per domain stack.

Example prompts:

- "Add a GitHub Actions plan pipeline for the networking stack."
- "Create an Azure DevOps pipeline for the storage stack."
- "Add a destroy option to the pipeline."

Defaults the skill enforces:

- The default action is `plan`. Apply only runs when explicitly requested.
- `terraform fmt -check -recursive` runs before init and always fails the job.
- Destroy appears in the action list but needs a separate confirmation input.
- No access keys, SAS tokens, client secrets or subscription IDs go into YAML; backend settings come from parameters, variables or secrets.

### GitHub Actions plan pipeline for one stack

**You say:** "Add a GitHub Actions plan pipeline for the networking stack."

**What the agent does:**

1. Confirms the stack path `resources/networking/` and an empty `backend "azurerm" {}` (SKILL.md, "Stack path and backend").
2. Copies `assets/tf-deploy-base.yaml` to `.github/workflows/tf-deploy-base.yaml` and `assets/examples/terraform-domain.yaml` to `.github/workflows/terraform-networking.yaml` (SKILL.md, "GitHub Actions (`workflow_call`)").
3. Sets the caller's `working_directory` to `resources/networking`, its trigger paths to `resources/networking/**`, and its `backend_state_key` (SKILL.md, "Per-domain caller").
4. Keeps the default action `plan` and `terraform fmt -check -recursive` as a hard failure before init (SKILL.md, "Apply policy (all hosts)", "Format check is mandatory").

**What you get:** two workflow files in your repository, laid out as in SKILL.md:

```text
.github/workflows/
  tf-deploy-base.yaml            reusable runner (workflow_call only)
  terraform-networking.yaml      tier 2
```

A pull request can only plan. Backend settings come from `TFSTATE_*` variables, not from the YAML.

### Azure DevOps pipeline for one stack

**You say:** "Create an Azure DevOps pipeline for the storage stack."

**What the agent does:**

1. Copies `assets/azure-pipelines.yaml` to `pipelines/azure_dev_ops/shared/azure-pipelines.yaml` (SKILL.md, "Azure DevOps (shared template)").
2. Copies `assets/examples/dev-azure-pipelines.yaml` to `pipelines/azure_dev_ops/dev/` and points `workingDirectory` at `resources/storage` with `tfvarsFile` `envs/dev.tfvars` (SKILL.md, "Environment pipeline (extends template)").
3. Leaves the service connection and state storage as parameters you fill in when you queue the run; no org, project, key or subscription ID is written into the YAML (SKILL.md, "Secrets").

**What you get:** the shared template plus one environment pipeline whose default `terraformAction` is `plan`.

### Add a destroy option

**You say:** "Add a destroy option to the pipeline."

**What the agent does:**

1. Checks that `destroy` is in the action list but never the default (SKILL.md, "Destroy policy (all hosts)").
2. Adds the separate confirmation input for your host: `confirm_destroy` on GitHub Actions, `confirmDestroy` on Azure DevOps, `CONFIRM_DESTROY` equal to `DESTROY` on GitLab. The run fails fast if it is unset: GitHub Actions and Azure DevOps fail at the first step, and GitLab fails at the first script line of `terraform_destroy`.
3. Makes a destroy run plan with `terraform plan -destroy -out=...` and apply that saved plan.

**What you get:** a pipeline where destroy needs two deliberate choices. The agent itself never runs `terraform apply` or `terraform destroy` (SKILL.md, "Agent checklist", item 11).

## Requirements

- An Azure Terraform consumer repository laid out as one stack per domain, ideally built with `terraform-azure`
- OIDC set up for CI (the `terraform-azure` skill's menu item 5 covers this)

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
