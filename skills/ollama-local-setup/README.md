# ollama-local-setup

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/ollama-local-setup)

Detects your NVIDIA GPU (or lack of one), RAM and disk, then plans, installs and tunes local Ollama models for both coding agents (Claude Code in VS Code, agent-kit) and chat (Page Assist, Open WebUI). It also audits which installed models to remove and diagnoses broken setups such as `Error: EOF` on pull or models silently running on the CPU.

## Install

```bash
npx skills add kdcllc/skills --skill ollama-local-setup
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills ollama-local-setup` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#ollama-local-setup/vX.Y.Z --skill ollama-local-setup` ([releases](https://github.com/kdcllc/skills/releases)) |
| Claude Code / Copilot CLI (local AI bundle) | `/plugin install kdcllc-local-ai@kdcllc` (ollama-local-setup only) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask your agent, for example:

- "Set up local Ollama models for coding and chat on this laptop."
- "Which Ollama models fit my GPU, and which installed ones should I remove?"
- "Set up Page Assist with local models."
- "Bootstrap ~/src/my-app for Claude Code in VS Code on Ollama with agent-kit."
- "`ollama pull` fails with Error: EOF" or "Ollama is only using my CPU."

The scripts also run on their own:

```bash
bash scripts/detect-hardware.sh --human
bash scripts/plan-models.sh                  # what fits; --profile code|chat, --with-vision
bash scripts/configure-ollama.sh             # sudo: drop-in settings, safe restart
bash scripts/install-models.sh               # pulls, reuses aliases, cleans stale partials
bash scripts/audit-models.sh                 # keep/remove table
bash scripts/doctor.sh                       # ordered diagnosis with fixes
bash scripts/bootstrap-project.sh ~/src/app  # Claude Code + agent-kit project
```

Example plan for a 12 GB RTX 4000 Ada laptop with 62 GiB RAM (tier `v12`): `qwen3.6:35b` for code and chat, `qwen3.5:9b` fast tier, `gpt-oss:20b` reasoning, `nomic-embed-text` embeddings, 64k context.

## Requirements

- Linux with systemd (Ubuntu 22.04+ or WSL2 with systemd) for the configure step; bash, curl, git; sudo.
- NVIDIA proprietary driver for GPU tiers. CPU-only machines get CPU tiers. AMD and Apple Silicon are detected and planned as CPU.
- Disk for the models (the plan reports the download size and keeps 20 GB headroom).

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [references/model-tiers.md](references/model-tiers.md) — which models per tier, and why
- [references/troubleshooting.md](references/troubleshooting.md) — symptoms and fixes
- [CHANGELOG.md](CHANGELOG.md) — release history
