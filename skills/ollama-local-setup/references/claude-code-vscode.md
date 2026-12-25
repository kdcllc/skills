# Claude Code (VS Code extension and CLI) and agent-kit on Ollama

Ollama (0.14+) serves an Anthropic-compatible Messages API at `http://localhost:11434`, so Claude Code runs on local models by changing environment variables. The VS Code extension bundles the same engine as the CLI: same settings files, skills, slash commands and `.claude/agents/*.md`.

## Quickest path

```bash
bash scripts/bootstrap-project.sh ~/src/my-app          # models from the plan
code ~/src/my-app                                        # Claude panel → /status
```

`bootstrap-project.sh` renders [../assets/project-template/](../assets/project-template/) into the project, smoke-tests a tool call through `/v1/messages`, copies agent-kit into `.claude/skills/agent-kit`, and makes the first commit. Re-running keeps existing files unless `--force` (which writes `.bak` copies).

## What the project files do

| File | Read by | Purpose |
| --- | --- | --- |
| `.claude/settings.local.json` (`env`) | CLI and extension | main source of the Ollama variables; gitignored |
| `.vscode/settings.json` | extension | `claudeCode.disableLoginPrompt`, `claudeCode.environmentVariables`, `claudeCode.selectedModel` |
| `scripts/claude-local` | terminal | runs `claude` with the same env; `scripts/claude-local code` opens VS Code with it exported (fallback when the extension shows a login screen) |
| `CLAUDE.md` | the agent | local-model working rules and the agent-kit model tags |

Variables: `ANTHROPIC_BASE_URL` (no `/v1`), `ANTHROPIC_AUTH_TOKEN=ollama`, `ANTHROPIC_API_KEY=""`, `ANTHROPIC_MODEL`, `ANTHROPIC_DEFAULT_{OPUS,FABLE,SONNET}_MODEL` = code model, `ANTHROPIC_DEFAULT_HAIKU_MODEL` = fast model (also background tasks; unmapped it returns 404), `CLAUDE_CODE_SUBAGENT_MODEL` = code model, `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`.

`ANTHROPIC_BASE_URL` is session-wide: one session cannot send some subagents to Anthropic and others to Ollama.

## agent-kit answers

In `orchestration-kit.answers.json`, under `models."claude-code"`:

| Key | Value |
| --- | --- |
| `frontier`, `light`, `loop_chain` | plan `code` model |
| `fast` | plan `fast` model |
| `frontier_alt_family` | plan `code` model, with `arbiter_same_family: true` |
| `alt_family` | a different installed model (for example `glm-4.7-flash`); never equal to `light` (emit warns) |

The live source for "verify every ID" is `ollama list`. To change pins later, edit the answers and run `bash .claude/skills/agent-kit/bin/emit.sh --answers orchestration-kit.answers.json --upgrade --dry-run`, then without `--dry-run`. Local models misreport their own names, so `model_check: MISMATCH` lines are expected noise.

## Working habits

- Open the project folder itself so the extension finds `.claude/` and `.vscode/`.
- One conversation per task; 64k context compacts quickly.
- @-mention files instead of letting the agent read whole trees.
- Watch `ollama ps` and `nvidia-smi` in a split terminal; work on AC power.

## Limits

- Judgement roles (orchestrator, evaluator, diagnostician) are the weak point of 3B-active MoE models. Review final verdicts, or pin those roles to an Ollama `:cloud` model (off-machine).
- Hosted WebSearch does not work on local models.
- Cursor cannot reach `localhost` models (its requests go through Cursor's servers). Codex CLI works with `oss_provider = "ollama"`; Copilot in VS Code works through BYOK with fragile subagent pins.
