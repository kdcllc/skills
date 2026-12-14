# ollama-local-setup

Detects the machine's NVIDIA GPU (or lack of one), RAM and disk, then plans, installs and tunes local Ollama models for coding agents (Claude Code in VS Code, agent-kit, Codex) and chat (Page Assist, Open WebUI), and diagnoses broken setups. Use it to run local LLMs, find which Ollama models fit your GPU, set up Page Assist, point Claude Code or agent-kit at local models, choose models to remove, or fix errors such as `Error: EOF` on pull, CPU-only inference, or a 403 from an extension.

## How it works

```mermaid
flowchart TD
    A["Prompt: set up local models or a symptom"] --> B["detect-hardware.sh --human"]
    B --> N{"GPU_VENDOR is nvidia-no-driver?"}
    N -- "yes" --> Y["Stop: give the driver fix first"]
    N -- "no" --> C["Ask: code, chat or both; vision?"]
    C --> D["plan-models.sh shows tier and table"]
    D --> E{"User confirms download size and sudo restart?"}
    E -- "no" --> Z["Stop: nothing changed"]
    E -- "yes" --> F["configure-ollama.sh"]
    F --> G["audit-models.sh if space is needed; --apply only after user approves the exact list"]
    G --> H["install-models.sh"]
    H --> I["Set up clients: Page Assist, Claude Code"]
    I --> J["doctor.sh then ollama run and ollama ps"]
    J --> K["Report plan applied"]
    A -. "symptom" .-> L["Start at doctor.sh"]
```

1. Ask for local models, or describe a symptom. For a symptom, the skill starts at `doctor.sh` and fixes from the top down.
2. The skill runs `detect-hardware.sh --human` and shows the summary. If the driver is missing it stops and gives the driver fix first.
3. It asks what the setup is for (coding agents, chat, or both) and whether you want a separate image model, then runs `plan-models.sh` and shows the tier and model table.
4. It states the download size, that `configure-ollama.sh` uses sudo and restarts Ollama, and any re-tagged models, then waits for your yes before changing anything.
5. It runs `configure-ollama.sh`, then `audit-models.sh` if space is needed (removals only after you approve the exact list), then `install-models.sh`.
6. It sets up the clients you asked for (Page Assist, or Claude Code in VS Code, the CLI, or agent-kit via `bootstrap-project.sh <dir>`).
7. It runs `doctor.sh`, has you run `ollama run <code model> --verbose` and `ollama ps`, and reports the plan applied, what was removed, and your next step.

<!-- include-readme: ollama-local-setup -->
