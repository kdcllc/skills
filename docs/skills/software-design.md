# software-design

Detects a repository's stack (.NET, Python, TypeScript) and hosting, installs deterministic design gates (lint, types, architecture and dependency rules, dead code, tests) behind hooks that print nothing until a rule is broken, ratchets them from a recorded baseline, and reviews critical changes. Guarantees live in tools; the agent decides only what tools cannot. Use it for a new project or bounded context, an architecture refactor, a failing design gate, or an escaped defect you want to turn into a rule. Stacks it detects but does not support (Java, Go and others) are reported and never gated.

## How it works

```mermaid
flowchart TD
    A["detect.sh --write: stacks, hosting, mode"] --> P["preflight.sh lists missing tools"]
    P --> B{"Greenfield or brownfield?"}
    B -- "Greenfield" --> C["Pick style, write ADR in design/adr"]
    B -- "Brownfield" --> E["install.sh --dry-run, then install.sh"]
    C --> E
    E -- "Brownfield" --> D["gate --format once and commit, then baseline.sh records current violations"]
    D --> F
    E -- "Greenfield" --> F["Hooks run gate silently: stack units and layout unit; stop, pre-push, optional post-edit"]
    F --> G{"Violations?"}
    G -- "No" --> H["Nothing printed"]
    G -- "Yes" --> I["path:line rule message, then rerun line"]
    I --> J["Fix and rerun"]
    J --> F
    F --> K["gate --scope full: ratchet.sh lowers baseline only"]
    K --> L["Critical change: review checklist"]
    L --> M["Escaped defect: postmortem.sh writes a replay check"]
```

1. `scripts/detect.sh --write` prints the profile (stacks, hosting, greenfield or brownfield, monorepo) and writes `design/profile.json`. It also writes `design/layout.txt` when absent, declaring each stack's four layers, naming styles and test locations; every directive is marked `# detected` or `# suggested`, so review it. It exits 0 even when nothing is detected.
2. `scripts/preflight.sh` lists missing tools, one `missing: <tool> (<hint>)` line each.
3. For a new project or bounded context, the style comes from `references/architecture-styles.md` and the choice, contexts and allowed cross-context imports go into an ADR under `design/adr/`.
4. For an existing project, after install (step 5), run `scripts/gate --format` once, review the diff, run the tests and commit it on its own; it skips `.agents/`, `.claude/`, `.cursor/` and `.github/skills/`. Then `scripts/baseline.sh` records current violations once into `design/baseline/` (including layout violations when `design/layout.txt` exists; in an already baselined repo record them with `baseline.sh --stack layout`, plus `--force` if a layout baseline already exists); `--hotspots` previews the worst files and writes nothing, and a baselined stack is not overwritten without `--force`.
5. `scripts/install.sh --dry-run` shows the plan, then `scripts/install.sh` installs it. `--profile lean|strict`, `--stack` and `--hooks` narrow it. `install.sh` creates missing files; for an existing file that differs it prints `merge: <path>` and a snippet to merge (it prints nothing when everything is already installed from the templates), appends `design/.preflight-*` to `.gitignore`, and writes `design/profile.json` and `design/layout.txt` only when absent (when profile.json exists, `install.sh` prints `merge: design/profile.json` and the detected profile only if the detected profile differs from the existing file; rerun `detect.sh --write`).
6. `scripts/gate --scope file|closure` fixes, then checks each stack (`--scope full` only checks) and, when `design/layout.txt` exists, the `layout` unit (`layout/misplaced`, `layout/naming`, `layout/test-location`, and under `--scope closure` or `full` `layout/missing-layer`). Clean means zero bytes of output. Failures print `path:line rule message` lines and a final `rerun:` line; exit 2 is actionable, and a `software-design: skipped <reason>` notice means the gate could not run, not that the code passed.
7. Under `--scope full` the gate calls `scripts/ratchet.sh`: new violations fail, fixed ones lower the baseline, and the baseline never goes up. It keeps the entries of a skipped stack or tool, and of a path with uncommitted changes.
8. Critical surfaces get one pass of `references/review-checklist.md`. After an escaped defect, `scripts/postmortem.sh <slug> --artifact <path> [--layer 1..5]` writes `design/replay/<slug>.yaml`; a prose-only fix is refused.

## Walkthrough: brownfield Python repo

1. From the repo root, run `bash <skill-dir>/scripts/detect.sh --write`. The profile reports `"stacks":["python"]` and `"mode":"brownfield"`.
2. Run `bash <skill-dir>/scripts/preflight.sh` and install any tool it reports missing.
3. Run `bash <skill-dir>/scripts/install.sh --dry-run`, then `bash <skill-dir>/scripts/install.sh`. The default `lean` profile adds a closure gate at stop and a full gate on pre-push.
4. Run `bash <skill-dir>/scripts/gate --format` once, review the diff, run the tests and commit it on its own. Then preview the worst files with `bash <skill-dir>/scripts/baseline.sh --hotspots` and record the baseline with `bash <skill-dir>/scripts/baseline.sh --stack python`.
5. Work as usual. Existing violations stay quiet; a new one prints `path:line rule message` and the agent fixes it and reruns the `rerun:` command.
6. When a bug escapes, write a failing test first, then run `bash <skill-dir>/scripts/postmortem.sh <slug> --artifact <path-to-test> --layer 4`.

## Walkthrough: greenfield .NET Functions app

1. Run `bash <skill-dir>/scripts/detect.sh --write` in the new repo. With a `host.json` it reports `"hosting":"functions"` and, with no source yet, `"mode":"greenfield"`.
2. Pick the architecture style for Functions from `references/architecture-styles.md` (Functions apps use thin trigger adapters, not a modular monolith) and record it in `design/adr/` from the ADR template.
3. Run `bash <skill-dir>/scripts/install.sh --dry-run --stack dotnet`, then `bash <skill-dir>/scripts/install.sh --stack dotnet --profile strict` if a lower-tier model does the work; `strict` adds the post-edit hook (Claude Code: file gate; Cursor: auto-fix only; Copilot: nothing of its own beyond lean, but it also reads `.claude/settings.json`, so installed Claude strict hooks may fire under Copilot too; see "Double runs" in `references/hooks.md`) and, with lefthook, a pre-commit file gate.
4. There is nothing to baseline, so every violation fails from the first commit. Run `bash <skill-dir>/scripts/gate --scope closure` to check a change on demand.

The skill folder must sit inside the target repo. If it does not, `install.sh` refuses and suggests `npx skills add kdcllc/skills --skill software-design`; `--allow-absolute` writes machine-specific hook paths and warns.

<!-- include-readme: software-design -->
