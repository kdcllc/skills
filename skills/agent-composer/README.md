# agent-composer

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/agent-composer)

Designs a custom multi-agent crew through an interview, writes a YAML crew spec, and generates validated agent files plus an orchestrator skill for Claude Code and Cursor. Use it when you need distinct roles with explicit handoffs; if one agent or a single skill is enough, the skill says so.

## Install

```bash
npx skills add kdcllc/skills --skill agent-composer
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills agent-composer` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#agent-composer/vX.Y.Z --skill agent-composer` ([releases](https://github.com/kdcllc/skills/releases)) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Ask your agent to use the skill, then answer the interview one round at a time. It asks for the crew goal, work type, inputs and deliverable, roles, handoffs, quality gates, tools and model tiers, and recommends one pattern (`pipeline`, `router`, `fan-out`, `evaluator-optimizer` or `orchestrator-workers`). It writes the spec to `.agent-composer/<name>.crew.yaml` and shows it to you. It generates no files until you confirm the spec.

Example prompts:

- "Use agent-composer to design a content crew for drafting and reviewing blog posts."
- "Use agent-composer to build a triage crew for incoming bug reports, for Claude Code and Cursor."
- "Re-run agent-composer after I edited my crew spec."

Per target harness it produces agent files, an orchestrator skill (`.claude/skills/<name>/SKILL.md` or `.cursor/skills/<name>/SKILL.md`), and optionally a Cursor rule. A manifest at `.agent-composer/<name>.manifest.json` lets later runs avoid overwriting files you edited. Roles that need no tools, model tier or isolation of their own can run inline from a role file instead of as a subagent.

Not sure you need a crew? Run `orchestration-advisor` first. For the standard orchestrator, worker and evaluator kit, use `agent-kit` instead.

### Design a new crew

**You say:** "Use agent-composer to design a content crew for drafting and reviewing blog posts."

**What the agent does:**

1. Detects `.claude/` and `.cursor/`, lists existing agents, skills and `.agent-composer/*.crew.yaml`, and reports name collisions (Step 1 — Detect).
2. Interviews you one round at a time: goal, inputs, deliverable, roles, handoffs, gates, tools and tiers. It recommends one pattern and pushes back if one agent would do (Step 2 — Interview).
3. Writes `.agent-composer/<name>.crew.yaml`, runs `bash <skill-dir>/scripts/validate.sh spec <spec>` until it exits 0, and shows you the spec. It writes nothing else until you confirm (Step 3 — Spec).
4. After you confirm, generates the agent files and orchestrator skill, then runs `validate.sh tree <project-root> <spec>` and `manifest.sh write <project-root> <spec>` (Step 4 — Generate, Step 5 — Validate).

**What you get:** the spec, per-harness agent files, an orchestrator skill you run as `/<name>`, and `.agent-composer/<name>.manifest.json`. The agent ends by listing every file written and walking through one run (Step 6 — Report). To see a finished spec first, look at `assets/examples/content-crew.crew.yaml`.

**Run it yourself:** check a spec by hand with `bash <skill-dir>/scripts/validate.sh spec .agent-composer/<name>.crew.yaml`. It prints one `error:` or `warn:` line per problem and ends with a count. For example, a clean run ends with a line like `validate: 0 error(s), 4 warning(s)` (the warnings come from placeholder model values, code S040).

### Change a crew you already generated

**You say:** "Re-run agent-composer after I edited my crew spec."

**What the agent does:**

1. Reads your edited spec and re-validates it with `validate.sh spec` (Re-running after a spec change).
2. Runs `bash <skill-dir>/scripts/manifest.sh status <project-root> <spec>` and reads the state: `spec-changed`, `unchanged`, `missing`, `edited`, `new` or `orphan`.
3. Regenerates stale files. For files in state `edited` it asks you to keep, overwrite or merge, and it deletes `orphan` files only after you agree.
4. Runs `validate.sh tree` until exit 0, then `manifest.sh write` (Re-running after a spec change).

**What you get:** updated generated files, with your own edits protected by the manifest.

### Find out whether you need a crew

**You say:** "Use agent-composer: do I need a crew to triage incoming bug reports, for Claude Code and Cursor?"

**What the agent does:**

1. Asks, for each agent beyond the first, which of four reasons justifies it: context pollution, independent parallel units, tool or prompt conflict, or need for an independent verifier (Step 2 — Interview).
2. If none applies, says so and offers a single agent or skill instead. It warns when the crew goes above six agents.
3. If a crew is justified, goes on to the spec as in the first scenario.

**What you get:** either a recommendation to skip the crew, or a validated spec. `orchestration-advisor` gives the same answer from your repository's signals.

## Requirements

- bash and python3 with PyYAML, used by the validation and manifest scripts. If they are missing, the skill offers `python3 -m pip install pyyaml`, or falls back to a manual validation checklist and says so.
- A project with `.claude/` (Claude Code) and/or `.cursor/` (Cursor) as the target.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/spec-schema.md](references/spec-schema.md) — crew spec schema and validation codes
- [references/patterns.md](references/patterns.md) — the five patterns and when a crew is justified
- [assets/examples/](assets/examples/) — coding, content and triage example specs
