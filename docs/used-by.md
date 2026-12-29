# Used by

Once a week, a GitHub code search looks for the committed `orchestration-kit.manifest.json` that [agent-kit](skills/agent-kit/index.md) writes, and each hit is validated. Only the default branches of public repositories are seen, so the figure is a floor, not a total.

<!-- adopters: totals -->

## Listed repositories

<!-- adopters: table -->

## Add your repository

Your repository is named here only if you opt in. Commit the manifest, then do one of these:

- When installing agent-kit 2.10.0 or later, answer yes to "List this repository on the agent-kit Used by page?". The installer writes `options.public_listing: true` into the manifest, and once the committed manifest is found by code search, the weekly refresh names the repository, provided it is public on GitHub and not on the opt-out list.
- Add the `agent-kit` topic by running `gh repo edit --add-topic agent-kit` in your repository.
- Open the "List or remove my repo" [issue form](https://github.com/kdcllc/skills/issues/new?template=adopter.yml) and choose "List my repository". The listing appears after a maintainer approves it.

## Remove your repository

Remove the `agent-kit` topic, or open the "List or remove my repo" [issue form](https://github.com/kdcllc/skills/issues/new?template=adopter.yml) and choose "Remove my repository". If your manifest sets `options.public_listing` to `true`, removing the topic is not enough: change that setting too, or use the form. A repository listed through an approved issue is removed with the form's "Remove my repository"; removing the topic does not delist it. After a removal request through the form, a maintainer adds the repository to the opt-out list (kept off this site but visible in the repository), so it also leaves the totals.

## What this page collects

For a listed repository: the repository name, URL, owner type, description, stars and the manifest fields `kitVersion`, `harnesses`, `primary` and `installedAt`. No avatars, email addresses or names of people are collected. Repositories that are not listed appear only in the totals.

Read the [case studies](case-studies/index.md) to see how two projects use agent-kit.
