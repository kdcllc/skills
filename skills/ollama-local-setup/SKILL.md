---
name: ollama-local-setup
description: "Detect the machine's NVIDIA GPU (or lack of one), RAM and disk, then plan, install and tune local Ollama models for both coding agents (Claude Code in VS Code, agent-kit, Codex) and chat (Page Assist, Open WebUI), and diagnose broken setups. Use when the user wants to run local LLMs, asks which Ollama models fit their GPU, wants to set up Page Assist or a local ChatGPT-like chat, wants to point Claude Code or agent-kit at local models, asks which installed models to remove, or hits Ollama errors such as 'Error: EOF' on pull, CPU-only inference, 403 from a browser extension, or a 4k context limit."
license: MIT
compatibility: "Linux with systemd (Ubuntu 22.04+, WSL2 with systemd). bash, curl, git. NVIDIA proprietary driver for GPU tiers. sudo for configure. macOS and AMD GPUs are detected and planned as CPU, not tuned."
metadata:
  version: "0.1.1"
  argument-hint: "optional: profile (all|code|chat), a project folder to bootstrap, or a symptom to diagnose"
---

# Ollama local setup (`ollama-local-setup`)

Turns "what do I have?" into a working local model stack: one plan for coding agents and chat, sized to the GPU, RAM and disk, with the Ollama server tuned to match. Every script is read-only unless its name says it changes something, and every change asks first.

## When to use

