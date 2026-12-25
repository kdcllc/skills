# Case study: moedim-book-platform

## What it is

[moedim-book-platform](https://github.com/kdcllc/moedim-book-platform) is a small publishing platform for Messianic Jewish books, from manuscript help through generated art to a hosted reader and a print PDF. The first release is a free friends-and-family MVP with no payments. The MVP book, The Story of Hanukkah, is a swipeable, installable picture book with read-aloud, offline reading and a print PDF.

## How agent-kit was used

The repository has agent-kit 2.7.2 installed for Claude Code, according to its install manifest. The manifest records the autonomous loop, the research workflow, hook telemetry and the kit guard as enabled. The checkout holds 3 agent-kit goal folders. The telemetry hooks logged an event each time the main session or a subagent stopped, which is the source of the token figures below.

## Figures from git

There are no tagged releases. The history records 15 merged pull requests.

| Measure | Value |
| --- | --- |
| Merged pull requests | 15 |
| Commits | 98 |
| First commit | 2026-12-09 |
| Latest commit | 2026-12-24 |
| Agent-kit goal folders | 3 |

## Figures from hook telemetry

The telemetry covers part of the history: it starts on 2026-12-13, after the first commit.

| Measure | Value |
| --- | --- |
| Events | 694 |
| Distinct sessions | 11 |
| First event | 2026-12-13 |
| Last event | 2026-12-24 |
| Input tokens | 12,944 |
| Output tokens | 4,905,198 |
| Cache-write tokens | 26,211,324 |
| Cache-read tokens | 938,682,614 |
| Cache hit rate | 97.3% |

Cache hit rate is cache-read tokens divided by the sum of input, cache-write and cache-read tokens. See [Methodology](methodology.md) for the commands. [Back to case studies](index.md).
