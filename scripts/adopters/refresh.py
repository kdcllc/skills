#!/usr/bin/env python3
"""Refresh the agent-kit adopters registry. The contract is scripts/adopters/README.md."""

import argparse
import base64
import datetime
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

API = "https://api.github.com"
DEFAULT_DATA = "docs/data/adopters.json"
DEFAULT_OPTOUT = "docs/data/adopters-optout.txt"
MANIFEST = "orchestration-kit.manifest.json"
SELF_REPO = "kdcllc/skills"
SCHEMA_VERSION = 2
READ_VERSIONS = (1, 2)
METHOD = (
    "Public GitHub repositories with a validated agent-kit manifest at the root. "
    "All validated public repositories found are listed; those that opted in are featured; "
    "opted-out repositories are neither listed nor counted."
)
# schemaVersion 1 rules, kept so a data file written before version 2 still reads.
METHOD_V1 = (
    "Public GitHub repositories with a validated agent-kit manifest at the root. "
    "Only repositories that opted in are listed by name; all others are counted in totals."
)

TOP_KEYS = ["schemaVersion", "generatedAt", "method", "totals", "named"]
TOTAL_KEYS_V1 = ["validatedPublicRepos", "named", "archived", "byKitVersion", "byHarness", "byForge"]
TOTAL_KEYS = ["validatedPublicRepos", "named", "featured", "archived",
              "byKitVersion", "byHarness", "byForge"]
MAP_TOTALS = ("byKitVersion", "byHarness", "byForge")
NAMED_KEYS = [
    "repo", "url", "ownerType", "listingBasis", "description", "stars",
    "kitVersion", "harnesses", "primary", "installedAt", "firstSeen",
]
HARNESSES = ("claude-code", "cursor", "copilot", "codex")
FORGES = ("github", "azuredevops", "gitlab", "none")
OWNER_TYPES = ("User", "Organization")
BASES_V1 = ("manifest-flag", "topic", "issue")
BASES = BASES_V1 + ("found",)
NAME_RE = r"[A-Za-z0-9-]+/[A-Za-z0-9._-]+"
VERSION_RE = r"[0-9]+\.[0-9]+\.[0-9]+"
DATE_RE = r"[0-9]{4}-[0-9]{2}-[0-9]{2}"

PER_PAGE = 100
MAX_PAGES = 10
MAX_ATTEMPTS = 3
MAX_RATE_WAIT = 120
SEARCH_SPACING = 6.5


class UsageError(Exception):
    """Bad input: exit 2."""


class ApiError(Exception):
    """API failure: exit 3."""


def fullmatch(pattern, value):
    return isinstance(value, str) and re.fullmatch(pattern, value) is not None


def valid_name(name):
    return fullmatch(NAME_RE, name) and name.split("/")[1] not in (".", "..")


# --- HTTP layer -------------------------------------------------------------

class _SameHostRedirect(urllib.request.HTTPRedirectHandler):
    """Follow redirects (renamed repos) only on the API host, so the token stays there."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith(API + "/"):
            return None
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def live_transport(token):
    """Return the single HTTP function: path -> (status, lower-cased headers, body)."""
    opener = urllib.request.build_opener(_SameHostRedirect)

    def get(path):
        try:
            request = urllib.request.Request(API + path, headers={
                "Accept": "application/vnd.github+json",
                "X-GitHub-Api-Version": "2022-11-28",
                "User-Agent": "kdcllc-skills-adopters",
                "Authorization": "Bearer " + token,
            })
            with opener.open(request, timeout=30) as response:
                headers = {k.lower(): v for k, v in response.headers.items()}
                return response.status, headers, json.loads(response.read().decode("utf-8"))
        except urllib.request.HTTPError as error:
            headers = {k.lower(): v for k, v in error.headers.items()}
            return error.code, headers, None
        except Exception:  # network and decoding errors; never echo the message
            return 0, {}, None

    return get


def fixtures_transport(directory):
    """Same signature as live_transport's function, answering from DIR/responses.json."""
    path = os.path.join(directory, "responses.json")
    table = load_json(path, "fixtures")
    if not isinstance(table, dict):
        raise UsageError("invalid fixtures file: " + path)
    for value in table.values():
        entries = value if isinstance(value, list) else [value]
        if not entries or not all(
            isinstance(e, dict) and type(e.get("status")) is int
            and isinstance(e.get("headers", {}), dict) for e in entries
        ):
            raise UsageError("invalid fixtures file: " + path)
    attempts = {}

    def get(request_path):
        key = "GET " + request_path
        if key not in table:
            return 404, {}, None
        entries = table[key] if isinstance(table[key], list) else [table[key]]
        index = attempts.get(key, 0)
        attempts[key] = index + 1
        entry = entries[min(index, len(entries) - 1)]
        headers = {k.lower(): str(v) for k, v in entry.get("headers", {}).items()}
        return entry["status"], headers, entry.get("body")

    return get


