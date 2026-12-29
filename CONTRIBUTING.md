# Contributing

Read [AGENTS.md](AGENTS.md) first. It has the layout and frontmatter rules that the validator enforces.

## Add a new skill

1. Scaffold the folder:

   ```bash
   bash scripts/new-skill.sh my-new-skill
   ```

   This creates `skills/my-new-skill/SKILL.md` from [templates/SKILL.md.tmpl](templates/SKILL.md.tmpl) with `metadata.version: "0.1.0"`, and `skills/my-new-skill/CHANGELOG.md` from [templates/CHANGELOG.md.tmpl](templates/CHANGELOG.md.tmpl) with a matching `0.1.0` entry, and `skills/my-new-skill/README.md` from [templates/README.md.tmpl](templates/README.md.tmpl) with the install commands filled in. It also prints a bullet for the README overview.

2. Write the `description` (what it does and when to use it, at most 1024 characters) and the instructions, and replace the TODOs in the skill's `README.md` (what it does, requirements, and the `## Use it` section with two or more `###` scenarios, each with You say / What the agent does / What you get). `scripts/checks/site.sh` fails while a TODO remains in `## Use it`. Keep its `## Install` section; the validator requires it. Keep `SKILL.md` under 500 lines; move long material into `references/`, executable helpers into `scripts/`, and templates or static files into `assets/`.
3. Paste the printed bullet into the skill's group in the `## What's in the pack` overview in [README.md](README.md).
4. Optionally add the skill to a domain bundle (see below) and to a grouping in [skills.sh.json](skills.sh.json).
5. Add the skill's docs site page `docs/skills/<name>.md`, a nav entry under Skills in [mkdocs.yml](mkdocs.yml), and a catalog row in [docs/index.md](docs/index.md). Without them `scripts/validate-skills.sh` fails. See [Docs site](#docs-site) for the page shape.
6. Validate:

   ```bash
   bash scripts/validate-skills.sh
   npx skills add . --list
   ```

7. After it merges to `master`, the tag-on-merge workflow tags the first release, because version `0.1.0` is already recorded and has no tag (see [Releases](#releases)). `bash scripts/release-skill.sh my-new-skill 0.1.0` is only the fallback when the workflow did not run or failed.

## Migrate a skill from an existing repo

1. Copy the skill folder from the old repo's `skills/<name>/` into `skills/<name>/` here. Copy only what the skill needs at runtime (`SKILL.md`, `scripts/`, `references/`, `assets/`, `evals/`). Leave behind repo scaffolding such as `.squad/`, `.copilot/skills/`, `CLAUDE.md`, and root `plugin.json` files.
2. Fix the frontmatter so it uses only the six spec fields. For example, move `argument-hint` into `metadata`:

   ```yaml
   metadata:
     argument-hint: "NT reference and target English or Greek word, e.g. Ephesians 2:8 grace"
   ```

   Custom keys like `domain`, `confidence`, and `source` also go under `metadata`.
3. If the skill isn't MIT, set `license` (for example `license: CC-BY-SA-4.0`) and add the full license text as `skills/<name>/LICENSE.txt`.
4. Set `metadata.version` (start at `1.0.0` for a skill that was already in use) and create `skills/<name>/CHANGELOG.md` with an empty `## [Unreleased]` section and a matching `## [1.0.0]` entry that links to the old repo's history. Copy the format from [templates/CHANGELOG.md.tmpl](templates/CHANGELOG.md.tmpl).
5. Fix any paths in the instructions or scripts that assumed the old repo layout (for example a repo-root `scripts/` folder). Rename non-standard subfolders to `scripts/`, `references/`, or `assets/` and update the links.
6. If the old repo had its own content checks (required files, pinned versions, phrases that must not disappear), port them to `scripts/checks/<name>.sh`. Each check takes the repo root as its first argument, exits non-zero on failure, and is run automatically by `scripts/validate-skills.sh`. Scope its greps to the skill's own folders.
7. Add a bullet to the skill's group in the `## What's in the pack` overview in [README.md](README.md), and add the skill to a domain bundle and a `skills.sh.json` grouping if it belongs to one. Add its docs site page, nav entry, and catalog row as in step 5 of [Add a new skill](#add-a-new-skill); without them the validator fails.
8. Run the validator and `npx skills add . --list`.
9. After it merges, the tag-on-merge workflow tags the first release, because the version is already recorded and has no tag. `bash scripts/release-skill.sh <name> 1.0.0` is only the fallback when the workflow did not run or failed.
10. In the old repo, replace the README with a pointer to the new location, for example `npx skills add kdcllc/skills --skill <name>`, then archive the repo on GitHub.

## Working on agent-kit (dogfood)

This repo dogfoods the [agent-kit](skills/agent-kit/README.md) skill: feature work on any skill here can run through `/feature` and the evaluator gates. After cloning, emit the local instance:

```bash
bash scripts/agent-kit/self-install.sh
```

It copies `skills/agent-kit/` into `.claude/skills/` and `.cursor/skills/`, then emits agents, skills, `ORCHESTRATION.md`, `_kit/`, and `_loop/` from [tests/agent-kit/fixtures/self-answers.json](tests/agent-kit/fixtures/self-answers.json). Everything it writes is gitignored; `scripts/validate-skills.sh` only rejects agent skill folders that contain tracked files. Re-run it after editing anything under `skills/agent-kit/templates/` or `skills/agent-kit/bin/`, and never edit the emitted copies. `_memory/` is the exception: its records are tracked and immutable.

Kit-specific maintainer material lives outside the skill folder so it never ships: the developer guide in [docs/agent-kit/](docs/agent-kit/guide/README.md) (start with [contributing.md](docs/agent-kit/guide/contributing.md)), research briefs in `_memory/research/`, and the test suites in [tests/agent-kit/](tests/agent-kit/). `scripts/checks/agent-kit.sh` runs the fast instance-free checks inside the validator; run the full suite before opening a pull request that touches `skills/agent-kit/`:

```bash
bash tests/agent-kit/run-all.sh
```

## Working on agent-composer

`scripts/checks/agent-composer.sh` guards agent-composer's files and pinned phrases and runs inside `scripts/validate-skills.sh`. `tests/agent-composer/run.sh` is its fixture suite (bash, python3, and PyYAML; cases that need PyYAML skip when it is missing); `.github/workflows/agent-composer.yml` runs it when a push to `master` or a pull request touches `skills/agent-composer/`, `tests/agent-composer/`, the guard, or the workflow. Run it before opening a pull request that touches `skills/agent-composer/`:

```bash
bash tests/agent-composer/run.sh
```

## Working on orchestration-advisor

`scripts/checks/orchestration-advisor.sh` guards orchestration-advisor's required files (including `references/audit.md` and `references/report-audit.md`), the six procedure step headings in order, the seven design-mode report headings, the eleven audit report headings in `references/report-audit.md`, the six audit rule names in `references/audit.md`, the shape names, the 25 signal keys, and the absence of concrete model IDs, and runs inside `scripts/validate-skills.sh`. `tests/orchestration-advisor/run.sh` is its fixture suite (bash only; cases that need `jq` or `git` skip when the tool is missing). The folder ships one markdown regression scenario, `fixtures/audit-scenario.md`, and never a `SKILL.md` or a harness folder; fixture trees are built at run time. `.github/workflows/orchestration-advisor.yml` runs it when a push to `master` or a pull request touches `skills/orchestration-advisor/`, `tests/orchestration-advisor/`, the guard, or the workflow. Run it before opening a pull request that touches `skills/orchestration-advisor/`:

```bash
bash tests/orchestration-advisor/run.sh
```

## Working on ollama-local-setup

`scripts/checks/ollama-local-setup.sh` guards that every script `SKILL.md` names exists and is executable, that every row of `assets/model-tiers.tsv` has seven columns, that every tier except `alt` has code, fast, chat and embed rows, that every `{{PLACEHOLDER}}` in `assets/project-template/*.tmpl` is substituted by `scripts/bootstrap-project.sh`, and that `SKILL.md` keeps its two safety phrases. The guard runs inside `scripts/validate-skills.sh`. `tests/ollama-local-setup/run.sh` is its fixture suite (bash 4 and GNU tools; it stubs nvidia-smi, ollama, systemctl and the other system tools, so it needs no GPU and touches no real service). `.github/workflows/ollama-local-setup.yml` runs it when a push to `master` or a pull request touches `skills/ollama-local-setup/`, `tests/ollama-local-setup/`, the guard, or the workflow. It runs on ubuntu-latest only, because the scripts need bash 4 and GNU find and touch, which the macOS runner's system tools lack. Run it before opening a pull request that touches `skills/ollama-local-setup/`:

```bash
bash tests/ollama-local-setup/run.sh
```

## Working on software-design

`scripts/checks/software-design.sh` guards that `skills/software-design/SKILL.md` stays within 150 lines and keeps its "Do not" section, that every required reference, script and stack adapter exists, that the entry scripts are executable, that `scripts/` holds no Python or Node sources, that no file named `SKILL.md` sits under `assets/`, and that each stack reference has a `## Verified` section. The guard runs inside `scripts/validate-skills.sh`. `tests/software-design/run.sh` is the suite: it covers detect, preflight, the gate (silence, trim, exit codes, fail-open, Cursor caller skip, baseline filter), diff-guard, baseline and ratchet, install, postmortem and the guard's true negative and true positives, using the `_example` adapter, generated stub adapters and canned tool output, and it runs the deterministic replay harness `tests/software-design/replay/run.sh` as its last case. Cases that need a real stack tool print SKIP when it is absent; `.github/workflows/software-design.yml` installs ruff, pyright, import-linter, Node 22 with typescript, biome and dependency-cruiser, vulture, pytest, knip, and the .NET 8 and 9 SDKs, so nothing is skipped in CI. The workflow runs the suite on ubuntu-latest and macos-latest under `/bin/bash` with `SD_STRICT_NETWORK=1`, and runs a separate `shellcheck -S warning` job that installs a pinned shellcheck release (0.12.0) verified by SHA-256, so match that version locally. Locally, `SD_FAST=1` skips the groups that need real tools or the network. Set `SOFTWARE_DESIGN_SKILL_DIR` to point the suite at another copy of the skill. Run it before opening a pull request that touches `skills/software-design/`:

```bash
bash tests/software-design/run.sh
```

## Working on the business skills

`scripts/checks/business-idea-waitlist.sh`, `scripts/checks/go-to-market-laps.sh` and `scripts/checks/busy-people-outreach.sh` each guard that every `references/`, `scripts/` and `assets/` `.md`, `.py` or `.html` path that the skill's `SKILL.md` body names exists, that the skill's script (`analyze_waitlist.py`, `laps.py` or `check_ask.py`) starts with `#!/usr/bin/env python3`, that every `evals/*/` folder holds `case.yaml`, `prompt.md` and at least one `graders/*.md`, and that `SKILL.md` keeps its safety phrase. The business-idea-waitlist guard also requires that `references/templates/` holds exactly the eight files `00-*.md` to `07-*.md` and that `evals/analyze-signups-csv/place-files.sh` is executable. The guards run inside `scripts/validate-skills.sh`. `tests/business-idea-waitlist/run.sh`, `tests/go-to-market-laps/run.sh` and `tests/busy-people-outreach/run.sh` are their fixture suites (bash and the Python 3 standard library; no network; they write only to a temporary directory, and `SCRIPTS_DIR` points a suite at another copy of the scripts). `.github/workflows/business-idea-waitlist.yml`, `.github/workflows/go-to-market-laps.yml` and `.github/workflows/busy-people-outreach.yml` each run the matching suite when a push to `master` or a pull request touches that skill's `skills/<name>/`, `tests/<name>/`, guard, or workflow. Run the suite of each business skill you touch before opening a pull request:

```bash
bash tests/business-idea-waitlist/run.sh
bash tests/go-to-market-laps/run.sh
bash tests/busy-people-outreach/run.sh
```

## Domain bundles (Claude Code, Copilot CLI, Codex)

The `kdcllc-skills` plugin in [.claude-plugin/marketplace.json](.claude-plugin/marketplace.json) has no `skills` list, so it loads every folder under `skills/`. Smaller bundles are extra entries that list skills explicitly. Paths must start with `./`, and plugin names must not start with `claude-`, `anthropic-`, or `cc-plugin-`. The `kdcllc-azure` bundle is one example (`kdcllc-local-ai` and `kdcllc-business` are others):

```json
{
  "name": "kdcllc-azure",
  "description": "Azure Terraform modules, domain stacks, CI pipelines, and azurerm upgrades, plus least-privilege RBAC role matching",
  "source": "./",
  "strict": false,
  "skills": [
    "./skills/terraform-azure",
    "./skills/terraform-azure-modules",
    "./skills/terraform-azure-pipelines",
    "./skills/terraform-azure-upgrade",
    "./skills/azure-rbac-least-privilege"
  ]
}
```

Users then run `/plugin install kdcllc-azure@kdcllc`. Add a new Azure skill to this list rather than creating a second Azure bundle. The Cursor marketplace schema doesn't allow a `skills` list on an entry, so Cursor keeps the single `kdcllc-skills` plugin.

## skills.sh groupings

[skills.sh.json](skills.sh.json) groups skills on the [skills.sh](https://skills.sh/kdcllc/skills) repo page. Add a new skill to an existing grouping, or add a grouping:

```json
{
  "title": "Azure Terraform",
  "description": "Azure Terraform modules, one-stack-per-domain environments, CI pipelines, and azurerm 5.x upgrades.",
  "skills": ["terraform-azure", "terraform-azure-modules", "terraform-azure-pipelines", "terraform-azure-upgrade"]
}
```

Skills not listed in any grouping appear at the bottom (`"notGrouped": "bottom"`). skills.sh picks up changes the next time someone installs from the repo. There is no submission step; the repo appears on the leaderboard once people install from it.

## Docs site

The docs site is built with MkDocs (`mkdocs==1.6.1`) and `mkdocs-material==9.8.2`, pinned in [requirements-docs.txt](requirements-docs.txt) and configured in [mkdocs.yml](mkdocs.yml). Its address is <https://kdcllc.github.io/skills/>. [docs/index.md](docs/index.md) is the home page: an install section and a `## Skills` catalog grouped like `skills.sh.json`. Each skill has one page, `docs/skills/<name>.md`. The `agent-kit` page is `docs/skills/agent-kit/index.md`, with four more `agent-kit` pages in that folder. The existing `docs/agent-kit/` guide is published too, as the nav section "agent-kit guide".

[.github/workflows/pages.yml](.github/workflows/pages.yml) builds the site on pull requests and pushes to `master` that touch `docs/**`, `skills/*/README.md`, `mkdocs.yml`, `requirements-docs.txt`, `scripts/site/**`, or the workflow. It deploys to GitHub Pages only from `master`, or from a manual run. A repo admin must do one setup step once: Settings → Pages → Source: GitHub Actions.

Each skill page has a summary, exactly one `## How it works` heading, at least one `mermaid` diagram (`flowchart`, `sequenceDiagram`, or `stateDiagram-v2`; no `%%{init`), and a numbered walkthrough. It ends with the line `<!-- include-readme: <name> -->`. The hook `scripts/site/hooks.py` replaces that line at build time with the skill's README, without its H1 and with links rewritten. The same hook replaces the `<!-- adopters: totals -->` and `<!-- adopters: table -->` lines in [docs/used-by.md](docs/used-by.md) with content from `docs/data/adopters.json` (see [Adopters](#adopters-used-by-page)).

Build the site locally. The script creates or reuses a `.venv-docs` virtualenv from `requirements-docs.txt` and runs `mkdocs build --strict` into `site/`. `site/` and `.venv-docs/` are gitignored:

```bash
bash scripts/site/build.sh
bash scripts/site/build.sh --serve        # local preview server
bash scripts/site/build.sh --site-dir DIR # build somewhere else
```

Check the Mermaid diagrams. The script lints every Mermaid block in `docs/index.md` and `docs/skills/`, then renders each one with `npx -y @mermaid-js/mermaid-cli`, so it needs Node and Chromium. It runs Chromium with `--no-sandbox`; set `MERMAID_PUPPETEER_CONFIG` to override that. `--lint-only` skips rendering and never calls `npx`. This is for local use; CI does not render.

```bash
bash scripts/site/check-mermaid.sh
bash scripts/site/check-mermaid.sh --lint-only
```

`scripts/checks/site.sh` guards the site and runs inside `scripts/validate-skills.sh`. It is repo-wide, not tied to one skill, and needs only bash and standard tools. It fails with `error: site: ...` when:

- a skill under `skills/` has no complete page (the page is missing, it does not have exactly one `## How it works`, it has no Mermaid block, or it does not have exactly one include marker);
- the `mkdocs.yml` nav or the `docs/index.md` catalog does not link the page;
- a `docs/skills` page has no matching skill;
- an include marker names a missing README;
- a `TODO(site)` marker is left in;
- a Mermaid block is disallowed;
- a required site file is missing;
- a `SKILL.md` exists under `docs/`.

`tests/site/run.sh` tests the guard, the hook (`tests/site/test_hooks.py`, python3 stdlib `unittest`), and the Mermaid lint. It needs bash, git, and python3, and no network. The Validate workflow runs it in the step "Site tooling". Run it after changing anything under `scripts/site/` or the guard:

```bash
bash tests/site/run.sh
```

## Commercial surfaces

`scripts/checks/commercial.sh` is a repo-wide guard that runs inside `scripts/validate-skills.sh` and needs only bash, git (inside a work tree) and standard tools. It checks that `COMMERCIAL.md`, `SUPPORT.md`, `.github/FUNDING.yml`, `docs/teams.md`, `docs/case-studies/index.md`, and `docs/assets/agent-kit-hero.gif` exist; that the waitlist URL `https://kingdavidconsulting.com/agent-kit` appears in `README.md`, `COMMERCIAL.md`, `SUPPORT.md`, `docs/teams.md`, `docs/case-studies/index.md`, `skills/agent-kit/README.md`, and the three plugin manifests; that `README.md`, `COMMERCIAL.md`, `SUPPORT.md`, `docs/teams.md`, and `docs/case-studies/*.md` contain no `$<digit>` price; that `.github/FUNDING.yml` keeps the GitHub Sponsors and Buy Me a Coffee entries; that the hero GIF is a GIF89a file of at most 2 MiB; that `LICENSE` starts with `MIT License`; that no tracked file is larger than 5 MiB; and that the plugin directory build sources are sound: `scripts/directory/plugin.json` exists with `"license": "MIT"`, `"icon": "./assets/icon.png"` and a `privacyPolicyUrl` ending in `/PRIVACY.md`, `PRIVACY.md` exists, and `docs/assets/kdcllc-skills-icon.png` is a PNG file. Each failed check prints an `error: commercial: ...` line.

`tests/commercial/run.sh` is its suite (bash). The Validate workflow runs it in the step "Commercial surfaces". Run it after changing the guard or the guarded files:

```bash
bash tests/commercial/run.sh
```

`python3 scripts/demo/make-icon.py` regenerates the plugin icon (see [scripts/demo/README.md](scripts/demo/README.md)).

### Plugin directory build

`bash scripts/directory/build.sh [out-dir]` assembles the Claude plugin directory build: the tracked files under `skills/`, `scripts/directory/plugin.json` as `.claude-plugin/plugin.json`, `scripts/directory/README.md` as `README.md`, `LICENSE`, `PRIVACY.md` and the icon as `assets/icon.png`. The out-dir must be empty or absent; without one the script uses a new temporary directory. It stamps the built manifest with version `1.0.<commit count>`, while the source `plugin.json` keeps `1.0.0` as the template; on a shallow clone it warns and keeps the template version. [.github/workflows/claude-directory.yml](.github/workflows/claude-directory.yml) publishes the output to the `claude-directory` branch after a push to `master` that touches its inputs, or on a manual run from `master`. `tests/directory/run.sh` tests the build, and the Validate workflow runs it in the step "Plugin directory build". Run it after changing the build script or its inputs:

```bash
bash tests/directory/run.sh
```

## Adopters ("Used by" page)

[.github/workflows/adopters.yml](.github/workflows/adopters.yml) runs weekly (Mondays 04:17 UTC) and on demand. Its `refresh` job runs `scripts/adopters/refresh.py`, checks the result, and opens or updates a pull request from `bot/adopters-refresh` when `docs/data/adopters.json` changed. A read-only `build` job then runs `mkdocs build --strict` on that branch. Other checks do not run on these bot pull requests, so merge one only when `build` is green. The data contract is [scripts/adopters/README.md](scripts/adopters/README.md).

A maintainer does the one-time setup (the search token secret, two labels, and the Actions pull request setting) as listed in [scripts/adopters/README.md § Setup](scripts/adopters/README.md#setup), which also covers branch protection.

Registrations and removals arrive through the "List or remove my repo" issue form ([.github/ISSUE_TEMPLATE/adopter.yml](.github/ISSUE_TEMPLATE/adopter.yml)):

- To approve a listing request, verify that the requester owns the repository, then apply the `adopter-approved` label. The repository is then featured (shown first); the totals count every listed repository and say how many of them are featured.
- To honour a removal, add `owner/name` on its own line to `docs/data/adopters-optout.txt`. The repository is then neither listed nor counted from the next refresh.

`tests/adopters/run.sh` is the suite (bash, python3 and PyYAML; offline). The Validate workflow runs it in the step "Adopters tooling". Run it after changing the script, the workflow, the issue form or the data contract:

```bash
bash tests/adopters/run.sh
```

## Releases

Every skill is versioned and released on its own:

- **Version:** `metadata.version` in `skills/<name>/SKILL.md`, as `MAJOR.MINOR.PATCH`.
- **History:** `skills/<name>/CHANGELOG.md` in [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) format. The `## [Unreleased]` section is always at the top, and the first released `## [X.Y.Z]` heading must equal `metadata.version`. The validator enforces both.
- **Tag:** `<name>/vX.Y.Z`, for example `terraform-azure/v1.0.0`. After a merge to `master`, [.github/workflows/tag-on-merge.yml](.github/workflows/tag-on-merge.yml) creates and pushes the tag for every recorded version that has none. [.github/workflows/release.yml](.github/workflows/release.yml) is started by that workflow, or by a tag a person pushes by hand. It checks that the tag matches `metadata.version` and creates a GitHub release titled `<name> vX.Y.Z` with that version's changelog section as its notes.

How users get updates:

- `npx skills`, Claude Code, Copilot CLI, Codex, and Cursor install from the default branch unless the user pins a ref. Marketplace entries don't set `version`, so Claude Code tracks the latest commit.
- Users pin one skill with `npx skills add kdcllc/skills#<name>/vX.Y.Z --skill <name>`.
- `gh skill install` uses the latest GitHub release of the repo, which is whichever skill was released last. Because every tag is cut from the tip of `master`, that release contains the current version of every skill.

### Which number to bump

Bump only the skill whose folder changed. A change confined to repo tooling (`scripts/`, `.github/`, `templates/`, the README) ships nothing to users and gets no release.

| Bump | When |
| --- | --- |
| MAJOR | Users must act: renamed or removed files the skill tells agents to copy, a changed layout or naming contract in what the skill generates, a raised minimum tool or provider version, or a changed default. Add an `### Upgrade notes` subsection. |
| MINOR | New capability that keeps existing output valid: a new menu item, template, reference, or optional input. |
| PATCH | Fixes and clarifications that don't change what the skill generates. |

When skills link to each other (like the four `terraform-azure*` skills), a change to one that breaks a sibling's instructions needs a release of both.

### Release steps

1. While you work, write the notes under `## [Unreleased]` in `skills/<name>/CHANGELOG.md` for every skill whose folder you change.
2. Before the pull request is opened or updated for review, for every skill whose folder it changes:

   - pick the bump with the table above;
   - set `metadata.version` in `skills/<name>/SKILL.md` to the new version;
   - insert `## [X.Y.Z] - YYYY-MM-DD` directly under `## [Unreleased]` in `skills/<name>/CHANGELOG.md`, so Unreleased is empty and the notes sit under the new heading. The date is the day the pull request is opened;
   - name the new versions in the pull request description.

   One bump per skill per pull request: later commits add their notes under the same heading and raise the bump only if they add an entry with a higher impact. If another pull request released the same skill first, rebase and pick the next version again.

   After the bump, `bash skills/skill-versioning/scripts/skill-status.sh` shows the new VERSION ahead of LAST_TAG, UNRELEASED 0, and the NEXT text `release prepared (tag <name>/vX.Y.Z pending)`.

   `.github/workflows/validate.yml` runs `scripts/check-skill-versions.sh` against the base branch on every pull request and fails it when a changed skill folder lacks a higher version, the matching dated heading or an empty Unreleased section. Run the same check locally with `bash scripts/check-skill-versions.sh origin/master`.
3. Merge to `master`. [.github/workflows/tag-on-merge.yml](.github/workflows/tag-on-merge.yml) then creates and pushes the tag `<name>/vX.Y.Z` for each newly recorded version and starts `release.yml` for it. There is no manual step.
4. Fallback, when the tag does not exist yet (the workflow did not run, or failed before pushing it): on an up-to-date, clean `master`, run

   ```bash
   bash scripts/release-skill.sh <name> X.Y.Z
   git push origin <name>/vX.Y.Z
   ```

   Because `X.Y.Z` already is the recorded version, the script only validates and creates the annotated tag. It never pushes, and it stops if the tag already exists. A tag pushed by a person starts `release.yml` by itself.

   When the tag was pushed but its release was not started, the script stops on "tag already exists". Start the release with `gh workflow run release.yml --ref <name>/vX.Y.Z`.

   If a pull request was merged without a bump, the same command bumps as well: it promotes `## [Unreleased]` to `## [X.Y.Z] - <today>`, sets `metadata.version`, runs the validator, commits `release: <name> vX.Y.Z`, and creates the tag. Push the commit and the tag together, as the script prints:

   ```bash
   git push origin master <name>/vX.Y.Z
   ```

The tag-on-merge workflow runs on every push to `master` that touches `skills/`, and can be started by hand on `master`. It runs `scripts/tag-released-skills.sh --push`, and its job summary lists the tags it created and, for a release that was not started, the command to start it. A rejected tag push is retried twice. If it still fails, that tag is dropped and the other tags are still pushed, and the job fails; start the workflow again by hand on `master` (`gh workflow run tag-on-merge.yml --ref master`) to retry the missing tag. `tests/release/run.sh` is the suite for `scripts/tag-released-skills.sh`, `scripts/check-skill-versions.sh` and the `skill-status.sh` states (bash and git only); it runs in `.github/workflows/validate.yml`. Run it after changing any of them:

```bash
bash tests/release/run.sh
```

**`agent-kit` has more files to update.** Its install pin and emit test goldens encode the version, and its tests check them, so the same pull request that sets the version also updates those files. The steps are in [docs/agent-kit/guide/contributing.md](docs/agent-kit/guide/contributing.md#version-and-releases).

Never create a release tag by hand (the fallback in step 4 is the only case), and never edit `metadata.version` outside a pull request that changes that skill. `gh skill publish --dry-run` (`gh` 2.90 or newer) is still useful as an extra check, but let the release workflow create the releases. The repo needs the `agent-skills` topic for `gh skill` discovery: `gh repo edit kdcllc/skills --add-topic agent-skills`.
