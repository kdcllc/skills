# kdcllc skills

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills)
[![Validate](https://github.com/kdcllc/skills/actions/workflows/validate.yml/badge.svg)](https://github.com/kdcllc/skills/actions/workflows/validate.yml)

A single home for the [Agent Skills](https://agentskills.io) published by [King David Consulting LLC](https://kingdavidconsulting.com). Every skill lives in `skills/<name>/` and follows the open `SKILL.md` format, so the same folder installs into Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI, and any other agent that supports skills.

The [documentation site](https://kdcllc.github.io/skills/) has a page for every skill, with diagrams of how each one works.

## Quick start

1. Pick a skill from the [Skills](#skills) table below.
2. Run its install command in your project folder, for example:

   ```bash
   npx skills add kdcllc/skills --skill agent-kit
   ```

3. Ask your agent for the task in plain words, or name the skill ("Use skill agent-kit …").

Each skill name in the table opens that skill's README, which lists every way to install it, example prompts, `## Use it` walkthroughs, and what it needs on your machine. The sections below cover installing the whole pack per agent.

## Install

### Any agent (skills.sh)

```bash
# See what's in the repo
npx skills add kdcllc/skills --list

# Install everything
npx skills add kdcllc/skills

# Install one skill
npx skills add kdcllc/skills --skill <skill-name>
npx skills add kdcllc/skills@<skill-name>
```

Add `-g` to install for your user instead of the current project, and `-a <agent>` to target a specific agent. See the [Skills CLI docs](https://github.com/vercel-labs/skills).

### Claude Code

```text
/plugin marketplace add kdcllc/skills
/plugin install kdcllc-skills@kdcllc
```

### GitHub Copilot

Copilot CLI reads the same marketplace:

```bash
copilot plugin marketplace add kdcllc/skills
copilot plugin install kdcllc-skills@kdcllc
```

Or install a single skill with the GitHub CLI (`gh` 2.90 or newer):

```bash
gh skill install kdcllc/skills <skill-name>
```

### OpenAI Codex

```bash
codex plugin marketplace add kdcllc/skills
```

Then install `kdcllc-skills` from the Codex plugin browser.

### Cursor

Open **Customize** in the sidebar, choose **From GitHub Repository**, paste `https://github.com/kdcllc/skills`, and install the `kdcllc-skills` plugin. Teams can add the repo under **Dashboard > Plugins & MCPs > Add Marketplace > Import from Repo**.

## Skills

| Skill (opens its README) | Category | Use when | Install |
| --- | --- | --- | --- |
| [terraform-azure](skills/terraform-azure/) | Azure Terraform | Operator menu for a consumer Azure Terraform repo: naming-convention intake, new module, domain stack, solution stamp, pipeline, remote-state bootstrap, Azure OIDC, or module upgrade. Azure CLI only; stops at `terraform plan`. | `npx skills add kdcllc/skills --skill terraform-azure` |
| [terraform-azure-modules](skills/terraform-azure-modules/) | Azure Terraform | Create or update one reusable module under `modules/<name>/` with `providers.tf` and a validated `name` input rendered by the shared naming module. | `npx skills add kdcllc/skills --skill terraform-azure-modules` |
| [terraform-azure-pipelines](skills/terraform-azure-pipelines/) | Azure Terraform | Copy GitHub Actions, Azure DevOps, or GitLab templates that run fmt, validate, and plan with OIDC; apply and a gated destroy are opt-in. | `npx skills add kdcllc/skills --skill terraform-azure-pipelines` |
| [terraform-azure-upgrade](skills/terraform-azure-upgrade/) | Azure Terraform | Inventory existing modules, bump to bounded azurerm 5.x pins, apply the current HashiCorp schema, and stop at `validate`. | `npx skills add kdcllc/skills --skill terraform-azure-upgrade` |
| [azure-rbac-least-privilege](skills/azure-rbac-least-privilege/) | Azure RBAC | Rank the smallest built-in Azure roles that grant a set of operations, from an offline snapshot; flags roles that can assign roles. | `npx skills add kdcllc/skills --skill azure-rbac-least-privilege` |
| [greek-to-hebrew](skills/greek-to-hebrew/) | Bible study | Trace a New Testament Greek word through the Septuagint to the Old Testament Hebrew behind it, with free web tools, a first-mention study, and a confidence level. Licensed CC BY-SA 4.0. | `npx skills add kdcllc/skills --skill greek-to-hebrew` |
| [agent-kit](skills/agent-kit/) | Agent orchestration | Install the orchestrator/worker/evaluator multi-agent system (seven subagents, `/feature` and `/research` workflows, evaluator gates, optional autonomous loop) compiled for Claude Code, Cursor, GitHub Copilot, and Codex. Run `/agent-kit` once per project; re-run to upgrade. | `npx skills add kdcllc/skills --skill agent-kit` |
| [agent-composer](skills/agent-composer/) | Agent orchestration | Design a custom crew of agents from an interview, write a YAML crew spec, and generate validated Claude Code and Cursor agents plus an orchestrator skill. | `npx skills add kdcllc/skills --skill agent-composer` |
| [orchestration-advisor](skills/orchestration-advisor/) | Agent orchestration | Inspect a project and its workload in one of two modes: a recommended orchestration shape (single agent plus skills by default), with evidence, ruled-out shapes, and a next step; or an audit of an existing orchestration system with a current-vs-recommended comparison. Read-only; installs nothing. | `npx skills add kdcllc/skills --skill orchestration-advisor` |
| [autonomous-parallel-delivery](skills/autonomous-parallel-delivery/) | Agent orchestration | Build a feature with minimal follow-up: take low-risk default decisions reported as Decision/Reason/Other options, delegate to parallel agents where useful, and control token cost without cutting validation. | `npx skills add kdcllc/skills --skill autonomous-parallel-delivery` |
| [software-design](skills/software-design/) | Software design | Detect a repo's stack and hosting, install and ratchet deterministic design gates behind silent hooks, and review critical changes; use for a new project or bounded context, an architecture refactor, a gate failure, or an escaped defect. | `npx skills add kdcllc/skills --skill software-design` |
| [skill-versioning](skills/skill-versioning/) | Skill authoring | Keep each skill in a multi-skill repo on its own version and changelog: record changes under Unreleased, pick the bump, and tag `<name>/vX.Y.Z` releases. | `npx skills add kdcllc/skills --skill skill-versioning` |
| [youtube-download](skills/youtube-download/) | Media | Download YouTube video or audio, metadata, and English transcripts via yt-dlp; Copilot CLI extension with webview UI. | `npx skills add kdcllc/skills --skill youtube-download` |
| [mp3-normalize](skills/mp3-normalize/) | Media | Lossless MP3 loudness normalization with mp3gain; Copilot CLI extension with webview UI. | `npx skills add kdcllc/skills --skill mp3-normalize` |
| [ollama-local-setup](skills/ollama-local-setup/) | Local AI | You want local Ollama models sized to your NVIDIA GPU for coding agents and chat (Page Assist), a model cleanup, or a fix for a broken Ollama setup | `npx skills add kdcllc/skills --skill ollama-local-setup` |
| [business-idea-waitlist](skills/business-idea-waitlist/) | Business | Pick a business idea that fits you, write a dated plan, test demand with a waiting list before building, price the offer, and decide whether to keep going. | `npx skills add kdcllc/skills --skill business-idea-waitlist` |
| [go-to-market-laps](skills/go-to-market-laps/) | Business | Turn an offer with early proof into weekly LAPS (Leads, Appointments, Presentations, Sales) targets, a content calendar, a sales script and a scoreboard. | `npx skills add kdcllc/skills --skill go-to-market-laps` |
| [busy-people-outreach](skills/busy-people-outreach/) | Business | Draft short, specific messages to busy people or your own network, check each draft, and track replies. | `npx skills add kdcllc/skills --skill busy-people-outreach` |

The four Azure Terraform skills link to each other, so install them together:

```bash
npx skills add kdcllc/skills --skill terraform-azure terraform-azure-modules terraform-azure-pipelines terraform-azure-upgrade
```

In Claude Code or Copilot CLI, `/plugin install kdcllc-azure@kdcllc` installs these four plus `azure-rbac-least-privilege`. Operator guides ship inside the skill: [using-the-pack.md](skills/terraform-azure/references/using-the-pack.md) and [deep-dive.md](skills/terraform-azure/references/deep-dive.md).

In Claude Code or Copilot CLI, `/plugin install kdcllc-local-ai@kdcllc` installs `ollama-local-setup`.

In Claude Code or Copilot CLI, `/plugin install kdcllc-business@kdcllc` installs `business-idea-waitlist`, `go-to-market-laps` and `busy-people-outreach`.

`agent-kit` (the AI Orchestration Kit, formerly the private `setup` skill) has its own [README](skills/agent-kit/README.md) and a developer guide under [docs/agent-kit/guide/](docs/agent-kit/guide/README.md). Upgrading from `setup`? Follow the 1.0.0 upgrade notes in its [CHANGELOG](skills/agent-kit/CHANGELOG.md).

## Versions

Each skill is versioned on its own. Its version is `metadata.version` in its `SKILL.md`, its history is the `CHANGELOG.md` next to it, and each release is a git tag named `<skill>/vX.Y.Z` with a matching [GitHub release](https://github.com/kdcllc/skills/releases). To pin a skill to a release:

```bash
npx skills add kdcllc/skills#terraform-azure/v1.0.0 --skill terraform-azure
```

The ref goes after `#`. A tag pins the whole repository at that commit, so run one `npx skills add` per skill when you pin. `npx skills update` re-downloads from the pinned ref, so pinned installs stay on their tag until you re-add with a newer one.

## Repository layout

```text
skills/<name>/                     # one folder per skill
  SKILL.md                         # required: frontmatter (incl. metadata.version) + instructions
  CHANGELOG.md                     # required: per-skill release history
  scripts/  references/  assets/   # optional, loaded on demand
.claude-plugin/marketplace.json    # Claude Code, Copilot CLI, Codex
.cursor-plugin/                    # Cursor marketplace + plugin manifest
skills.sh.json                     # skill groupings on the skills.sh repo page
templates/                         # SKILL.md and CHANGELOG.md starters used by scripts/new-skill.sh
scripts/new-skill.sh               # scaffold a new skill
scripts/validate-skills.sh         # repo, frontmatter, and version checks (also run in CI)
scripts/checks/                    # skill-specific content guards, plus the docs-site guard (site.sh), run by validate-skills.sh
scripts/release-skill.sh           # manual fallback: tag a release the pull request already recorded (bumps too if it did not)
scripts/tag-released-skills.sh     # tag every recorded skill version that has no tag; run by the tag-on-merge workflow
scripts/check-skill-versions.sh    # check a pull request carries the version and dated changelog heading of every skill it changes (run in CI on pull requests)
scripts/agent-kit/                 # agent-kit dogfood installer (self-install.sh)
scripts/site/                      # docs site tooling: build.sh, check-mermaid.sh, hooks.py
docs/index.md                      # docs site home page
docs/skills/                       # docs site pages, one per skill
mkdocs.yml                         # docs site config (MkDocs)
requirements-docs.txt              # pinned docs site build dependencies
docs/agent-kit/                    # agent-kit developer guide, also published on the site (research briefs: _memory/research/) (not shipped)
tests/agent-kit/                   # agent-kit test suites; run-all.sh runs everything
tests/agent-composer/              # agent-composer fixture suite (run.sh; python3, plus PyYAML for most cases)
tests/orchestration-advisor/       # orchestration-advisor script and guard suite (run.sh; bash only)
tests/ollama-local-setup/          # ollama-local-setup script and guard suite (run.sh; bash 4 and GNU tools)
tests/software-design/             # software-design script, guard and replay suite (run.sh; bash, stack tools optional)
tests/release/                     # suite for the release scripts (tagging, version check and status states; run.sh; bash and git only)
tests/site/                        # docs site tooling suite (run.sh; bash, git, and python3)
_memory/                           # agent-kit memory store for this repo (immutable records)
```

## Validate

```bash
bash scripts/validate-skills.sh
npx skills add . --list
claude plugin validate .
```

`validate-skills.sh` also runs every guard in `scripts/checks/`. CI runs the same checks plus the reference [`skills-ref`](https://github.com/agentskills/agentskills/tree/main/skills-ref) validator on every push and pull request. On pull requests CI also runs `scripts/check-skill-versions.sh` against the base branch.

To build the documentation site locally, run `bash scripts/site/build.sh`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to add a new skill, migrate one from another repo, and cut a release.

## License

[MIT](LICENSE), unless a skill's `license` frontmatter field and bundled `LICENSE.txt` say otherwise.