def header_int(headers, name):
    value = headers.get(name, "").strip()
    return int(value) if re.fullmatch(r"[0-9]+", value) else None


def rate_wait(status, headers):
    """Seconds required by retry rules 1 and 2, or None when rule 3 applies."""
    if status not in (403, 429):
        return None
    retry_after = header_int(headers, "retry-after")
    if retry_after is not None:
        return retry_after
    reset = header_int(headers, "x-ratelimit-reset")
    if headers.get("x-ratelimit-remaining", "").strip() == "0" or (
        status == 429 and reset is not None
    ):
        return 60 if reset is None else max(0, reset - time.time())
    return None


def blocked(status, headers):
    """A repository that is unavailable, as opposed to a rate limit."""
    return status == 451 or (
        status == 403 and "retry-after" not in headers
        and headers.get("x-ratelimit-remaining", "").strip() != "0"
    )


class Client:
    def __init__(self, transport, offline):
        self.transport = transport
        self.offline = offline
        self.last_search = None

    def get(self, path, validation=False):
        """Return the body of a successful response, or None on a final refusal.

        404 is final for every request; a validation request also treats 451, and a
        403 that carries no rate-limit signal, as final for that candidate.
        """
        for attempt in range(1, MAX_ATTEMPTS + 1):
            self._pace(path)
            status, headers, body = self.transport(path)
            if 200 <= status < 300:
                return body
            if status == 404 or (validation and blocked(status, headers)):
                return None
            wait = rate_wait(status, headers)
            if wait is not None and wait > MAX_RATE_WAIT:
                raise ApiError("rate limit exhausted on " + path)
            if attempt < MAX_ATTEMPTS and not self.offline:
                time.sleep(2 ** attempt if wait is None else wait)
        raise ApiError("request failed on " + path)

    def _pace(self, path):
        if self.offline or not path.startswith("/search/"):
            return
        if self.last_search is not None:
            time.sleep(max(0, self.last_search + SEARCH_SPACING - time.monotonic()))
        self.last_search = time.monotonic()

    def pages(self, path, params):
        """Yield (body, items) for each page of a search or issues request."""
        for page in range(1, MAX_PAGES + 1):
            query = urllib.parse.urlencode(
                params + [("per_page", PER_PAGE), ("page", page)], quote_via=urllib.parse.quote
            )
            body = self.get(path + "?" + query)
            items = body.get("items") if isinstance(body, dict) else body
            if not isinstance(items, list):
                items = []
            yield body, items
            if len(items) < PER_PAGE:
                return


# --- Candidate sources ------------------------------------------------------

def form_section(body, label):
    """First non-blank line of the '### <label>' section, stripped, or None."""
    inside = False
    for line in body.splitlines():
        text = line.strip()
        if inside:
            if text.startswith("### "):
                return None
            if text:
                return text
        elif line.rstrip() == "### " + label:
            inside = True
    return None


def issue_candidate(issue):
    if not isinstance(issue, dict) or "pull_request" in issue:
        return None
    body = issue.get("body")
    if not isinstance(body, str) or form_section(body, "Action") != "List my repository":
        return None
    value = form_section(body, "Repository")
    if value is None:
        return None
    if value.startswith("https://github.com/"):
        value = value[len("https://github.com/"):]
    for suffix in ("/", ".git"):
        if value.endswith(suffix):
            return value[: -len(suffix)]
    return value


