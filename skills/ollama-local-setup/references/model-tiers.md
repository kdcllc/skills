# Model tiers

The planner reads [../assets/model-tiers.tsv](../assets/model-tiers.tsv). It picks the **last** tier in file order whose `min_vram_gib` and `min_ram_gib` the machine meets, then the first row per role in that tier. VRAM counts only for an NVIDIA GPU with a working driver; everything else plans as CPU.

| Tier | Needs (VRAM / RAM) | code | fast | chat | reasoning | vision (opt-in) | Context |
| --- | --- | --- | --- | --- | --- | --- | --- |
| cpu | none | qwen3.5:4b | qwen3.5:4b | qwen3.5:4b | — | qwen3.5:4b | 32k |
| cpu-large | 0 / 24 GiB | qwen3.5:9b | qwen3.5:4b | qwen3.5:9b | gpt-oss:20b | qwen3.5:9b | 32k |
| v8 | 6 / 8 GiB | qwen3.5:9b | qwen3.5:4b | qwen3.5:9b | — | qwen3.5:9b | 32k |
| v8-moe | 6 / 32 GiB | qwen3.6:35b | qwen3.5:9b | qwen3.5:9b | gpt-oss:20b | qwen3.5:9b | 64k |
| v12 | 10 / 32 GiB | qwen3.6:35b | qwen3.5:9b | qwen3.6:35b | gpt-oss:20b | gemma4:26b | 64k |
| v24 | 20 / 32 GiB | qwen3.6:27b | qwen3.5:9b | qwen3.6:35b | gpt-oss:20b | gemma4:31b | 64k |
| v48 | 40 / 64 GiB | qwen3.6:27b | qwen3.6:35b | qwen3.6:35b | gpt-oss:120b | gemma4:31b | 128k |

`nomic-embed-text` is the `embed` model in every tier.

## Why these

- **MoE with ~3B active parameters on small GPUs.** `qwen3.6:35b` (35B-A3B, about 23 GB) runs on a 12 GB card because Ollama's llama.cpp engine (0.30+) parks the experts in system RAM when `num_gpu` is left unset. Reports from 12 GB cards with tuned expert offload are 20–35 tokens/s; Ollama's automatic placement can land lower. It needs RAM: hence the 32 GiB minimum on `v8-moe` and `v12`.
- **Dense 27B only when it fits.** `qwen3.6:27b` (17 GB) is the strongest local coder by vendor benchmarks, but partial offload of a dense model is slow, so it appears only from 20 GiB VRAM.
- **Same model for code and chat on v12.** A 12 GB card holds one big model at a time. Using `qwen3.6:35b` in both Claude Code and Page Assist avoids a 10–40 s reload every time you switch apps.
- **Small models stay in the fast tier.** Sub-10B models are reliable for "run this command and return the result", much less so for long agent loops or evaluator verdicts.
- **Every chat and code model accepts images.** The Qwen 3.5/3.6 tags are multimodal, so `vision` is opt-in for a stronger dedicated image model.

## Server settings the plan sets

| Setting | Value | Why |
| --- | --- | --- |
| `OLLAMA_CONTEXT_LENGTH` | 32768 (CPU, v8), 65536, 131072 (v48) | Ollama defaults to 4096 on GPUs under 24 GiB; coding agents need 64k+ |
| `OLLAMA_FLASH_ATTENTION` | 1 | required for KV-cache quantization |
| `OLLAMA_KV_CACHE_TYPE` | q8_0 | about half the KV memory at small quality cost; avoid q4_0 |
| `OLLAMA_NUM_PARALLEL` | 1 | memory scales with slots × context |
| `OLLAMA_MAX_LOADED_MODELS` | 1, or 2 when `fast` differs from `code` on 10+ GiB | keeps the small model resident next to the big one |
| `OLLAMA_KEEP_ALIVE` | -1 on GPU tiers, 30m on CPU | no reload between agent spawns |
| `OLLAMA_ORIGINS` | only with `--page-assist` | browser extensions without their own CORS workaround |

## Changing the table

Edit the TSV (tabs, not spaces). Keep one row per role per tier, sizes in GB as listed on ollama.com, and a short note. The `alt` rows at the end are never selected; they exist so `--use ROLE=TAG` overrides show sizes. Check every new tag with `ollama show <tag>` (Capabilities must include `tools` for code, fast and chat).

Sources checked 2026-11-30, with sizes checked against ollama.com/library tag pages: [qwen3.6](https://ollama.com/library/qwen3.6), [qwen3.5](https://ollama.com/library/qwen3.5), [gemma4](https://ollama.com/library/gemma4), [Ollama context length](https://docs.ollama.com/context-length), [Ollama FAQ](https://docs.ollama.com/faq).
