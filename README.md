# kdcllc skills

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills)
[![Validate](https://github.com/kdcllc/skills/actions/workflows/validate.yml/badge.svg)](https://github.com/kdcllc/skills/actions/workflows/validate.yml)

**A pack of agent skills for agent orchestration, Azure and Terraform, software design, local AI, business, Bible study and media, for Claude Code, Cursor, GitHub Copilot, Codex and other agents that support skills.**

**[Need help adopting agent-kit? Join the waitlist](https://kingdavidconsulting.com/agent-kit)**

## What's in the pack

### Agent orchestration

- [agent-kit](skills/agent-kit/README.md): install an orchestrator, worker and evaluator multi-agent system into your project.
- [agent-composer](skills/agent-composer/README.md): design a custom crew of agents from an interview and generate the agent files.
- [orchestration-advisor](skills/orchestration-advisor/README.md): inspect a project, then recommend an orchestration shape or audit the one you have; read-only.
- [autonomous-parallel-delivery](skills/autonomous-parallel-delivery/README.md): build features with few follow-up questions, parallel agents and controlled token cost.

### Azure Terraform

- [terraform-azure](skills/terraform-azure/README.md): guided operating process for a Terraform Azure repo, from naming to pipelines; stops at plan.
- [terraform-azure-modules](skills/terraform-azure-modules/README.md): create or update a reusable Azure Terraform module.
- [terraform-azure-pipelines](skills/terraform-azure-pipelines/README.md): CI pipelines that fmt, validate and plan with OIDC on GitHub Actions, Azure DevOps or GitLab CI.
- [terraform-azure-upgrade](skills/terraform-azure-upgrade/README.md): upgrade existing modules to the current bounded azurerm 5.x schema and version pins.

Domain bundle (Claude Code or Copilot CLI), with Azure RBAC below: `/plugin install kdcllc-azure@kdcllc`

### Azure RBAC

- [azure-rbac-least-privilege](skills/azure-rbac-least-privilege/README.md): recommend the least-privilege built-in Azure roles for the operations you need, from an offline snapshot.

### Software design

- [software-design](skills/software-design/README.md): deterministic design gates for .NET, Python and TypeScript repos, plus review of critical changes.

### Skill authoring

- [skill-versioning](skills/skill-versioning/README.md): give each skill in a multi-skill repo its own version, changelog and release tag.

### Local AI

- [ollama-local-setup](skills/ollama-local-setup/README.md): plan, install, tune and diagnose local Ollama models for your GPU, for coding agents and chat.

Domain bundle (Claude Code or Copilot CLI): `/plugin install kdcllc-local-ai@kdcllc`

### Business

- [business-idea-waitlist](skills/business-idea-waitlist/README.md): pick a business idea, test demand with a waiting list, price it and decide whether to keep going.
- [go-to-market-laps](skills/go-to-market-laps/README.md): turn early proof into a weekly sales and content rhythm with LAPS targets and a scoreboard.
- [busy-people-outreach](skills/busy-people-outreach/README.md): write short, specific messages that busy people answer, and track replies.

Domain bundle (Claude Code or Copilot CLI): `/plugin install kdcllc-business@kdcllc`

### Bible study

- [greek-to-hebrew](skills/greek-to-hebrew/README.md): trace a New Testament Greek word through the Septuagint to possible Old Testament Hebrew equivalents (CC BY-SA 4.0).

### Media

- [youtube-download](skills/youtube-download/README.md): download YouTube video or audio, metadata and English transcripts.
- [mp3-normalize](skills/mp3-normalize/README.md): lossless MP3 loudness normalization with mp3gain.

## Featured: agent-kit

[agent-kit](skills/agent-kit/README.md) gives your coding agent orchestrator, worker and evaluator agents with evaluator gates, and installs into Claude Code, Cursor, GitHub Copilot and Codex.

![Replay of a real agent-kit /feature run, shown as a terminal-style animation](docs/assets/agent-kit-hero.gif)

## Install

The plugin options install the whole pack. Each skill's README lists every way to install it, example prompts, `## Use it` walkthroughs, and what it needs on your machine.

### Any agent (skills.sh)

```bash
# See what's in the repo
npx skills add kdcllc/skills --list

# Install everything
npx skills add kdcllc/skills

# Install one skill
npx skills add kdcllc/skills --skill <skill-name>
npx skills add kdcllc/skills@<skill-name>

# For example
npx skills add kdcllc/skills --skill agent-kit
```

Add `-g` to install for your user instead of the current project, and `-a <agent>` to target a specific agent. See the [Skills CLI docs](https://github.com/vercel-labs/skills). After installing, ask your agent for the task in plain words, or name the skill ("Use skill agent-kit …").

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

### Related skills

The four Azure Terraform skills link to each other, so install them together:

```bash
npx skills add kdcllc/skills --skill terraform-azure terraform-azure-modules terraform-azure-pipelines terraform-azure-upgrade
```

The `kdcllc-azure` bundle adds `azure-rbac-least-privilege` to these four. Operator guides ship inside the skill: [using-the-pack.md](skills/terraform-azure/references/using-the-pack.md) and [deep-dive.md](skills/terraform-azure/references/deep-dive.md).

`agent-kit` (the AI Orchestration Kit, formerly the private `setup` skill) has its own [README](skills/agent-kit/README.md) and a developer guide under [docs/agent-kit/guide/](docs/agent-kit/guide/README.md). Upgrading from `setup`? Follow the 1.0.0 upgrade notes in its [CHANGELOG](skills/agent-kit/CHANGELOG.md).

## Free forever

The pack is [MIT licensed](LICENSE) and stays free. Paid help is services around it: see [commercial options](COMMERCIAL.md) and [support options](SUPPORT.md). The [case studies](https://kdcllc.github.io/skills/case-studies/) ([source](docs/case-studies/index.md)) show agent-kit on real projects, in aggregate figures. The [Used by](https://kdcllc.github.io/skills/used-by/) page ([source](docs/used-by.md)) lists the public repositories that use agent-kit and features those that opted in.

## Data and privacy

The pack collects no personal data and sends nothing to King David Consulting LLC. Bundled scripts run on your machine, and the tools they call follow their vendors' policies. Read the [privacy policy](PRIVACY.md).

For the Claude plugin directory, `scripts/directory/` builds a plugin folder that CI publishes to the `claude-directory` branch.

## About

A single home for the [Agent Skills](https://agentskills.io) published by [King David Consulting LLC](https://kingdavidconsulting.com). Every skill lives in `skills/<name>/` and follows the open `SKILL.md` format, so the same folder installs into Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI, and any other agent that supports skills.

The [documentation site](https://kdcllc.github.io/skills/) has a page for every skill, with diagrams of how each one works.

## Versions

Each skill is versioned on its own. Its version is `metadata.version` in its `SKILL.md`, its history is the `CHANGELOG.md` next to it, and each release is a git tag named `<skill>/vX.Y.Z` with a matching [GitHub release](https://github.com/kdcllc/skills/releases). To pin a skill to a release:

```bash
npx skills add kdcllc/skills#terraform-azure/v1.0.0 --skill terraform-azure
```

The ref goes after `#`. A tag pins the whole repository at that commit, so run one `npx skills add` per skill when you pin. `npx skills update` re-downloads from the pinned ref, so pinned installs stay on their tag until you re-add with a newer one. [SUPPORT.md](SUPPORT.md#supported-versions) says which release lines are supported.

## Repository layout

```text
skills/<name>/                     # one folder per skill
  SKILL.md                         # required: frontmatter (incl. metadata.version) + instructions
  CHANGELOG.md                     # required: per-skill release history
  scripts/  references/  assets/   # optional, loaded on demand
.claude-plugin/marketplace.json    # Claude Code, Copilot CLI, Codex
.cursor-plugin/                    # Cursor marketplace + plugin manifest
skills.sh.json                     # skill groupings on the skills.sh repo page
COMMERCIAL.md                      # free and paid options
SUPPORT.md                         # free support, security reports, supported versions
PRIVACY.md                         # privacy policy: no data collected; tools per skill
.github/FUNDING.yml                # sponsor button funding sources
.github/workflows/claude-directory.yml  # publishes the directory build to the claude-directory branch
.github/workflows/adopters.yml     # weekly refresh of the "Used by" data; opens a pull request when it changes
templates/                         # SKILL.md and CHANGELOG.md starters used by scripts/new-skill.sh
scripts/new-skill.sh               # scaffold a new skill
scripts/validate-skills.sh         # repo, frontmatter, and version checks (also run in CI)
scripts/checks/                    # skill-specific content guards, plus the docs-site guard (site.sh) and the commercial-surfaces guard (commercial.sh), run by validate-skills.sh
scripts/release-skill.sh           # manual fallback: tag a release the pull request already recorded (bumps too if it did not)
scripts/tag-released-skills.sh     # tag every recorded skill version that has no tag; run by the tag-on-merge workflow
scripts/check-skill-versions.sh    # check a pull request carries the version and dated changelog heading of every skill it changes (run in CI on pull requests)
scripts/adopters/                  # adopters refresh script (refresh.py) and its data contract and setup (README.md)
scripts/agent-kit/                 # agent-kit dogfood installer (self-install.sh)
scripts/site/                      # docs site tooling: build.sh, check-mermaid.sh, hooks.py
scripts/demo/                      # script that generates the plugin icon
scripts/directory/                 # Claude plugin directory build (build.sh, plugin.json, listing README)
docs/index.md                      # docs site home page
docs/skills/                       # docs site pages, one per skill
docs/case-studies/                 # agent-kit case studies and their methodology
docs/assets/                       # images, including the README hero GIF and the plugin icon
docs/data/                         # generated "Used by" data (adopters.json) and the opt-out list
mkdocs.yml                         # docs site config (MkDocs)
requirements-docs.txt              # pinned docs site build dependencies
docs/agent-kit/                    # agent-kit developer guide, also published on the site (research briefs: _memory/research/) (not shipped)
tests/adopters/                    # adopters tooling suite (run.sh; python3 and PyYAML, offline)
tests/agent-kit/                   # agent-kit test suites; run-all.sh runs everything
tests/agent-composer/              # agent-composer fixture suite (run.sh; python3, plus PyYAML for most cases)
tests/orchestration-advisor/       # orchestration-advisor script and guard suite (run.sh; bash only)
tests/ollama-local-setup/          # ollama-local-setup script and guard suite (run.sh; bash 4 and GNU tools)
tests/software-design/             # software-design script, guard and replay suite (run.sh; bash, stack tools optional)
tests/release/                     # suite for the release scripts (tagging, version check and status states; run.sh; bash and git only)
tests/site/                        # docs site tooling suite (run.sh; bash, git, and python3)
tests/commercial/                  # commercial surfaces guard suite (run.sh; bash only)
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
