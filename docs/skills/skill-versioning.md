# skill-versioning

Keeps every skill in a multi-skill repository (`skills/{name}/SKILL.md`) on its own semantic version and changelog. It records each change to a skill folder under `## [Unreleased]`, picks the MAJOR, MINOR, or PATCH bump, and cuts per-skill releases tagged `{name}/vX.Y.Z` without pushing. Use it after editing, adding, or importing files under `skills/{name}/`, or when you ask to version a skill, update a changelog, bump or release a skill, or check which skills need a release.

## How it works

```mermaid
flowchart TD
    A["Edit files under skills/name/"] --> B["Record change under Unreleased in CHANGELOG.md"]
    B --> C["skill-status.sh shows NEXT per skill"]
    C --> D{"User asks to release?"}
    D -- "no" --> Z["Stop: no bump, nothing pushed"]
    D -- "yes" --> E["Pick bump from highest-impact entry"]
    E --> F{"User confirms name X.Y.Z?"}
    F -- "no" --> Z
    F -- "yes" --> G["scripts/release-skill.sh name X.Y.Z"]
    G --> H["Report tag and push command"]
```

1. After editing a skill, the skill lists touched skills with `git status --porcelain -- skills/` and adds one line under `## [Unreleased]` in each `skills/<name>/CHANGELOG.md`, in the right category heading. It does not bump `metadata.version` at this step.
2. If users must act on the change, it adds or extends `### Upgrade notes` with the exact action.
3. Run `bash <this-skill>/scripts/skill-status.sh` (read-only) to see what each skill needs in its `NEXT` column.
4. Only when you ask for a release, it picks the bump: MAJOR for upgrade notes, removals, or breaking changes; MINOR for additions or compatible changes; PATCH for fixes only. Below `1.0.0`, a breaking change bumps MINOR.
5. It states the proposed `<name> X.Y.Z` with the reason and gets your confirmation before tagging.
6. It runs `bash scripts/release-skill.sh <name> X.Y.Z` if the repo has it, otherwise follows the manual steps in `references/changelog-and-release.md`.
7. It reports the tag and the publish command (`git push origin <branch> <name>/vX.Y.Z`) and pushes only if you ask.

<!-- include-readme: skill-versioning -->
