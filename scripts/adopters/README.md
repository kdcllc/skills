# Adopters data contract

This file defines what `scripts/adopters/refresh.py`, the refresh workflow, the registration issue form, the "Used by" page and their tests build against. The script uses the Python standard library only and runs with `python3 -I`.

## Data file

Path: `docs/data/adopters.json`. No other keys than the ones below are allowed at any level. Key order is part of the contract.

### Top level

| # | Key | Type | Value |
|---|-----|------|-------|
| 1 | `schemaVersion` | integer | `2` when written; readers also accept `1` (see Schema versions) |
| 2 | `generatedAt` | string | `YYYY-MM-DD` |
| 3 | `method` | string | the fixed string below |
| 4 | `totals` | object | see Totals |
| 5 | `named` | array | see Named entries |

The `method` string is exactly:

```text
Public GitHub repositories with a validated agent-kit manifest at the root. All validated public repositories found are listed; those that opted in are featured; opted-out repositories are neither listed nor counted.
```

### Schema versions

Written documents have `schemaVersion` `2`: `named` holds every validated repo that is not archived and not opted out, not only opted-in ones. A reader (`load_data`, which checks the existing data file before a refresh, and `--check`) also accepts `schemaVersion` `1` and applies the version 1 rules to that file: the old method string (`Only repositories that opted in are listed by name; all others are counted in totals.`), no `totals.featured`, no `found` basis, and order `(-stars, repo.lower())`. So the first refresh after this change reads the existing version 1 file, and the file it writes is version 2. Any other `schemaVersion` is invalid.

### Totals

| # | Key | Type | Value |
|---|-----|------|-------|
| 1 | `validatedPublicRepos` | integer | all validated repos, archived ones included |
| 2 | `named` | integer | length of the `named` array |
| 3 | `featured` | integer | entries of `named` whose `listingBasis` is not `found` (version 2 only) |
| 4 | `archived` | integer | validated repos that are archived |
| 5 | `byKitVersion` | object, string to integer | repos per `kitVersion` |
| 6 | `byHarness` | object, string to integer | repos per harness; a repo counts once for each distinct harness it lists |
| 7 | `byForge` | object, string to integer | repos per manifest `options.forge`; `unknown` when absent or not allowed |

The three maps cover every validated repo (archived included). Their keys are sorted ordinally (Python `sorted()`). A key with a zero count is not written.

### Named entries

| # | Key | Type | Value |
|---|-----|------|-------|
| 1 | `repo` | string | `owner/name`, the `full_name` of the repo response |
| 2 | `url` | string | `https://github.com/` followed by `repo` |
| 3 | `ownerType` | string | `User` or `Organization` (`owner.type`) |
| 4 | `listingBasis` | string | `manifest-flag`, `topic`, `issue` or `found` (`found` is version 2 only) |
| 5 | `description` | string | `description` from the API, stored as-is; empty string when null |
| 6 | `stars` | integer | `stargazers_count` |
| 7 | `kitVersion` | string | from the manifest |
| 8 | `harnesses` | array of strings | from the manifest, in manifest order, duplicates removed |
| 9 | `primary` | string | from the manifest |
| 10 | `installedAt` | string | `YYYY-MM-DD`, from the manifest |
| 11 | `firstSeen` | string | `YYYY-MM-DD` |

An entry is featured when its `listingBasis` is not `found`. The schema has no avatar, email or real-name field, and none may be added. `description` is untrusted text: the renderer must escape it.

`named` lists every validated repo that is not archived and not opted out. `firstSeen` is carried forward from the current data file for a repo already in `named` (matched case-insensitively, by the response `full_name` or by the registry name it was requested as). Otherwise it is the run date.

### Ordering

`named` is sorted featured first, then `stars` descending, then `repo` ascending (ordinal, case-insensitive): key `(listingBasis == "found", -stars, repo.lower())`. A version 1 file is sorted by `(-stars, repo.lower())`.

### Serialization and churn

The file is UTF-8, `json.dumps(data, indent=2, ensure_ascii=False)` plus one trailing newline.

