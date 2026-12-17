# terraform-azure

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/terraform-azure)

Walks you through Terraform work in a consumer Azure repository: capturing the client's naming convention, new library modules, environment stacks, solution stamps, CI pipelines, remote-state bootstrap, and Azure OIDC connections. It uses Azure CLI only and stops at `terraform plan`. Use it when scaffolding or walking through any of that work.

## Install

```bash
npx skills add kdcllc/skills --skill terraform-azure
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Install the four Azure Terraform skills together:

```bash
npx skills add kdcllc/skills --skill terraform-azure terraform-azure-modules terraform-azure-pipelines terraform-azure-upgrade
```

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills terraform-azure` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#terraform-azure/vX.Y.Z --skill terraform-azure` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (Azure bundle) | `/plugin install kdcllc-azure@kdcllc` (the four Azure Terraform skills plus azure-rbac-least-privilege) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

The agent first shows a menu and waits for you to pick one:

0. Naming convention (captures the client's naming standard into `modules/naming/`, once per repository)
1. New module (a reusable module under `modules/<name>/`)
2. New stack (one root module per domain under `resources/<domain>/`)
3. New pipeline (fmt, validate and plan for Azure DevOps, GitHub Actions and GitLab)
4. Bootstrap state storage (remote state resource group, storage account and container)
5. Create Azure connections (OIDC or service connections for CI)
6. Upgrade existing modules (hands off to `terraform-azure-upgrade`)
7. New stamp (every domain stack of one solution blueprint, from `stamps/<name>/stamp.json`)

New modules, stacks and stamps need the naming convention first. Paste three to five real resource names (or the client's written standard) and the agent infers the pattern, previews every resource type, and resolves any name that would break an Azure rule before it writes anything. Names are never truncated.

Example prompts:

- "Set up the naming convention. Here are our names: rg-acme-webapp-dev, stacmewebappdev, kv-acme-webapp-dev."
- "Use terraform-azure to create a new stack for key vaults."
- "Bootstrap remote state storage for the dev environment."
- "Create the OIDC connection for our CI pipeline."

The skill never runs `terraform apply`, `terraform destroy` or `azd`. After writing HCL it runs `terraform fmt -check`, `terraform init -backend=false`, `terraform validate` and, where tests exist (the naming module ships with them), `terraform test`. Apply and destroy stay with you or a gated pipeline.

### Capture the naming convention

**You say:** "Use terraform-azure. Set up the naming convention. Here are our names: rg-acme-webapp-dev, stacmewebappdev, kv-acme-webapp-dev."

**What the agent does:**

1. Shows the menu and waits for you to pick 0 (SKILL.md, "Step 0 - Ask which menu item").
2. Asks for the source of truth and three to five labelled real names, then splits each into tokens, for example `rg-acme-webapp-dev` becomes `abbr=rg org=acme workload=webapp env=dev`, and asks you to confirm (SKILL.md, "Menu 0 - Naming convention (intake)", "Intake").
3. Copies `assets/templates/naming/` to `modules/naming/` in your repository, writes a draft `convention.json`, and previews names with `terraform init -backend=false` and `terraform plan -var organization_name=<org> -var resource=<longest workload> -var environment=<env> -var location=<location>`. Every entry of `violations` is resolved explicitly; nothing is truncated (SKILL.md, "Preview, resolve, write").
4. Writes `modules/naming/convention.json`, `modules/naming/naming-decision.md` and `modules/naming/tests/convention.tftest.hcl`, then runs tier 1: `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate`, `terraform test` (SKILL.md, "Validation (tier 1)").

**What you get:** the three files above in your consumer repository. Once `modules/naming/convention.json` exists the intake is closed; later changes are additive only (SKILL.md, "Gate").

### Bootstrap remote state storage

**You say:** "Bootstrap remote state storage for the dev environment."

**What the agent does:**

1. Picks menu 4 and does not inline any bootstrap logic (SKILL.md, "Menu 4 - Bootstrap state storage").
2. Checks that `az` is on PATH and that you ran `az login` and `az account set` to the target subscription.
3. Runs the script in the skill folder with your values, for example `./scripts/bootstrap-tfstate.sh --resource-group-name rg-acme-tfstate-dev --location eastus --storage-account-name stacmetfstatedev --container-name tfstate --resource webapp --environment dev`.
4. Prints the suggested `terraform init -backend-config` flags (Entra ID auth, no access keys) for you to record in your host's secrets or variables.

**What you get:** a resource group, storage account and container for state. No keys or populated backend-config files are committed.

**Run it yourself:** `./scripts/bootstrap-tfstate.sh --help` lists the flags (`./scripts/bootstrap-tfstate.ps1 -Help` on PowerShell).

### Pick a stamp

**You say:** "Use terraform-azure, menu 7. Show me the stamps available."

**What the agent does:**

1. Runs `python3 scripts/stamp.py list` in the skill folder (SKILL.md, "Menu 7 - New stamp (solution)", step 1 "Choose").
2. If no stamp fits, composes `stamps/<name>/stamp.json` with you and runs `stamp.py validate` on it before anything is written.
3. Asks the six stack questions once, runs `stamp.py render` to print the decomposition for you to confirm, then continues with menu 1 for missing modules and menu 2 per domain in tier order.

**What you get:** with the catalog empty, the list command says so (output copied from a local run, with the path shortened as `...`):

```text
no stamps in .../assets/templates/stamps (the catalog ships empty; compose a repository stamp - see references/stamps.md)
```

**Run it yourself:** `python3 scripts/stamp.py list`

## Requirements

- Azure CLI (`az`), Terraform 1.15.8, Git, and bash or PowerShell 7
- Optional: `gh`, `az devops`, `glab`
- Python 3 for menu 7 (`scripts/stamp.py` validates stamp manifests)
- For bootstrap and connections, run `az login` and `az account set` first; the bundled scripts exist as bash and PowerShell versions

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/using-the-pack.md](references/using-the-pack.md) — operator guide: the model, resource group layout, versions, updating
- [references/deep-dive.md](references/deep-dive.md) — end-to-end walkthroughs
- [references/operating-process.md](references/operating-process.md) — the process contract the agent follows