def full_name_of(item):
    return item.get("full_name") if isinstance(item, dict) else None


def discover(client, registry):
    """Return ({lower name: (first spelling, sources)}, both code searches empty)."""
    candidates = {}

    def add(name, source):
        if valid_name(name):
            candidates.setdefault(name.lower(), (name, set()))[1].add(source)

    code_totals = []
    for source, term in ((1, "agent-kit"), (2, "kitVersion")):
        params = [("q", "filename:%s %s" % (MANIFEST, term))]
        for number, (body, items) in enumerate(client.pages("/search/code", params)):
            if number == 0:
                code_totals.append(body.get("total_count", 0) if isinstance(body, dict) else 0)
            for item in items:
                repository = item.get("repository") if isinstance(item, dict) else None
                add(full_name_of(repository), source)
    for _, items in client.pages("/search/repositories", [("q", "topic:agent-kit")]):
        for item in items:
            add(full_name_of(item), 3)
    issue_params = [("labels", "adopter-approved"), ("state", "all")]
    for _, items in client.pages("/repos/%s/issues" % SELF_REPO, issue_params):
        for item in items:
            add(issue_candidate(item), 4)
    for name in registry:
        add(name, 5)
    return candidates, all(total == 0 for total in code_totals)


# --- Validation and classification ------------------------------------------

def read_manifest(payload):
    """Decode and sanitize a contents response; None when the manifest is dropped."""
    if not isinstance(payload, dict) or payload.get("encoding") != "base64":
        return None
    content = payload.get("content")
    if not isinstance(content, str):
        return None
    try:
        raw = base64.b64decode(content.replace("\n", "").replace("\r", ""), validate=True)
        manifest = json.loads(raw.decode("utf-8"))
    except (ValueError, RecursionError):
        return None
    if not isinstance(manifest, dict) or manifest.get("kit") != "agent-kit":
        return None
    harnesses = manifest.get("harnesses")
    if not (
        fullmatch(VERSION_RE, manifest.get("kitVersion"))
        and fullmatch(DATE_RE, manifest.get("installedAt"))
        and isinstance(harnesses, list) and harnesses
        and all(item in HARNESSES for item in harnesses)
        and manifest.get("primary") in HARNESSES
    ):
        return None
    options = manifest.get("options")
    options = options if isinstance(options, dict) else {}
    forge = options.get("forge")
    return {
        "kitVersion": manifest["kitVersion"],
        "harnesses": list(dict.fromkeys(harnesses)),
        "primary": manifest["primary"],
        "installedAt": manifest["installedAt"],
        "forge": forge if forge in FORGES else "unknown",
        "publicListing": options.get("public_listing") is True,
    }


def validate(client, name, excluded):
    """Return (repo response, manifest) for a validated candidate, else None."""
    repo = client.get("/repos/" + name, validation=True)
    if not isinstance(repo, dict):
        return None
    owner = repo.get("owner")
    stars = repo.get("stargazers_count")
    if not (
        repo.get("private") is False and repo.get("fork") is False
        and isinstance(owner, dict) and owner.get("type") in OWNER_TYPES
        and valid_name(repo.get("full_name"))
        and repo["full_name"].lower() not in excluded
        and type(stars) is int and stars >= 0
    ):
        return None
    path = "/repos/%s/contents/%s" % (name, MANIFEST)
    manifest = read_manifest(client.get(path, validation=True))
    return None if manifest is None else (repo, manifest)


def listing_basis(repo, manifest, sources):
    if manifest["publicListing"]:
        return "manifest-flag"
    topics = repo.get("topics")
    if isinstance(topics, list) and "agent-kit" in topics:
        return "topic"
    return "issue" if 4 in sources else "found"


def clean_text(value):
    """The description as-is; only unencodable surrogates are replaced."""
    if not isinstance(value, str):
        return ""
    return value.encode("utf-8", "replace").decode("utf-8")


def counted(values):
    counts = {}
    for value in values:
        counts[value] = counts.get(value, 0) + 1
    return {key: counts[key] for key in sorted(counts)}