- "Set up local models", "which Ollama models fit my GPU / laptop", "install models for coding and chat".
- Setting up Page Assist or another local chat UI on Ollama.
- Pointing the Claude Code VS Code extension, the CLI, or agent-kit at local Ollama models.
- "Which models should I remove?" for an existing Ollama install.
- Ollama failures: `Error: EOF` on pull, models running on CPU, `llama-server binary not found`, 403 from an extension, truncated answers from a 4096-token context.
- Claude Code on local models interrupting its own turns with "auto mode unavailable" messages (see [Known issues](#known-issues)).

## When not to use

- Cloud models only, or hosted APIs.
- AMD ROCm, Apple MLX tuning, multi-GPU servers, or building llama.cpp from source. The scripts detect these and plan conservatively; they do not tune them.
- Fine-tuning or creating custom Modelfiles.

## Scripts

All live in `scripts/` (run with `bash`). `lib.sh` is shared and not run directly. The model table is data in [assets/model-tiers.tsv](assets/model-tiers.tsv); change models there, not in the scripts.

| Script | Changes things? | Purpose |
| --- | --- | --- |
| `detect-hardware.sh [--human]` | no | GPU vendor/name/VRAM/compute capability/driver, RAM, hybrid graphics, Ollama version, runner health, models folder, free disk |
| `plan-models.sh [--profile all\|code\|chat] [--with-vision] [--no-reasoning] [--use ROLE=TAG] [--vram N --ram N] [--kv]` | no | Picks the tier and one model per role, server settings, download size, disk check |
| `configure-ollama.sh [--install\|--update] [--page-assist] [--context N] [--force] [--dry-run]` | yes, sudo | Installs/repairs Ollama, writes the drop-in `50-ollama-local-setup.conf`, restarts only when no pull is running (unless `--force`), verifies CUDA; stops with "could not plan…" when the plan fails (run `plan-models.sh` to see why) |
| `install-models.sh [plan options] [--dry-run]` | yes | Pulls missing models, reuses equivalent tags with `ollama cp`, clears stale `-partial` files, retries, checks `tools` capability; exits non-zero when `ollama cp` cannot re-tag a model ("could not tag …") |
| `audit-models.sh [plan options] [--keep TAG] [--apply [--yes]]` | only with `--apply` | Keep / optional / untag / remove table for installed models, and the `ollama rm` command; stops with "could not plan…" when the plan fails (run `plan-models.sh` to see why) |
| `doctor.sh [--model TAG]` | no | Ordered diagnosis with one fix per problem |
| `bootstrap-project.sh <dir> [--model T --fast T] [--no-agent-kit]` | yes | New project for the Claude Code VS Code extension on Ollama, rendered from [assets/project-template/](assets/project-template/), with agent-kit staged |

Roles: `code` (Claude Code main model, agent-kit frontier and light), `fast` (agent-kit terminal tier, Claude Code Haiku slot), `chat` (Page Assist default), `reasoning` (thinking model), `vision` (optional; chat models already take images), `embed` (RAG embeddings).

## Procedure

1. **Detect.** Run `bash scripts/detect-hardware.sh --human` and show the user the summary. If `GPU_VENDOR` is `nvidia-no-driver`, stop and give the driver fix from [references/troubleshooting.md](references/troubleshooting.md) before planning.
2. **Ask what it is for**, only if the request did not say: coding agents, chat, or both (`--profile code|chat|all`, default `all`). Ask whether they want a separate image model (`--with-vision`). Do not ask about anything the plan settles.
3. **Plan.** Run `bash scripts/plan-models.sh` with those options and show the table. Explain the tier in one line (for example "12 GiB GPU and 62 GiB RAM: tier v12, the 35B MoE runs with its experts in RAM"). If the disk check fails, go to step 6 first.
4. **Confirm before changing anything.** State the download size, that `configure-ollama.sh` uses sudo and restarts Ollama, and any models that will be re-tagged instead of downloaded. Wait for a yes.
5. **Configure.** Run `bash scripts/configure-ollama.sh` with the same plan options. Add `--install` when Ollama is missing or `detect` showed `LLAMA_SERVER=missing`. Add `--page-assist` only when the user disabled Page Assist's automatic CORS fix or uses another extension that gets 403s. If it reports `library=` other than `CUDA` on an NVIDIA machine, run `doctor.sh` before pulling. If it stops with "sudo needs a password but there is no terminal", ask the user to run the same command in their own terminal.
6. **Free space if needed.** Run `bash scripts/audit-models.sh` (same plan options) and show its table. Only run it with `--apply` after the user approves the exact list; add `--keep TAG` for anything they want to keep.
7. **Install models.** Run `bash scripts/install-models.sh` (same plan options). It can take a long time: run it in the foreground with a long timeout, or ask the user to run it in their own terminal. Never restart Ollama while it runs. If it reports that the models' blobs folder needs sudo and there is no terminal, ask the user to run it in their own terminal.
8. **Set up the clients** the user asked for:
   - Chat in the browser: [references/page-assist.md](references/page-assist.md).
   - Claude Code in VS Code, the CLI, or agent-kit: [references/claude-code-vscode.md](references/claude-code-vscode.md). For a new project run `bash scripts/bootstrap-project.sh <dir>`; it takes the plan's `code` and `fast` models unless `--model`/`--fast` are given.
9. **Verify.** Run `bash scripts/doctor.sh`. Then have the user run `ollama run <code model> --verbose "write fizzbuzz in rust"` on AC power and report the eval rate, and `ollama ps` to see the CPU/GPU split.
10. **Report** the plan that was applied (tier, models per role, settings), what was removed, and the one next step for their client.

When the user arrives with a symptom instead of a setup request, start at `doctor.sh`, fix from the top down, and use [references/troubleshooting.md](references/troubleshooting.md).

## Rules

- Never restart or reinstall Ollama while a pull is running. Interrupted pulls leave `-partial` files that make the next pull fail instantly with `Error: EOF`. The scripts check for this; do not bypass it with `--force` unless the user confirms no download is running.
- Never set `num_gpu` (in a Modelfile, an API option or the environment). It disables llama.cpp's expert-to-RAM placement that makes MoE models fast on small GPUs.
- Never edit the user's own `override.conf`. Settings go in `50-ollama-local-setup.conf`. If `configure-ollama.sh` warns that another drop-in sets the same keys, tell the user; that file loads later and wins.
- Never delete model blobs by hand. Remove models with `ollama rm` (via `audit-models.sh`). The only files the scripts delete directly are stale `-partial` downloads.
- Do not recommend `:cloud` models or Ollama web search as local; they send prompts off the machine. Mention it when the user asks for stronger judgement models.
- Treat the speeds and model choices in [references/model-tiers.md](references/model-tiers.md) as starting points: measure on the user's machine.
- Keep the user's existing models unless they approve removal. An installed tag that is an alias of a planned tag (for example `qwen3.5:latest` for `qwen3.5:9b`) is reused with `ollama cp`, never downloaded again.

## Known issues

- **Claude Code prints "auto mode unavailable" in the middle of a turn.** With `ANTHROPIC_BASE_URL` pointing at Ollama, Claude Code's auto-mode safety classifier runs on the local model, and on a slow GPU it times out. Claude Code then injects the message inside the running turn, which breaks the agent's flow instead of reporting the problem once. Fix: set `CLAUDE_CODE_AUTO_MODE_SERVER=0` in the project's Claude Code environment, which turns the auto-mode server off. Put it in `.claude/settings.local.json` under `env` (read by the CLI and the extension) and, for the VS Code extension, in `.vscode/settings.json` under `claudeCode.environmentVariables`. Snippets for both are in [references/troubleshooting.md](references/troubleshooting.md#claude-code-auto-mode-unavailable-mid-turn).

## Quality checklist

- [ ] The plan shown to the user matches the detected GPU, RAM and disk (or the what-if values they gave).
- [ ] Nothing changed before the user confirmed the download size and the sudo restart.
- [ ] `doctor.sh` reports no problems, or each remaining one is explained.
- [ ] On NVIDIA machines the journal shows `library=CUDA` and `OLLAMA_CONTEXT_LENGTH` is at least 32768 (65536 for coding agents).
- [ ] Every planned `code`, `fast` and `chat` model lists the `tools` capability.
- [ ] Removals were approved item by item.
- [ ] The user knows which model to pick in each client (Page Assist default and embedding model, Claude Code main and fast).
