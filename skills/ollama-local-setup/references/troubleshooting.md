# Troubleshooting

Run `bash scripts/doctor.sh` first. It checks in this order because problems cascade: an incomplete install breaks GPU discovery, which makes pulls and inference fail in confusing ways.

| Symptom | Cause | Fix |
| --- | --- | --- |
| `ollama pull` prints `pulling manifest` then `Error: EOF` within a second | leftover `-partial` files from an interrupted pull (often a restart mid-download) | `bash scripts/install-models.sh` (cleans stale partials), or stop pulls and `sudo find <models>/blobs -name '*-partial*' -delete`; then pull again |
| Same `EOF`, no partial files | registry reply cut off: VPN, proxy, HTTPS inspection, DNS | `doctor.sh` step 5 registry check; try another network |
| `max retries exceeded: EOF` part-way through a download | network between you and the CDN | run the same pull again; it resumes |
| Journal: `llama-server binary not found`; `inference compute … library=cpu`; `total_vram="0 B"` | incomplete Ollama update (lib folder missing files) | `bash scripts/configure-ollama.sh --install` — stops Ollama, removes `/usr/local/lib/ollama`, reinstalls; models are kept |
| `systemctl edit ollama` saved nothing | text pasted below the "Lines below this comment will be discarded" marker | the skill writes its own drop-in with `sudo tee`; never paste into the template's lower half |
| Drop-in contains `###` lines or no `[Service]` | template text saved into the file | rewrite it; `doctor.sh` step 2 flags it |
| Settings ignored | `override.conf` sets the same key and loads after `50-ollama-local-setup.conf` | remove the duplicate lines from `override.conf` |
| Replies cut off, agent forgets the task | context still 4096 | `systemctl show ollama --property=Environment` must show `OLLAMA_CONTEXT_LENGTH`; re-run `configure-ollama.sh` |
| Under 10 tokens/s on a GPU tier | battery power, model swapping, `num_gpu` set, experts swapped to disk | plug in; `ollama ps` should show one big model; remove `num_gpu`; `sudo sysctl vm.swappiness=10` |
| `prime-select query` says `intel` | NVIDIA GPU powered off on a hybrid laptop | `sudo prime-select on-demand` and reboot |
| `nvidia-smi` fails but `lspci` shows NVIDIA | no proprietary driver | `sudo ubuntu-drivers install` and reboot |
| Page Assist: 403 when sending | extension origin rejected (CORS fix off, or non-localhost URL) | `bash scripts/configure-ollama.sh --page-assist` |
| Claude Code: 404 `model not found: claude-…` | an alias or background task not mapped to an Ollama tag | set every `ANTHROPIC_DEFAULT_*_MODEL`; test with `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` |
| Claude Code: "auto mode unavailable" messages appear inside a running turn | auto-mode safety classifier runs on the local model and times out on a slow GPU | set `CLAUDE_CODE_AUTO_MODE_SERVER=0` in the project env; see [below](#claude-code-auto-mode-unavailable-mid-turn) |
| VS Code extension shows the Anthropic login | extension build ignoring settings env | restart VS Code; else `scripts/claude-local code` |
| Two `ollama serve` processes | a manual `ollama serve` beside the service | stop the manual one (`pgrep -a ollama`) |
| CUDA toolkit (`nvcc`) older than the driver | irrelevant to Ollama | Ollama ships its own CUDA runtime; only the driver matters |

## Claude Code: "auto mode unavailable" mid-turn

**Symptom.** While Claude Code works on a local model, messages saying auto mode is unavailable show up inside the running turn, not as a separate notice, and the agent loses its thread.

**Cause.** In auto mode Claude Code checks actions with a safety classifier. When `ANTHROPIC_BASE_URL` points at Ollama, that check runs on the local model too, and on a slow or small GPU it times out.

**Fix.** Set `CLAUDE_CODE_AUTO_MODE_SERVER=0` to turn the auto-mode server off, then restart the Claude Code session (reload the VS Code window for the extension).

Project `.claude/settings.local.json` (CLI and extension), added to the existing `env` block:

```json
{
  "env": {
    "CLAUDE_CODE_AUTO_MODE_SERVER": "0"
  }
}
```

VS Code `.vscode/settings.json` (extension), added to the existing `claudeCode.environmentVariables` list:

```json
{
  "claudeCode.environmentVariables": [
    { "name": "CLAUDE_CODE_AUTO_MODE_SERVER", "value": "0" }
  ]
}
```

For a one-off terminal session, `CLAUDE_CODE_AUTO_MODE_SERVER=0 claude` (or export it before `scripts/claude-local`) does the same.

## macOS and Windows

`configure-ollama.sh` is Linux-only. On macOS set the same variables with `launchctl setenv NAME value` and restart the Ollama app; on Windows set them as user environment variables and restart Ollama from the tray. The model plan and audit work anywhere Ollama runs.
