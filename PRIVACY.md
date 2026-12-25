# Privacy

This policy covers the skills and plugins in [kdcllc/skills](https://github.com/kdcllc/skills), published by King David Consulting LLC.

## What we collect

Nothing. The pack collects no personal data and sends nothing to King David Consulting LLC.

## How the skills work

The skills are instructions that run inside your coding agent. What your agent sends to its model provider is governed by that provider's policy and your settings.

Bundled scripts run on your machine. They call only tools you invoke or install. Some of those tools reach the network, and they follow their vendors' privacy policies.

## Tools by skill

Each line lists the tools and services that the skill's own instructions call for. Which of them are used depends on what you ask for.

- **agent-composer**: `bash`, `python3`, `PyYAML` (installed with `pip` if you accept).
- **agent-kit**: `bash`, `PowerShell`, `git`, `jq`, `npx` (searches and installs skills from `skills.sh`).
- **autonomous-parallel-delivery**: no extra tools; it guides your agent.
- **azure-rbac-least-privilege**: `Node`; `az` if you refresh the role data.
- **business-idea-waitlist**: `python3`. A waiting-list page it builds sends sign-ups to a form service such as `Formspree` or `Getform` only if you configure one; `Google Forms`, `Tally` or `Typeform` are alternatives. You are responsible for the data your sign-up page collects.
- **busy-people-outreach**: `python3`.
- **go-to-market-laps**: `python3`.
- **greek-to-hebrew**: web lookups on `Blue Letter Bible`, `BibleHub`, `STEP Bible`, `studybible.info` and `StudyLight`.
- **mp3-normalize**: `Copilot CLI`, `Node`, `npm` (installs packages on first load), `mp3gain`.
- **ollama-local-setup**: `bash`, `curl`, `git`, `sudo`, `Ollama` (the installer and models are downloaded).
- **orchestration-advisor**: `bash`, `git`, `jq`.
- **skill-versioning**: `bash`, `git`.
- **software-design**: `bash`, `git`, `.NET SDK`, `ruff`, `pyright`, `Node`, `lefthook`, depending on your stack.
- **terraform-azure**: `az`, `Terraform`, `Git`, `bash`, `PowerShell`, `python3`, and optionally `gh` and `glab`.
- **terraform-azure-modules**: `Terraform`; lookups in provider documentation and `Microsoft Learn`.
- **terraform-azure-pipelines**: `Terraform`, run by your own CI service, such as `GitHub Actions`, `Azure DevOps` or `GitLab`.
- **terraform-azure-upgrade**: `Terraform`, `Azure CLI`.
- **youtube-download**: `Copilot CLI`, `Node`, `npm`, `pip`, `yt-dlp` (downloaded from `GitHub`; it connects to `YouTube`).

Installing the pack also uses your installer (for example `npx` or your agent's plugin marketplace), which follows its own policy.

## Local files and telemetry

agent-kit can log agent stops to local files in your repository (`_memory/work/hooks/events.jsonl`). This hook telemetry is off by default and is not sent anywhere.

## Contact

See [SUPPORT.md](SUPPORT.md).
