# FreeHand and agent-kit

What agent-kit took from the FreeHand paper and project, what it left, and how the dispatch budget
defaults were derived. Marks follow [harness-matrix.md](harness-matrix.md): 🔎 = spot-checked against
the live source on 2026-12-14; ⚠️ = reported, not re-checked.

## Sources

- **Paper**: "Freehand: The Bitter Lesson Comes to Agent Harnesses" (15 authors, Microsoft Research and
  university co-authors), arXiv [2612.02442v2](https://arxiv.org/abs/2612.02442v2). v1 was submitted
  1 Dec 2026 and v2 revised 9 Dec 2026. **Cite v2**; v1's abstract claimed different cost figures.
- **Project**: [microsoft/FreeHand](https://github.com/microsoft/FreeHand), MIT license, "Alpha", macOS and
  Linux (WSL2 on Windows). "Freehand has no sandbox": commands run with the user's permissions (🔎 README).

## What FreeHand is

A single-agent harness with one `bash` tool and a static prefix of "about 0.35K tokens and one tool"
before the task (🔎 README). The model manages its own context. After each turn the harness appends a
meter line (Appendix B):

`[harness] turn <t> | context <c> tokens | total in <i> (cached <k>) out <o> | $<d> | <m> min elapsed`

## Findings agent-kit relies on

Checked 2026-12-14 against arXiv v2 (🔎).

- **Headline (abstract)**: across all 11 settings FreeHand beats the first-party harnesses "by 5.1
  points on average at 45% lower cost". Cumulative input tokens fall 44–91% against them (§5.1).
- **Ablations (§5.2)**: restoring Codex's prescriptive prompt and specialized tools costs 3.8 pp at +67%
  cost on ALE and 2.5 pp at +52% on Terminal-Bench 4. Replacing model-managed context with 90%
  threshold auto-compaction leaves accuracy unchanged and raises cost 18% (ALE) and 5% (TB4).
- **Crutch to cage (§5.2)**: on lower-tier models the first-party harness wins: Codex by 5.7 pp on
  GPT-6 Sol, Claude Code by 6.7 pp on Claude Sonnet 5.5, DeepSeek Harness by 5.1 pp on DeepSeek V4.1
  Flash. On frontier models the order reverses.
- **Scope (conclusion)**: single agent only. Letting models decide how to divide work among
  sub-agents is named as future work.

Not re-checked (⚠️): per-harness static-prefix sizes, the case studies and the significance counts.

## What agent-kit adopted

Shipped in agent-kit 2.6.0 (report phases 1 and 2).

| FreeHand idea | agent-kit form | Where |
|---|---|---|
| Meter the agent can see | `## Budget` section in each context package; `--budget-tokens` and `--context-cap` flags, `over_budget` and `over_cap` fields (warn, never block) | [dispatch-budget skill](../templates/skills/dispatch-budget/SKILL.template.md); `templates/ORCHESTRATION.md` context package box; `templates/tools/log-spawn.sh` |
| Prescriptive scaffolding only where it helps | `scaffold: thin\|full` per tier (frontier thin, light and fast full) | `templates/models.map.md` § Dispatch budgets |
| Selective reads | `## Context contract`: size cap per tier, `path:line-range` references, no pasted logs, short return summary | dispatch-budget skill |
| Model-chosen timeouts, no polling | one wait per command, no sleep-poll loops, detached form only when the prompt gives it | `templates/agents/terminal.md` rule 5 |
| Checkpoint to disk | full outputs saved under the goal folder; the collector hands off its index only | `templates/agents/evidence-collector.md` |

## Not adopted, and why

- **Single `bash` tool and editable transcript**: both need the harness to own the agent loop. A portable
  SKILL.md layered on Claude Code, Cursor, Copilot or Codex cannot provide them.
- **Dropping the independent evaluator**: outside the paper's scope, which tests one agent. Independent
  review is the kit's product.
- **A FreeHand emitter**: FreeHand has no spawn tool, so agent-kit there runs in degraded mode. It is
  recorded as a non-target row in [harness-matrix.md](harness-matrix.md); no emitter exists.

## Budget defaults

Method: take the p90 of the 65 spawns logged in two local goals (`context_chars` and
`work_est_tokens` in `orchestration-log.md`), round up, add headroom.

| Tier | Observed p90 | Context cap | Token budget |
|---|---|---|---|
| frontier | evaluator 3.3 KB context (max 15.8 KB), 26k work tokens | 12 KB | 40k |
| light | implementer 9.5 KB context (max 20.6 KB), 11k work tokens | 10 KB | 20k |
| fast | terminal 1.8 KB context, 750 work tokens | 2 KB | 4k |

The numbers are **provisional**: the sample is small. To re-derive, collect `context_chars` and
`work_est_tokens` per role from `orchestration-log.md` across more goals, take the p90, round up, and
update `templates/models.map.md` and the dispatch-budget skill together.

## Deferred

Report phases 3–5: splitting evaluator, qa-evaluator and diagnostician bodies into a thin core plus
procedures, routing trivial work away from `/feature`, and per-harness scaffold overrides. Each is gated
on paired runs measured with `tests/agent-kit/evals/`.