def collect(client, candidates, excluded):
    """Validate candidates and merge them by response full_name; also count drops."""
    validated = {}
    dropped = 0
    for key, (name, sources) in candidates.items():
        result = None if key in excluded else validate(client, name, excluded)
        if result is None:
            dropped += 1
            continue
        repo, manifest = result
        entry = validated.setdefault(
            repo["full_name"].lower(),
            {"repo": repo, "manifest": manifest, "sources": set(), "requested": []},
        )
        entry["sources"] |= sources
        entry["requested"].append(key)
    return validated, dropped


def build_document(validated, first_seen, run_date, generated_at):
    named = []
    archived = 0
    for key, entry in validated.items():
        repo, manifest = entry["repo"], entry["manifest"]
        if repo.get("archived") is True:
            archived += 1
            continue
        basis = listing_basis(repo, manifest, entry["sources"])
        seen = first_seen.get(key) or min(
            (first_seen[k] for k in entry["requested"] if k in first_seen), default=run_date
        )
        named.append({
            "repo": repo["full_name"],
            "url": "https://github.com/" + repo["full_name"],
            "ownerType": repo["owner"]["type"],
            "listingBasis": basis,
            "description": clean_text(repo.get("description")),
            "stars": repo["stargazers_count"],
            "kitVersion": manifest["kitVersion"],
            "harnesses": manifest["harnesses"],
            "primary": manifest["primary"],
            "installedAt": manifest["installedAt"],
            "firstSeen": seen,
        })
    named.sort(key=lambda item: (item["listingBasis"] == "found", -item["stars"],
                                 item["repo"].lower()))
    manifests = [entry["manifest"] for entry in validated.values()]
    return {
        "schemaVersion": SCHEMA_VERSION,
        "generatedAt": generated_at,
        "method": METHOD,
        "totals": {
            "validatedPublicRepos": len(validated),
            "named": len(named),
            "featured": sum(1 for item in named if item["listingBasis"] != "found"),
            "archived": archived,
            "byKitVersion": counted(m["kitVersion"] for m in manifests),
            "byHarness": counted(h for m in manifests for h in m["harnesses"]),
            "byForge": counted(m["forge"] for m in manifests),
        },
        "named": named,
    }


# --- Schema check -----------------------------------------------------------

def is_count(value):
    return type(value) is int and value >= 0


def has_keys(value, keys, where, errors):
    if not isinstance(value, dict):
        errors.append(where + " must be an object")
        return False
    if list(value) != keys:
        errors.append("%s keys must be exactly, in order: %s" % (where, ", ".join(keys)))
        return False
    return True


def check_map(value, where, key_ok, errors):
    if not isinstance(value, dict):
        errors.append(where + " must be an object")
        return False
    before = len(errors)
    if list(value) != sorted(value):
        errors.append(where + " keys must be sorted")
    if not all(key_ok(key) for key in value):
        errors.append(where + " has an invalid key")
    if not all(is_count(count) for count in value.values()):
        errors.append(where + " values must be non-negative integers")
    return len(errors) == before


def check_entry(entry, where, errors, bases):
    if not has_keys(entry, NAMED_KEYS, where, errors):
        return False
    before = len(errors)
    harnesses = entry["harnesses"]
    rules = [
        ("repo", valid_name(entry["repo"])),
        ("url", isinstance(entry["repo"], str)
            and entry["url"] == "https://github.com/" + entry["repo"]),
        ("ownerType", entry["ownerType"] in OWNER_TYPES),
        ("listingBasis", entry["listingBasis"] in bases),
        ("description", isinstance(entry["description"], str)),
        ("stars", is_count(entry["stars"])),
        ("kitVersion", fullmatch(VERSION_RE, entry["kitVersion"])),
        ("harnesses", isinstance(harnesses, list) and bool(harnesses)
            and all(item in HARNESSES for item in harnesses)
            and len(set(harnesses)) == len(harnesses)),
        ("primary", entry["primary"] in HARNESSES),
        ("installedAt", fullmatch(DATE_RE, entry["installedAt"])),
        ("firstSeen", fullmatch(DATE_RE, entry["firstSeen"])),
    ]
    errors.extend("%s.%s is invalid" % (where, key) for key, ok in rules if not ok)
    return len(errors) == before