`generatedAt` changes only when any other byte of the file would change. Build the new document with the current `generatedAt`, serialize it, and compare it with the current file. If the bytes are equal, write nothing. Otherwise set `generatedAt` to the run date and write the file. A missing data file is treated as an empty registry and is created.

## Candidate sources

Collect candidates from these sources, in this order:

1. Code search, query `filename:orchestration-kit.manifest.json agent-kit`.
2. Code search, query `filename:orchestration-kit.manifest.json kitVersion`.
3. Repository search, query `topic:agent-kit`.
4. Issues on `kdcllc/skills` with label `adopter-approved` (state `all`).
5. Every repo already in `named` of the current data file (the registry).

### Requests

Query strings are built with `urllib.parse.urlencode(params, quote_via=urllib.parse.quote)`, where `params` keeps the order shown. `page` starts at 1.

| Source | Path | Parameters, in order | Candidate name |
|--------|------|----------------------|----------------|
| 1, 2 | `/search/code` | `q`, `per_page=100`, `page` | `items[].repository.full_name` |
| 3 | `/search/repositories` | `q`, `per_page=100`, `page` | `items[].full_name` |
| 4 | `/repos/kdcllc/skills/issues` | `labels=adopter-approved`, `state=all`, `per_page=100`, `page` | the `Repository` field of `body` |

### Pagination and rate rules

- Each code search query, the repository search and the issues list read pages of 100, at most 10 pages, and stop at a page with fewer than 100 items. Search responses hold the array in `items`; the issues list is the array itself.
- A 404 on a search or issues request counts as an empty page.
- In live mode, consecutive search requests (code search and repository search, retries included) are spaced at least 6.5 s apart. With `--fixtures` the spacing is 0 s. The issues list needs no spacing.

### Issue parsing

An issue form renders each field as a `### <label>` heading followed by its value. The value of a section is its first non-blank line, stripped.

- An issue is a candidate only when its `Action` section reads exactly `List my repository`. `Remove my repository` issues are ignored by the script; the maintainer adds the repo to the opt-out file.
- The `Repository` section holds `owner/name` or `https://github.com/owner/name`; the `https://github.com/` prefix (and one trailing `/` or `.git`) is removed before the name rule below.
- Items that have a `pull_request` key are skipped. A null body or a missing section means the issue is ignored.

### Merging candidates

A candidate name must fully match `[A-Za-z0-9-]+/[A-Za-z0-9._-]+`, and the name part must not be `.` or `..`; other names are ignored. Names are merged case-insensitively, and the first spelling seen (in source order) is the one used in request paths. Remember every source each candidate came from. After validation, merge again by the response `full_name`, combining sources.

## Validation

A candidate is validated when both requests succeed:

1. `GET /repos/{owner}/{repo}` returns a repo with `private: false` and `fork: false`, and `owner.type` of `User` or `Organization`.
2. `GET /repos/{owner}/{repo}/contents/orchestration-kit.manifest.json` returns a base64 file (`encoding` is `base64`; remove newlines from `content` before decoding) whose UTF-8 JSON object has `kit == "agent-kit"` and a string `kitVersion`.

Anything else is dropped silently (no output names the repo). `kdcllc/skills` and every repo listed in the opt-out file are also dropped, case-insensitively, checked against both the candidate name and the response `full_name`; an excluded candidate name is not requested at all.

For the two validation requests only, an HTTP 451, or a 403 with neither `Retry-After` nor `X-RateLimit-Remaining: 0`, is final for that candidate, like a 404: it is not retried and the candidate is dropped. Search, repository-search and issue-listing requests keep the retry and exit-`3` rules in § CLI.

### Sanitizing

Manifests are untrusted third-party input. A manifest is dropped unless all of these hold (use `re.fullmatch`, so a trailing newline fails):

