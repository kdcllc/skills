---
title: "Tracking agent-kit adopters and a Used-by page"
topic: agent-kit-adoption-tracking
date: 2026-12-28
status: shipped
recheck_by: 2027-06-28
shipped_in: []
goals: [agent-kit-used-by]
supersedes: []
memory: [20261228T143440Z-b199f6f8]
---

# Tracking agent-kit adopters and a Used-by page

## Question

How can we find repositories, above all public GitHub repos, that installed agent-kit, and
publish them automatically on the docs site? We want a scheduled GitHub Actions workflow and a
"Used by" page, without breaking the kit's no-network stance or GitHub's terms.

## Load-bearing conclusions

- The committed `orchestration-kit.manifest.json` is the best marker. Emit never gitignores it in
  consumer repos (`bin/emit.sh` writes only `_kit/`, `_memory/.index/`, `_memory/raw/` and
  `_memory/work/` to `.gitignore`), and its first keys are fixed (`"kit": "agent-kit"`, `kitVersion`).
- The only programmatic way to find adopters is `GET /search/code`, which runs on the legacy query
  syntax. It allows 10 requests per minute, returns at most 1,000 results per query, searches only
  default branches, and skips archived repos, most forks and repos inactive for a year. It also
  ignores punctuation, so check each hit by fetching the manifest through the contents API. Expect
  very high precision and moderate recall. Report results as "validated public adopters we can
  see", not a total.
- Keep a registry of repos already found and re-check them through the contents API each run.
  That covers repos that drop out of the search index.
- GitHub's dependency graph and "Used by" counter cannot see copied-in installs. Only a published
  Action that adopters reference would show up, and GitHub has no dependents API (scraping
  conflicts with AUP §7).
- Channel numbers are anonymous totals. skills.sh counts installs per skill (its API needs a Vercel
  OIDC token, and the counts can be inflated). The Claude directory shows sparse or stale counts.
  GitHub traffic covers 14 days and needs push access. Release `download_count` counts only
  uploaded assets. Cursor and `gh skill` publish nothing.
- Consent decides who gets named. List repos by name only with an opt-in signal (a manifest flag,
  the `agent-kit` topic, or a registration issue). Show everyone else in aggregate counts only, and
  store non-consenting repos as salted hashes.
- Opt-in that never phones home fits the kit: a manifest flag, a suggested topic, and a printed
  pre-filled issue URL. Do not add an install ping.

## Per-question findings

Confidence: **high** = documented by an official source · **medium** = several
independent sources agree · **low** = inferred or single community source.

### Discovery on GitHub (A1–A3)

- **Search API.** REST `/search/code`, legacy syntax, 10 requests per minute, 1,000 results, 4,000
  repos scanned, default branch only. No archived repos, forks only in special cases. Files must be
  under 384 KB. [1][2] — confidence: high
- **Queries.** Primary: `filename:orchestration-kit.manifest.json agent-kit`. Root-only:
  `filename:orchestration-kit.manifest.json path:/ kitVersion`. The report's backup query on
  `ORCHESTRATION.md` does **not** work, because that template has no "kdcllc". Use
  `filename:memory-protocol.md kdcllc` instead, or add a deliberate marker. — confidence: high
  (verified in the codebase)
- **Token.** `GITHUB_TOKEN` is accepted, but searching all public repos is tied to a signed-in
  personal account. Use a fine-grained PAT (public read-only) or test `GITHUB_TOKEN` once. [2][3]
  — confidence: medium
- **"Used by" counter.** Counts only package manifests and workflow `uses:` references. There is no
  dependents API. [4][5] — confidence: high

### Channels (B5)

- skills.sh: per-skill `installs` through `/api/v1/skills/...`, Vercel OIDC token, opt-out telemetry,
  counts shown to be manipulable. [6][7] — confidence: medium
- GitHub traffic: 14 days, push access. Releases: `download_count` per uploaded asset. [8] —
  confidence: high
- Claude directory, Cursor, `gh skill`: no publisher stats documented. — confidence: medium

### Opt-in and privacy (C6–C7)

- ADOPTERS.md by PR (CNCF), issue form, a printed pre-filled issue URL, and a repo topic all leave
  the network action to the user. [9] — confidence: high
- AUP §7: API collection is not scraping, but personal information may be used only for the purpose
  the user authorized. A username in a repo path counts as personal data under GDPR. [10] —
  confidence: medium (re-quote §7 from docs.github.com; several of the report's citations are
  third-party copies)

### Build (D8–D10)

- Weekly cron plus manual dispatch. Search, then merge with the registry, topic hits and
  registration issues. Fetch the manifest and require `kit == "agent-kit"`. Drop forks, private
  repos, `kdcllc/*` and opt-outs. Sort the output deterministically and open a PR only when it
  changed. — confidence: medium (design)
- Render at build time by extending the existing `scripts/site/hooks.py` (`on_page_markdown`)
  rather than adding mkdocs-macros. Read the data file and keep the strict build passing. —
  confidence: high (verified in the codebase)
- No hosted service exists for "who uses my copied-in template". The Copier and pre-commit
  ecosystems rely on code search the same way. — confidence: low

## Decisions

- **Adopted:** none yet (status `ingested`). Proposed: manifest code search with validation and a
  registry, a named list only with opt-in, aggregates for the rest, and rendering through the
  existing site hook.
- **Rejected (proposed):** network install ping (conflicts with the no-network stance), dependents
  scraping (AUP §7), README badge hit counter (needs hosting, CDN-cached), client-side API fetch on
  the page.

## Open questions

- Naming policy for org-owned repos found by search with no opt-in.
- Whether `GITHUB_TOKEN` returns all public code-search matches (one live test).
- Installer flag `flags.public_listing` → `options.public_listing` (an agent-kit MINOR release,
  goldens and pin updated, SKILL.md is at 499 of 500 lines) now or later.
- skills.sh read path without Vercel OIDC; Anthropic and Cursor publisher stats.
- GitLab.com instance-wide `scope=blobs` search with a free token. Azure DevOps search is limited to
  one organization.

## Sources

1. [Searching code (legacy)](https://docs.github.com/en/search-github/searching-on-github/searching-code) — GitHub Docs, accessed 2026-12-28
2. [REST API endpoints for search](https://docs.github.com/en/rest/search/search) — GitHub Docs, accessed 2026-12-28
3. [Changes to the code search API](https://github.blog/changelog/2023-03-10-changes-to-the-code-search-api/) — GitHub Changelog, 2023-03-10
4. [About the dependency graph](https://docs.github.com/code-security/supply-chain-security/understanding-your-software-supply-chain/about-the-dependency-graph) — GitHub Docs, accessed 2026-12-28
5. [github-dependents-info](https://github.com/nvuillam/github-dependents-info) — nvuillam, accessed 2026-12-28
6. [skills.sh API Reference](https://www.skills.sh/docs/api) — skills.sh, accessed 2026-12-28
7. [skills.sh Privacy](https://www.skills.sh/privacy) — skills.sh, accessed 2026-12-28
8. [REST API endpoints for repository traffic](https://docs.github.com/en/rest/metrics/traffic) — GitHub Docs, accessed 2026-12-28
9. [cncf/project-template ADOPTERS.md](https://github.com/cncf/project-template/blob/main/ADOPTERS.md) — CNCF, accessed 2026-12-28
10. [GitHub Acceptable Use Policies](https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies) — GitHub Docs, accessed 2026-12-28