def check_document(document):
    """Return the list of schema errors (empty when valid).

    schemaVersion 1 is read under the version 1 rules; any other value is judged
    under the current (version 2) rules.
    """
    errors = []
    version = document.get("schemaVersion") if isinstance(document, dict) else None
    legacy = type(version) is int and version == 1
    total_keys = TOTAL_KEYS_V1 if legacy else TOTAL_KEYS
    bases = BASES_V1 if legacy else BASES
    if not has_keys(document, TOP_KEYS, "top level", errors):
        return errors
    if type(version) is not int or version not in READ_VERSIONS:
        errors.append("schemaVersion must be 1 or 2")
    if not fullmatch(DATE_RE, document["generatedAt"]):
        errors.append("generatedAt must be YYYY-MM-DD")
    if document["method"] != (METHOD_V1 if legacy else METHOD):
        errors.append("method is not the fixed string")

    named = document["named"]
    named_ok = isinstance(named, list)
    if not named_ok:
        errors.append("named must be an array")
    else:
        results = [check_entry(e, "named[%d]" % i, errors, bases) for i, e in enumerate(named)]
        named_ok = all(results)
    if named_ok:
        repos = [entry["repo"].lower() for entry in named]
        if len(set(repos)) != len(repos):
            errors.append("named repos must be unique")
        if legacy:
            order = [(-entry["stars"], entry["repo"].lower()) for entry in named]
            message = "named is not sorted by stars descending, then repo"
        else:
            order = [(entry["listingBasis"] == "found", -entry["stars"], entry["repo"].lower())
                     for entry in named]
            message = "named is not sorted by featured first, then stars descending, then repo"
        if order != sorted(order):
            errors.append(message)

    totals = document["totals"]
    if not has_keys(totals, total_keys, "totals", errors):
        return errors
    counts_ok = True
    for key in total_keys:
        if key not in MAP_TOTALS and not is_count(totals[key]):
            errors.append("totals.%s must be a non-negative integer" % key)
            counts_ok = False
    maps_ok = {
        key: check_map(totals[key], "totals." + key, key_ok, errors)
        for key, key_ok in (
            ("byKitVersion", lambda k: fullmatch(VERSION_RE, k)),
            ("byHarness", lambda k: k in HARNESSES),
            ("byForge", lambda k: k in FORGES or k == "unknown"),
        )
    }
    if counts_ok and isinstance(named, list):
        validated = totals["validatedPublicRepos"]
        if totals["named"] != len(named):
            errors.append("totals.named does not match the named array")
        if not legacy and named_ok:
            featured = sum(1 for entry in named if entry["listingBasis"] != "found")
            if totals["featured"] != featured:
                errors.append("totals.featured does not match the featured entries in named")
        if validated < len(named) + totals["archived"]:
            errors.append("totals.validatedPublicRepos is below named plus archived")
        for key in ("byKitVersion", "byForge"):
            if maps_ok[key] and sum(totals[key].values()) != validated:
                errors.append("totals.%s does not sum to validatedPublicRepos" % key)
    return errors