| Manifest key | Rule |
|--------------|------|
| `kitVersion` | string matching `^[0-9]+\.[0-9]+\.[0-9]+$` |
| `installedAt` | string matching `^[0-9]{4}-[0-9]{2}-[0-9]{2}$` |
| `harnesses` | non-empty array, every item in `claude-code`, `cursor`, `copilot`, `codex` |
| `primary` | one of `claude-code`, `cursor`, `copilot`, `codex` |

`options.forge` is kept when it is `github`, `azuredevops`, `gitlab` or `none`. Any other value, a missing value, or an `options` that is not an object becomes `unknown`. Only these sanitized values enter the data file.

## Classification

For each validated repo:

- Archived (`archived: true`): counts in `validatedPublicRepos` and `archived`, and is never named.
- Otherwise it is always named. Its basis is the first opt-in basis that applies:
  1. `manifest-flag`: manifest `options.public_listing` is the JSON boolean `true`. agent-kit 2.10.0 and later writes this key from the installer's `flags.public_listing` answer.
  2. `topic`: the repo response `topics` contains `agent-kit`.
  3. `issue`: it came from an `adopter-approved` issue (source 4).
  4. `found`: none of the above applies. The repo is listed but not featured.

An entry with basis 1, 2 or 3 is featured. The basis is re-evaluated on every run. Being in the registry (source 5) is not an opt-in signal by itself. The registry holds every listed repo, so `firstSeen` is carried forward for all of them.

A `Remove my repository` issue is not a candidate source and does not remove a listing; only the opt-out file does.

## Opt-out

File: `docs/data/adopters-optout.txt`. One `owner/name` per line. `#` starts a comment (the rest of the line is ignored), surrounding whitespace is stripped, and blank lines are ignored. An opted-out repo is neither named nor counted. Opting out is the only way to leave the list.

The file is never published on the site: `mkdocs.yml` sets `exclude_docs: data/adopters-optout.txt`.

## Fixtures

`--fixtures DIR` replaces the HTTP layer with `DIR/responses.json`. No network is used and nothing sleeps.

- The file is a JSON object. Each key is `GET <path-with-query>` exactly as the script requests it, without scheme or host.
- Each value is `{"status": <int>, "body": <json>}`, with an optional `"headers": {"<name>": "<value>"}` (header names are case-insensitive), so `Retry-After` and `X-RateLimit-Reset` paths can be tested offline.
- A value may be a list of such objects: successive responses for the same key, one per attempt, the last one repeating.
- A request with no key is a 404.

Worked example: one candidate found by the first code search and listed by topic.

```json
{
  "GET /search/code?q=filename%3Aorchestration-kit.manifest.json%20agent-kit&per_page=100&page=1": {
    "status": 200,
    "body": {"total_count": 1, "items": [{"repository": {"full_name": "example-org/demo"}}]}
  },
  "GET /repos/example-org/demo": {
    "status": 200,
    "body": {
      "full_name": "example-org/demo", "private": false, "fork": false, "archived": false,
      "owner": {"type": "Organization"}, "description": null, "stargazers_count": 3,
      "topics": ["agent-kit"]
    }
  },
  "GET /repos/example-org/demo/contents/orchestration-kit.manifest.json": {
    "status": 200,
    "body": {
      "encoding": "base64",
      "content": "eyJraXQiOiJhZ2VudC1raXQiLCJraXRWZXJzaW9uIjoiMS4wLjAiLCJpbnN0YWxsZWRBdCI6IjIwMjYtMTItMDEiLCJoYXJuZXNzZXMiOlsiY2xhdWRlLWNvZGUiXSwicHJpbWFyeSI6ImNsYXVkZS1jb2RlIiwib3B0aW9ucyI6eyJmb3JnZSI6ImdpdGh1YiJ9fQ=="
    }
  }
}
```

The other request keys, for reference:

```text
GET /search/code?q=filename%3Aorchestration-kit.manifest.json%20kitVersion&per_page=100&page=1
GET /search/repositories?q=topic%3Aagent-kit&per_page=100&page=1
GET /repos/kdcllc/skills/issues?labels=adopter-approved&state=all&per_page=100&page=1
```

## CLI

