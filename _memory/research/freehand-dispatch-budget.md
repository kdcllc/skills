---
title: "FreeHand vs. agent-kit: dispatch budgets, context contracts and prompt density by tier"
topic: freehand-dispatch-budget
date: 2026-12-14
status: shipped
recheck_by: 2027-03-14
goals: [dispatch-budget-freehand]
supersedes: []
memory: [20261214T213923Z-c37d6e44, 20261214T213923Z-3651bd96, 20261214T213923Z-7f88bc44]
---

# FreeHand vs. agent-kit: dispatch budgets, context contracts and prompt density by tier

**Method**: an external deep-research report (FreeHand gap analysis, hybrid decision and a draft
`dispatch-budget` skill) was supplied by the user in the `/feature` session of 2026-12-14. Before
anything was cited, the orchestrator checked the load-bearing claims against the primary sources
listed below. Claims marked *(report)* were not re-checked and come from the report only.
**This brief is canonical.**

## Sources

- **Paper**: Zeng et al. (15 authors, Microsoft Research and university co-authors), "Freehand: The
  Bitter Lesson Comes to Agent Harnesses", arXiv [2612.02442v2](https://arxiv.org/abs/2612.02442v2)
  (v1 submitted 1 Dec 2026, v2 revised 9 Dec 2026). Cite v2; v1's abstract claimed different
  cost figures. HTML: <https://arxiv.org/html/2612.02442v2>.
- **Project**: [microsoft/FreeHand](https://github.com/microsoft/FreeHand), MIT license, "Alpha",
  PyPI package `freehand-ai`, macOS and Linux (WSL2 on Windows; native Windows "coming soon").

## Question

Should agent-kit adopt FreeHand's approach (one bash tool, a ~200-word descriptive prompt, a
context the model manages itself, and a per-turn meter), and if so, which parts carry over to a
multi-agent kit that emits into Claude Code, Cursor, Copilot and Codex?

## Verified findings (checked 2026-12-14 against arXiv v2 and the repo README)

1. **Headline**: across all 11 settings FreeHand beats the first-party harnesses "by 5.1 points on
   average at 45% lower cost" (abstract). Cumulative input tokens fall 44–91% relative to
   first-party harnesses (§5.1).
2. **What drives it (§5.2 ablations)**: restoring Codex's prescriptive prompt and specialized tools
   costs 3.8 pp at +67% cost on ALE and 2.5 pp at +52% on Terminal-Bench 4: "Prescriptive prompts
   and specialized tools are the primary driver of both score loss and cost inflation." Replacing
   model-managed context with 90% threshold auto-compaction leaves accuracy unchanged but raises
   cost 18% (ALE) and 5% (TB4).
3. **Crutch to cage (§5.2)**: on lower-tier models the first-party harness wins: Codex by 5.7 pp
   on GPT-6 Sol, Claude Code by 6.7 pp on Claude Sonnet 5.5, DeepSeek Harness by 5.1 pp on
   DeepSeek V4.1 Flash. On frontier models the order reverses.
4. **Meter (Appendix B)**: after each turn the harness appends
   `[harness] turn <t> | context <c> tokens | total in <i> (cached <k>) out <o> | $<d> | <m> min elapsed`.
5. **Static prefix**: the model sees "about 0.35K tokens and one tool" before the task (repo README).
6. **Scope limit**: single agent only. The conclusion names "letting models decide how to divide
   work among sub-agents" as future work.
7. **Security**: "Freehand has no sandbox"; commands run with the user's permissions (repo README).

Not re-checked *(report)*: per-harness static-prefix sizes (Table 1), the case studies (30 s
timeout → 334 polling steps; a 78-page PDF re-sent on every call), Holm-correction counts, and the
independent Starry Hope hands-on test.

## Decision

**Hybrid, phased; do not redesign orchestration.** FreeHand's evidence covers one agent on
frontier models. It does not test multi-agent orchestration, model routing or independent
evaluation, which agent-kit is built on, and the crutch-to-cage result says full scaffolding still
helps the light and fast tiers that run agent-kit's workers.

Adopted in agent-kit 2.6.0 (goal `dispatch-budget-freehand`; report phases 1 and 2):

| FreeHand idea | agent-kit form |
|---|---|
| Meter the agent can see | `## Budget` section in every context package; `log-spawn.sh --budget-tokens` and `over_budget` / `over_cap` fields (warn, never block) |
| Selective reads instead of whole files | `## Context contract`: size cap per tier, `path:line-range` references, no pasted logs or whole files, ≤ 2 KB return summary |
| Fewer presets for frontier models | `scaffold: thin\|full` per tier (frontier thin, light/fast full) in the model map; the emitter warns when frontier is set to full |
| Model-chosen timeouts, no polling | terminal agent: timeout = expected duration, detach long jobs to a log file, no sleep-poll loops |
| Checkpoint to disk | full outputs saved under the goal folder; evidence-collector hands off its index only |

Not adopted, and why:

- **Single `bash` tool, editable `transcript.json`**: both need the harness to own the agent loop;
  a portable SKILL.md layered on Claude Code, Cursor, Copilot or Codex cannot provide them.
- **Removing the independent evaluator**: outside the paper's evidence; independence is the kit's product.
- **A FreeHand emitter**: FreeHand has no spawn tool, so agent-kit there runs in degraded mode
  (recorded as a harness-matrix row, no emitter).

Deferred (report phases 3–5): splitting evaluator / qa-evaluator / diagnostician bodies into a
thin core plus procedures, gated on `tests/agent-kit/evals/` paired runs; routing trivial work away
from `/feature`; per-harness scaffold overrides.

## Budget defaults

Derived from the 65 spawns logged in this repo's local goals (`context_chars`, `work_est_tokens`
in `orchestration-log.md`): context p90 evaluator 3.3 KB (max 15.8 KB), implementer 9.5 KB (max
20.6 KB), terminal 1.8 KB; work-token p90 evaluator 26k, light workers 11k, terminal 750. Defaults
round p90 up with headroom: context cap 12 KB / 10 KB / 2 KB and token budget 40k / 20k / 4k for
frontier / light / fast. The sample is small (two goals); re-derive when more logs exist.