def unique_object(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("duplicate key")
    return result


# --- Files and CLI ----------------------------------------------------------

def read_bytes(path, label):
    try:
        with open(path, "rb") as handle:
            return handle.read()
    except OSError:
        raise UsageError("cannot read %s file: %s" % (label, path))


def parse_json(raw):
    return json.loads(raw.decode("utf-8"), object_pairs_hook=unique_object)


def load_json(path, label):
    raw = read_bytes(path, label)
    try:
        return parse_json(raw)
    except (ValueError, RecursionError):
        raise UsageError("invalid %s file: %s" % (label, path))


def load_data(path):
    """Return (bytes, document) of the current data file; (None, None) when missing."""
    if not os.path.lexists(path):
        return None, None
    raw = read_bytes(path, "data")
    try:
        document = parse_json(raw)
    except (ValueError, RecursionError):
        raise UsageError("invalid data file: " + path)
    if check_document(document):
        raise UsageError("invalid data file (see --check): " + path)
    return raw, document


def load_optout(path):
    try:
        lines = read_bytes(path, "opt-out").decode("utf-8-sig").splitlines()
    except UnicodeDecodeError:
        raise UsageError("invalid opt-out file: " + path)
    names = set()
    for number, line in enumerate(lines, 1):
        name = line.split("#", 1)[0].strip()
        if not name:
            continue
        # A line that cannot match would silently fail to opt a repo out.
        if not valid_name(name):
            raise UsageError("invalid opt-out file: %s line %d" % (path, number))
        names.add(name.lower())
    return names


def serialize(document):
    return (json.dumps(document, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def write_data(path, content):
    temporary = path + ".tmp"
    try:
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
        with open(temporary, "wb") as handle:
            handle.write(content)
        os.replace(temporary, path)
    except OSError:
        raise UsageError("cannot write data file: " + path)


def refresh(args):
    data_path = DEFAULT_DATA if args.data is None else args.data
    optout_path = DEFAULT_OPTOUT if args.optout is None else args.optout
    run_date = args.date
    if run_date is None:
        run_date = datetime.datetime.now(datetime.timezone.utc).date().isoformat()
    else:
        try:
            if not fullmatch(DATE_RE, run_date):
                raise ValueError
            datetime.datetime.strptime(run_date, "%Y-%m-%d")
        except ValueError:
            raise UsageError("--date must be YYYY-MM-DD")

    search_token = os.environ.get("ADOPTERS_SEARCH_TOKEN", "")
    token = search_token or os.environ.get("GITHUB_TOKEN", "")
    offline = args.fixtures is not None
    if not offline and not token:
        raise UsageError("set ADOPTERS_SEARCH_TOKEN or GITHUB_TOKEN")

    current, document = load_data(data_path)
    excluded = load_optout(optout_path) | {SELF_REPO}
    transport = fixtures_transport(args.fixtures) if offline else live_transport(token)
    client = Client(transport, offline)

    previous = document["named"] if document else []
    first_seen = {entry["repo"].lower(): entry["firstSeen"] for entry in previous}
    candidates, no_code_results = discover(client, [entry["repo"] for entry in previous])
    if no_code_results and token and not search_token:
        print("::warning::Code search returned no results with GITHUB_TOKEN; "
              "set the ADOPTERS_SEARCH_TOKEN secret.")

    validated, dropped = collect(client, candidates, excluded)
    generated_at = document["generatedAt"] if document else run_date
    result = build_document(validated, first_seen, run_date, generated_at)
    status = "unchanged"
    if serialize(result) != current:
        result["generatedAt"] = run_date
        write_data(data_path, serialize(result))
        status = "written"
    totals = result["totals"]
    print("adopters: validated %d \u00b7 named %d \u00b7 featured %d \u00b7 archived %d "
          "\u00b7 dropped %d \u00b7 %s" % (
              totals["validatedPublicRepos"], totals["named"], totals["featured"],
              totals["archived"], dropped, status))
    return 0


def check(path):
    raw = read_bytes(path, "--check")
    try:
        errors = check_document(parse_json(raw))
    except (ValueError, RecursionError):
        errors = ["invalid JSON"]
    for error in errors:
        print("adopters: check: " + error)
    if not errors:
        print("adopters: check ok")
    return 1 if errors else 0


def main(argv=None):
    parser = argparse.ArgumentParser(prog="refresh.py", allow_abbrev=False)
    for flag, metavar in (("--data", "PATH"), ("--optout", "PATH"), ("--fixtures", "DIR"),
                          ("--date", "YYYY-MM-DD"), ("--check", "PATH")):
        parser.add_argument(flag, metavar=metavar)
    args = parser.parse_args(argv)
    try:
        if args.check is not None:
            if any(v is not None for v in (args.data, args.optout, args.fixtures, args.date)):
                raise UsageError("--check takes no other flag")
            return check(args.check)
        return refresh(args)
    except UsageError as error:
        print("adopters: %s" % error, file=sys.stderr)
        return 2
    except ApiError as error:
        print("adopters: %s" % error, file=sys.stderr)
        return 3


if __name__ == "__main__":
    sys.exit(main())
