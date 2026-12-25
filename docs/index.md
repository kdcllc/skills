# kdcllc skills

A single home for the [Agent Skills](https://agentskills.io) published by [King David Consulting LLC](https://kingdavidconsulting.com). Every skill lives in `skills/<name>/` and follows the open `SKILL.md` format, so the same folder installs into Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI, and any other agent that supports skills.

Pick a skill from the [catalog](#skills), install it in your project folder, then ask your agent for the task in plain words, or name the skill ("Use skill agent-kit ...").

!!! tip "Featured: agent-kit"
    [agent-kit](skills/agent-kit/index.md) installs an orchestrator/worker/evaluator multi-agent system into your project, with `/feature` and `/research` workflows, evaluator gates, and an optional autonomous loop. Start with the [overview](skills/agent-kit/index.md), then read the [feature workflow](skills/agent-kit/feature-workflow.md).

!!! tip "Need help adopting agent-kit?"
    [Join the waitlist](https://kingdavidconsulting.com/agent-kit) or see the options [for teams](teams.md).

## How skills work

```mermaid
flowchart TD
    A1["skills.sh: npx skills add kdcllc/skills"] --> F
    A2["Claude Code: /plugin marketplace add kdcllc/skills"] --> F
    A3["Copilot CLI: copilot plugin marketplace add kdcllc/skills<br/>or gh skill install kdcllc/skills"] --> F
    A4["Cursor: From GitHub Repository"] --> F
    A5["Codex: codex plugin marketplace add kdcllc/skills"] --> F
    F["Skill folder in the agent's skills directory"] --> L{"Request matches the skill's description,<br/>or you name the skill?"}
    L -->|yes| S["Agent loads SKILL.md"]
    L -->|no| N["Skill stays unloaded"]
    S --> R["Agent uses the skill's scripts/ and references/"]
```

## Install

=== "skills.sh"

    Works with any agent.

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

=== "Claude Code"

    ```text
    /plugin marketplace add kdcllc/skills
    /plugin install kdcllc-skills@kdcllc
    ```

=== "GitHub Copilot"

    Copilot CLI reads the same marketplace:

    ```bash
    copilot plugin marketplace add kdcllc/skills
    copilot plugin install kdcllc-skills@kdcllc
    ```

    Or install a single skill with the GitHub CLI (`gh` 2.90 or newer):

    ```bash
    gh skill install kdcllc/skills <skill-name>
    ```

=== "OpenAI Codex"

    ```bash
    codex plugin marketplace add kdcllc/skills
    ```

    Then install `kdcllc-skills` from the Codex plugin browser.

=== "Cursor"

    Open **Customize** in the sidebar, choose **From GitHub Repository**, paste `https://github.com/kdcllc/skills`, and install the `kdcllc-skills` plugin. Teams can add the repo under **Dashboard > Plugins & MCPs > Add Marketplace > Import from Repo**.

## Skills

### Azure Terraform

Azure Terraform modules, one-stack-per-domain environments, CI pipelines, and azurerm 5.x upgrades. Azure CLI only; stops at plan.

| Skill | What it does |
| --- | --- |
| [terraform-azure](skills/terraform-azure.md) | Operator menu for a consumer Azure Terraform repo: naming-convention intake, new module, domain stack, solution stamp, pipeline, remote-state bootstrap, Azure OIDC, or module upgrade. |
| [terraform-azure-modules](skills/terraform-azure-modules.md) | Create or update one reusable module under `modules/<name>/` with `providers.tf` and a validated `name` input rendered by the shared naming module. |
| [terraform-azure-pipelines](skills/terraform-azure-pipelines.md) | Copy GitHub Actions, Azure DevOps, or GitLab templates that run fmt, validate, and plan with OIDC. |
| [terraform-azure-upgrade](skills/terraform-azure-upgrade.md) | Inventory existing modules and bump to bounded azurerm 5.x pins; stops at `validate`. |

### Azure RBAC

Least-privilege Azure built-in role recommendations from an offline snapshot of role definitions and provider operations.

| Skill | What it does |
| --- | --- |
| [azure-rbac-least-privilege](skills/azure-rbac-least-privilege.md) | Rank the smallest built-in Azure roles that grant a set of operations; flags roles that can assign roles. |

### Bible study

Original-language Bible word studies with free web tools: NT Greek through the Septuagint to OT Hebrew.

| Skill | What it does |
| --- | --- |
| [greek-to-hebrew](skills/greek-to-hebrew.md) | Trace a New Testament Greek word through the Septuagint to the Old Testament Hebrew behind it. |

### Agent orchestration

The AI Orchestration Kit and companion skills for designing, advising on, and running multi-agent work.

| Skill | What it does |
| --- | --- |
| [agent-kit](skills/agent-kit/index.md) (featured) | Install the orchestrator/worker/evaluator multi-agent system for Claude Code, Cursor, GitHub Copilot, and Codex. |
| [agent-composer](skills/agent-composer.md) | Design a custom crew of agents from an interview and generate validated Claude Code and Cursor agents plus an orchestrator skill. |
| [orchestration-advisor](skills/orchestration-advisor.md) | Recommend an orchestration shape for a project, or audit an existing one. Read-only; installs nothing. |
| [autonomous-parallel-delivery](skills/autonomous-parallel-delivery.md) | Build a feature with minimal follow-up questions, parallel agents where useful, and controlled token cost. |

### Software design

Deterministic design gates for .NET, Python and TypeScript behind silent hooks for Claude Code, Cursor, Copilot and git.

| Skill | What it does |
| --- | --- |
| [software-design](skills/software-design.md) | Detects stack and hosting, installs deterministic design gates behind silent hooks for Claude Code, Cursor, Copilot and git, and reviews critical changes. |

### Skill authoring

Tools for maintaining multi-skill repositories: per-skill versions, changelogs, and releases.

| Skill | What it does |
| --- | --- |
| [skill-versioning](skills/skill-versioning.md) | Keep each skill on its own version and changelog; pick the bump and tag `<name>/vX.Y.Z` releases. |

### Media

YouTube downloads and transcripts, lossless MP3 loudness normalization; Copilot CLI extensions.

| Skill | What it does |
| --- | --- |
| [youtube-download](skills/youtube-download.md) | Download YouTube video or audio, metadata, and English transcripts via yt-dlp. |
| [mp3-normalize](skills/mp3-normalize.md) | Lossless MP3 loudness normalization with mp3gain. |

### Local AI

Local LLMs on Ollama: hardware detection, model plans for coding agents and chat, server tuning, cleanup and diagnosis.

| Skill | What it does |
| --- | --- |
| [ollama-local-setup](skills/ollama-local-setup.md) | Size local Ollama models to your NVIDIA GPU for coding agents and chat, clean up models, or fix a broken setup. |

### Business

Test a business idea with a waiting list, run a weekly LAPS sales and content rhythm, and write outreach that busy people answer.

| Skill | What it does |
| --- | --- |
| [business-idea-waitlist](skills/business-idea-waitlist.md) | Pick a business idea, write a dated plan, test demand with a waiting list and decide whether to keep going. |
| [go-to-market-laps](skills/go-to-market-laps.md) | Work a revenue goal back to weekly LAPS targets, plan content and a sales script, and find the leaking step. |
| [busy-people-outreach](skills/busy-people-outreach.md) | Draft short, specific messages to busy people and to your own network, and check each draft. |
