# Used by

Once a week, a GitHub code search looks for the committed `orchestration-kit.manifest.json` that [agent-kit](skills/agent-kit/index.md) writes, and each hit is validated. Every public, non-archived repository with a valid committed manifest is listed here with a link to it, unless it is on the opt-out list. Repositories that opted in are featured and shown first. Only the default branches of public repositories are seen, so the list is a floor, not a total.

<!-- adopters: totals -->

## Listed repositories

<!-- adopters: table -->

## Add or feature your repository

Commit the manifest and the next weekly refresh lists your repository, with a link. If the search has not found it yet, open the "List or remove my repo" [issue form](https://github.com/kdcllc/skills/issues/new?template=adopter.yml) and choose "List my repository" to register it. To be featured (shown first), do one of these:

- When installing agent-kit 2.10.0 or later, answer yes to the public-listing question ("Feature this repository on the agent-kit Used by page?" from 2.10.1). The installer writes `options.public_listing: true` into the manifest, and once the committed manifest is found by code search, the weekly refresh features the repository, provided it is public on GitHub and not on the opt-out list.
- Add the `agent-kit` topic by running `gh repo edit --add-topic agent-kit` in your repository.
- Open the "List or remove my repo" [issue form](https://github.com/kdcllc/skills/issues/new?template=adopter.yml) and choose "List my repository". The repository is featured after a maintainer approves it.

## Remove your repository

Removing the `agent-kit` topic, or setting `options.public_listing` to `false`, only un-features the repository: it stays in the list while its manifest is found. To leave the list, open the "List or remove my repo" [issue form](https://github.com/kdcllc/skills/issues/new?template=adopter.yml) and choose "Remove my repository". A maintainer then adds the repository to the opt-out list (kept off this site but visible in the repository), and it is neither listed nor counted. A repository featured through an approved issue stays featured even if the issue is closed; a maintainer removing the `adopter-approved` label un-features it, and the opt-out list removes it from the page and the totals.

## What this page collects

For a listed repository: the repository name, URL, owner type, description, stars and the manifest fields `kitVersion`, `harnesses`, `primary` and `installedAt`. No avatars, email addresses or names of people are collected. Repositories on the opt-out list are not listed or counted.

Read the [case studies](case-studies/index.md) to see how two projects use agent-kit.
