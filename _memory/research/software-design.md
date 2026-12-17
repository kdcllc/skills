---
title: "One stack-agnostic software-design skill: deterministic gates, ratchets and low-token hooks"
topic: software-design
date: 2026-12-16
status: shipped
recheck_by: 2027-03-16
goals: [software-design-skill]
supersedes: []
memory: [20261216T203905Z-b13812d7]
---

# One stack-agnostic software-design skill: deterministic gates, ratchets and low-token hooks

**Method**: an external deep-research report supplied by the user on 2026-12-16 (scratch copy:
`_memory/work/research/software-design/report.md`, gitignored). The orchestrator reviewed it
against this repo's ground truth (`_memory/work/research/software-design/review.md`). FreeHand
figures were re-checked against the 2026-12-14 brief
[freehand-dispatch-budget.md](freehand-dispatch-budget.md); other paper figures are marked *(report)*.

## Question

Should kdcllc/skills publish one stack-agnostic skill that detects a project's stack and hosting
target, picks an architecture style, and installs and ratchets deterministic Layer 1–6 quality
gates (format, types, architecture fitness, dead code, mutation, affected tests) behind low-token
hooks, instead of prose design guidance? What shape should it take?

## Load-bearing conclusions

- **Gap exists.** Published design skills (anthropics/skills, obra/superpowers, wshobson
  architecture-patterns, ccheney clean-ddd-hexagonal, microsoft/skills) are prose; none detects
  stack and hosting and installs ratcheted gates. *(report)* — confidence: medium.
- **Prose skills rarely help.** SWE-Skills-Bench: 92 of 98 public SE skills ineffective, 2
  harmful; helpful skills supply procedures the agent would otherwise skip. SkillLens: an LLM
  judge picks the better skill from its text alone at chance (46.4%). *(report)* — confidence: low–medium.
- **Negative constraints beat positive directives.** In "Guardrails Beat Guidance" every
  individually beneficial rule was a "do not"; "follow code style" scored −14.3 pts. *(report)*
- **FreeHand: decide less, bound more.** Prescriptive prompts and preset tools cost points and
  money on frontier models; scaffolding still helps lower-tier models; boundaries belong in the
  environment. Verified 2026-12-14 — confidence: high (for task benchmarks, not design quality).
- **Skill size.** Effective skills run ~300–2,000 tokens (SkillOpt median ~920) *(report)*; matches
  this repo's 500-line SKILL.md rule.
- **Hooks must be silent on success.** Printed hook output becomes context re-read every turn;
  compressing failure output saves little (PointFive: −38% tokens, +6.8% billed cost) *(report)*.
- **Architecture holds through fitness functions, not prompts.** Architectural smells track LOC
  (ρ=0.94); more detailed prompts had no effect (p>0.8). *(report)*

## Per-question findings

Confidence: **high** = documented by an official source · **medium** = several
independent sources agree · **low** = inferred or single community source.

### Q1: Which design should the skill have?

SKILL.md ≤ ~150 lines (detect → decide → install → baseline/ratchet → gate → blacklist →
critical-surface review → post-mortem), plus `scripts/` (detect, preflight, install, gate,
baseline, ratchet, affected-tests, diff-guard, postmortem), per-stack and per-hosting
`references/`, and config templates. A replay eval of 10–15 historical tasks decides every change
to the skill itself. — confidence: medium (design synthesis).

### Q2: Tools per stack

Python: ruff, pyright/mypy, import-linter, vulture, mutmut, Hypothesis, pytest-testmon.
.NET: dotnet format, nullable, NetArchTest/ArchUnitNET, Stryker.NET `--since`.
TypeScript: biome/eslint, tsc --strict, dependency-cruiser, knip, StrykerJS (no `--since`).
Java: Spotless, Error Prone/NullAway, ArchUnit FreezingArchRule, PIT. Go: golangci-lint,
staticcheck, go-arch-lint. — confidence: medium; verify every flag at implementation time.

### Q3: Default architecture by hosting

App Service / VM / single container / Container Apps / ECS → modular monolith, hexagonal inside
modules. AKS/EKS with several teams → microservices per bounded context with contract tests.
Functions / Lambda → thin trigger adapters around a functional core. — confidence: low
(practitioner consensus).

### Q4: Hook contract

Auto-fix first; exit 0 silent on success; exit 2 with ≤ ~20 lines `path:line rule message` plus
one rerun command; scope `file` (post-edit) / `closure` (stop) / `full` (pre-push, CI); the model
chooses scope and timeout; Stop `loop_limit` 2–3. Repo ground truth adds: Copilot `preToolUse`
fails closed on non-zero exits; Cursor and Copilot both also run `.claude/settings.json` hooks
(double runs); install hook configs only when absent. — confidence: high for vendor facts in the
harness matrix, medium for the rest.

## Decisions

- **Adopted (goal software-design-skill, planned 2026-12-16):** Bash scripts calling native tools; .NET, Python, TypeScript in v1; hooks for Claude Code, Cursor, Copilot and lefthook; lean/strict profiles; deterministic replay harness with synthetic tasks.
- **Rejected:** shipping `templates/` or `evals/` inside the skill folder (AGENTS.md layout);
  writing into existing hook configs (decision 20261028T175321Z-6a8b38d2).

## Open questions

- Script runtime (Bash vs Python stdlib) for a skill whose target repos may lack Python.
- v1 stack and hosting scope; L4 formal / contract / mutation layers likely deferred.
- Replay eval tasks come from the user's private escaped defects; not in this repo.
- Independent replication of the 2026 preprints is pending.

## Sources

1. [Freehand: The Bitter Lesson Comes to Agent Harnesses](https://arxiv.org/abs/2612.02442v2) — arXiv v2, verified 2026-12-14
2. [SkillLens](https://arxiv.org/abs/2605.23899) — arXiv, via report
3. [SkillOpt](https://arxiv.org/abs/2605.23904) — arXiv, via report
4. [SWE-Skills-Bench](https://arxiv.org/abs/2603.15401) — arXiv, via report
5. Guardrails Beat Guidance (arXiv 2604.11088) — via report
6. [Claude Code hooks reference](https://code.claude.com/docs/en/hooks) — vendor docs
7. [Cursor hooks](https://cursor.com/docs/agent/hooks) — vendor docs, per harness matrix
8. [Copilot hooks reference](https://docs.github.com/en/copilot/reference/hooks-reference) — vendor docs, per harness matrix
