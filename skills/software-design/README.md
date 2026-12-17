# software-design

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/software-design)

Detects your stack (.NET, Python, TypeScript) and hosting, installs deterministic design gates behind silent hooks for Claude Code, Cursor, Copilot and git, ratchets them from a baseline, and reviews critical changes. Use it for a new project or bounded context, an architecture refactor, a failing gate, or an escaped defect.

## Why

Published design skills are mostly prose, and prose rarely helps: in SWE-Skills-Bench, 92 of 98 public software-engineering skills were ineffective and 2 were harmful. Architecture holds through fitness functions, not prompts, and the rules that do help an agent are negative constraints ("do not ..."), not positive guidance. So this skill puts guarantees in tools (format, types, architecture rules, dead code, tests) and keeps the instructions to a short list of what tools cannot decide.

Hooks that print on success get re-read as context every turn, so the gate is silent when clean and prints at most 20 short `path:line rule message` lines when it is not. The research behind these choices is in the [research brief](https://github.com/kdcllc/skills/blob/master/_memory/research/software-design.md).

## Install

```bash
npx skills add kdcllc/skills --skill software-design
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills software-design` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#software-design/vX.Y.Z --skill software-design` ([releases](https://github.com/kdcllc/skills/releases)) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Prerequisites

- `bash` and `git` for every stack.
- .NET: the .NET SDK.
- Python: `ruff` and `pyright` on `PATH`.
- TypeScript: Node, with `typescript` and `@biomejs/biome` as devDependencies (ESLint and Prettier are used instead when the repo already configures them). Yarn PnP is not supported by the gate; use `nodeLinker: node-modules`. See [the TypeScript reference](references/stacks/typescript.md).
- [lefthook](https://lefthook.dev) for the git hooks.

`scripts/preflight.sh` prints one `missing: <tool> (<hint>)` line per missing tool.

## Quick start

Ask your agent in plain language ("Set up design gates for this new service", "The design gate failed, help me fix it", "This bug escaped to production; turn it into a rule"), or run the scripts from the repo root. Paths assume the skill is vendored at `.agents/skills/software-design`; adjust for your agent.

```bash
S=.agents/skills/software-design/scripts
$S/detect.sh --write        # stack, hosting, greenfield or brownfield
$S/install.sh --dry-run     # preview, then run without --dry-run
$S/baseline.sh              # brownfield only: record existing violations once
$S/gate --scope full        # check the whole repo and the ratchet
```

When a defect escapes, turn it into a check: `$S/postmortem.sh <slug> --artifact <path-to-test-or-rule>`.

## Profiles

| Profile | For | Hooks |
| --- | --- | --- |
| `lean` (default) | frontier models | closure gate when the agent stops, plus a full gate on `git push` |
| `strict` | lower-tier models | lean, plus a file gate after each edit (Claude Code) or auto-fix after each edit (Cursor), and a file gate on `git commit` |

Choose with `install.sh --profile lean|strict`. Narrow the install with `--stack` and `--hooks claude,cursor,copilot,git`.

## What it writes in your repo

- `design/`: `profile.json`, `baseline/`, `adr/`, `replay/` (post-mortem output) and the `.preflight-*` cache (added to `.gitignore`).
- Hook configs, only where absent: `.claude/settings.json`, `.cursor/hooks.json`, `.github/hooks/software-design.json`, `lefthook.yml`.
- Stack files, only where absent: lint and architecture configs, `lefthook-<stack>.yml` fragments and a CI workflow per stack.

`install.sh` never edits an existing file, except appending `design/.preflight-*` to `.gitignore`. It prints `merge: <path>` and the snippet to add by hand, and prints nothing when everything is already installed. If the skill folder is outside the target repo, it refuses and suggests `npx skills add kdcllc/skills --skill software-design`; `--allow-absolute` writes machine-specific hook paths and warns that the result is not portable.

## Supported stacks

.NET, Python and TypeScript. Java and Go are not supported yet; they appear under `unsupported` in the profile and are never gated.

## Troubleshooting

- **Hooks print nothing.** That is the design: a clean gate is silent. Run `scripts/gate --scope closure --harness none` to see it work.
- **A `merge: <path>` snippet was printed.** The file already existed, so it was left alone. Merge the snippet by hand. The snippet keeps printing until the file matches the template exactly; it is safe to ignore once merged.
- **`software-design: skipped <stack>: <tool> not found`.** An optional tool is missing. Under an editor hook (Claude Code, Cursor, Copilot) this is one notice and the hook exits 0; under git hooks and CI the gate exits 1. Install the tool.
- **The strict post-edit hook does nothing.** It skips silently when the gate is not installed at the recorded path, such as on a fresh clone without the skill.
- **The gate seems to run twice per change.** Copilot also runs `.claude/settings.json` hooks, so a repo with both may run the gate twice. That costs time only. Cursor is deduplicated.
- **Yarn PnP reports every tool as not found.** Use `nodeLinker: node-modules`.

## More

- [SKILL.md](SKILL.md) for the instructions the agent follows
- [references/hooks.md](references/hooks.md) for what each harness runs
- [CHANGELOG.md](CHANGELOG.md) for release history
