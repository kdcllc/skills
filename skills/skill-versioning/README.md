# skill-versioning

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/skill-versioning)

Keeps each skill in a multi-skill repository (`skills/<name>/SKILL.md`) on its own semantic version and changelog. It records changes under `## [Unreleased]`, picks the MAJOR, MINOR or PATCH bump, and cuts per-skill releases tagged `<name>/vX.Y.Z` without pushing.

## Install

```bash
npx skills add kdcllc/skills --skill skill-versioning
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills skill-versioning` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#skill-versioning/vX.Y.Z --skill skill-versioning` ([releases](https://github.com/kdcllc/skills/releases)) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Use it after editing, adding or importing files under `skills/<name>/`, or when you want to version, bump, release or tag a skill, or see which skills need a release.

- Recording a change adds a line under `## [Unreleased]` in that skill's `CHANGELOG.md`. It does not bump the version.
- Releasing happens only when you ask. The skill proposes a version, waits for your confirmation, and then runs `scripts/release-skill.sh` if the repo has one. Otherwise it follows the manual steps in the references. It never pushes unless you ask.

Example prompts:

- "Use skill-versioning to record my changes to the foo skill."
- "Which skills need a release?"
- "Release foo as a new version."

To check where each skill stands, run from the repo root (read-only):

```bash
bash <this-skill>/scripts/skill-status.sh
bash <this-skill>/scripts/skill-status.sh my-skill
```

### Record a change after editing a skill

**You say:** "Use skill-versioning to record my changes to the foo skill."

**What the agent does:**

1. Lists the touched skills with `git status --porcelain -- skills/` (Workflow 1: record a change).
2. Opens `skills/foo/CHANGELOG.md` and adds one line under `## [Unreleased]`, inside the right heading (`### Added`, `### Changed`, `### Fixed` and so on).
3. Adds or extends `### Upgrade notes` if people who installed the skill must act.
4. Leaves `metadata.version` alone. It bumps nothing here.

**What you get:** an edited `skills/foo/CHANGELOG.md` and no version change.

### See which skills need a release

**You say:** "Which skills need a release?"

**What the agent does:**

1. Runs `bash <this-skill>/scripts/skill-status.sh` from the repo root (Check the current state).
2. Reads the `NEXT` column and tells you which skills need a release, a first tag or a changelog entry.

**What you get:** the table the script prints. Its columns are `SKILL`, `VERSION`, `LAST_TAG`, `CHANGED`, `DIRTY`, `UNRELEASED` and `NEXT`. A one-skill run (`skill-status.sh skill-versioning`) looks like this. The version, tag and `NEXT` values are illustrative and vary with the repo state:

```text
SKILL                        VERSION   LAST_TAG                           CHANGED  DIRTY  UNRELEASED NEXT
skill-versioning             0.1.3     skill-versioning/v0.1.3            0        no     0          up to date
```

**Run it yourself:** `bash <this-skill>/scripts/skill-status.sh`. It is read-only.

### Release a skill

**You say:** "Release foo as a new version."

**What the agent does:**

1. Runs the status script and releases only a skill with entries under Unreleased, or a first release whose version is already recorded (Workflow 2: release a skill).
2. Picks the bump from the highest-impact entry: MAJOR for `### Upgrade notes`, `### Removed` or a breaking `### Changed`; MINOR for `### Added`; PATCH for `### Fixed` or `### Security`. Below `1.0.0` a breaking change bumps MINOR.
3. States the proposed `foo X.Y.Z` with the reason and waits for your confirmation.
4. Makes sure the changelog notes are committed and the tree is clean, on the default branch.
5. Runs `bash scripts/release-skill.sh foo X.Y.Z` if the repo has that script, which promotes Unreleased, bumps the version, validates, commits and tags. Otherwise it follows `references/changelog-and-release.md`.

**What you get:** the tag `foo/vX.Y.Z` and the publish command `git push origin <branch> foo/vX.Y.Z`. It pushes only if you ask.

## Requirements

- bash for the status script, and git.
- A repository laid out as `skills/<name>/SKILL.md`. Not for single-skill repos with one repo-wide version.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/changelog-and-release.md](references/changelog-and-release.md) — how to write entries, adopt versioning, and release by hand
