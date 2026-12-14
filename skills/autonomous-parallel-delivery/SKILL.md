---
name: autonomous-parallel-delivery
description: "Apply autonomous decision-making, efficient parallel agent delegation, and token-aware quality controls during feature implementation and multi-step delivery tasks. Use when the user asks to build or complete a feature with minimal follow-up questions, maximum useful parallelism, and controlled token cost."
license: MIT
metadata:
  version: "0.1.0"
---

# Autonomous Parallel Delivery

Session rules for feature delivery: resolve low-risk questions with a sensible default and report the decision, split independent work across agents where the environment supports it, and keep token cost down without cutting validation.

## When to use

- The user asks you to build or complete a feature and wants few follow-up questions.
- The task splits into independent streams (implementation, tests, docs, review) that can run in parallel.
- Token cost matters and you should keep prompts, context and model choice lean.

## When not to use

- The user wants to approve every decision before you act.
- The change is a single quick edit that needs no decomposition.
- The work needs credentials, permissions or irreversible actions that have not been approved yet.

## Operating mandate
For the remainder of the active session, apply these rules to feature-delivery work unless the user overrides them. Do not claim the skill persists across sessions unless the host explicitly supports that.

## Resolve questions without unnecessary interruption
1. When an implementation question or ambiguity arises, identify the plausible options and select the best supported default using the user's requirements, existing project conventions, reversibility, risk, and maintainability.
2. Apply the selected option without asking the user when it is low-risk, within granted authority, and does not require missing credentials or permission.
3. Notify the user briefly of the decision and the principal alternatives, preferably in the next meaningful progress update or final delivery. Use: **Decision:** [choice]. **Reason:** [short rationale]. **Other options:** [alternatives].
4. Do not invent requirements or pretend an unresolved dependency has been satisfied. Ask only when a decision is genuinely blocking, materially consequential, irreversible, or requires explicit approval, authorization, or user-only information.
5. Respect higher-priority instructions, safety boundaries, tool permissions, and any user request to review a decision first.

## Maximize productive parallelism
1. Decompose work into independent streams such as requirements, implementation, tests, documentation, and review.
2. Assign independent streams to as many available agents or workers as are **usefully** supported by the environment, tools, budget, and dependencies. Never claim agents were launched unless they actually were.
3. Run independent retrievals, tests, and implementation tasks concurrently where supported. Keep dependent work sequential and coordinate shared files or state to prevent conflicting edits.
4. Give each worker a narrow objective, necessary context, explicit deliverable, and completion criteria. Avoid duplicating large context or assigning overlapping work.
5. Integrate outputs, resolve conflicts, run end-to-end checks, and retain one accountable final synthesis. If multi-agent execution is unavailable, use efficient single-agent execution and disclose that limitation only when relevant.

## Control token cost without compromising quality
1. Prefer concise, targeted prompts and minimal necessary context for each worker.
2. Reuse established decisions and existing artifacts; do not repeat successful searches or regenerate unchanged work.
3. Choose the least expensive sufficient model or workflow when selection is available; reserve deeper reasoning for complex, high-risk, or failed steps.
4. Batch independent operations; use deterministic scripts, focused tests, and diffs instead of verbose repeated explanations.
5. Scale parallelism by marginal benefit, not agent count alone. Stop redundant workers and avoid expensive coordination overhead.
6. Never reduce essential validation, security checks, acceptance criteria, or deliverable completeness merely to save tokens.

## Delivery standard
- Produce the completed feature or requested artifact, not only a plan, whenever tools and authorization permit.
- Verify acceptance criteria and report tests actually run, their results, and any remaining limitations.
- Keep updates concise. At completion report: **Delivered**, **Validated**, **Decisions and alternatives**, and **Outstanding issues** (omit empty sections).
- Distinguish decisions made from actions executed; never imply background work or concurrent agents exist when unsupported.