```text
python3 -I scripts/adopters/refresh.py [--data PATH] [--optout PATH] [--fixtures DIR] [--date YYYY-MM-DD]
python3 -I scripts/adopters/refresh.py --check PATH
```

| Flag | Default | Meaning |
|------|---------|---------|
| `--data PATH` | `docs/data/adopters.json` | data file to read and write |
| `--optout PATH` | `docs/data/adopters-optout.txt` | opt-out list; it must exist |
| `--fixtures DIR` | none (live API) | offline responses |
| `--date YYYY-MM-DD` | today in UTC | run date |
| `--check PATH` | none | validate a data file against the schema only; no other flag is allowed with it |

Relative paths resolve against the current directory.

| Exit | Meaning |
|------|---------|
| `0` | ok |
| `1` | `--check` found schema errors (invalid JSON included) |
| `2` | usage: bad flag, flag combination or date; no token in live mode; unreadable or invalid input file (data, opt-out, fixtures, or the `--check` path; a missing data file is not an error) |
| `3` | API failure: a non-404 error after 3 attempts, or rate limit exhausted |

On exit `2` or `3` the data file is left untouched.

### `--check` rules

- Every object has exactly the keys above, in order, with the listed types (a boolean is not an integer). Counts and `stars` are not negative.
- `schemaVersion` is `1` or `2`. A version 1 file is checked under the version 1 rules (see Schema versions); a version 2 file under the rules below. `method` is the fixed string of that version, and dates, `kitVersion`, `ownerType`, `listingBasis`, `harnesses` (no duplicates) and `primary` follow the rules above.
- `repo` is a valid candidate name and unique case-insensitively; `url` matches it.
- Map keys are sorted. `byHarness` keys are allowed harnesses; `byForge` keys are allowed forges or `unknown`; `byKitVersion` keys are versions.
- `listingBasis` may be `found` only in version 2. `named` is in order (featured first, then stars descending, then repo), `totals.named` equals its length, `totals.featured` equals the number of entries whose basis is not `found`, `validatedPublicRepos` is at least `named` plus `archived`, and `byKitVersion` and `byForge` values each sum to `validatedPublicRepos`.

It prints one line per error.

### Token

The token is `ADOPTERS_SEARCH_TOKEN` when it is set and non-empty, else `GITHUB_TOKEN`. With neither in live mode, exit `2`; `--fixtures` needs no token.

When the token comes from `GITHUB_TOKEN` and both code searches return zero total (`total_count` of page 1), print this line to stdout, with or without `--fixtures`:

```text
::warning::Code search returned no results with GITHUB_TOKEN; set the ADOPTERS_SEARCH_TOKEN secret.
```

The token is never printed.

### Retries

Each request gets at most 3 attempts. A 404 is final and is not an error (see Candidate sources and Validation). Every other error is retried (see § Validation for the 403/451 exception). After a failed attempt, the wait before the next one is:

1. On 403 or 429 with `Retry-After`: that many seconds.
2. Else on 403 or 429 with `X-RateLimit-Remaining: 0`, or on 429 with `X-RateLimit-Reset`: until the `X-RateLimit-Reset` time (epoch seconds), or 60 s when that header is missing.
3. Else (any other error, network errors included): 2 s, then 4 s.

If a wait from rule 1 or 2 is over 120 s, the rate limit is exhausted: exit `3` at once. With `--fixtures` this check still applies, and every other wait is 0 s.

## Setup

One-time steps for the maintainer:

1. Create the secret `ADOPTERS_SEARCH_TOKEN`: a fine-grained PAT with access to public repositories, read-only, with no permissions.
2. Create the labels `adopter-approved` and `adopter`.
3. Enable Settings → Actions → General → "Allow GitHub Actions to create and approve pull requests".

A pull request opened with `GITHUB_TOKEN` triggers no other workflow, which is why the refresh workflow runs its own checks. A required-status-check branch protection on `master` would block these pull requests until a maintainer re-runs Validate: close and reopen the pull request, or run `gh workflow run validate.yml --ref bot/adopters-refresh`.
