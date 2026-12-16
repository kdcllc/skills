#!/usr/bin/env python3
"""Validate, render and list stamp manifests (terraform-azure menu 7).

A stamp is a solution blueprint: a named, revisioned composition of domain
stacks for ONE workload. The manifest is data. The stacks it describes are
written by menu 2 from assets/templates/stack; this script never writes HCL.

  python3 stamp.py validate <stamp.json>... [--convention modules/naming/convention.json]
  python3 stamp.py render   <stamp.json>              decomposition table (markdown)
  python3 stamp.py list     [<dir>...]                catalog entries, one per line
  python3 stamp.py self-test                          fixtures in assets/templates/stamps/tests

Rules are documented in assets/templates/stamps/README.md. The pack-owned domain
catalog is read from references/ai-conventions.md and the type keys from
assets/templates/naming/rules.json, both shipped beside this script in the skill.
Exit status 1 when any manifest is invalid or a self-test case fails.
"""
import argparse
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
SKILL = HERE.parent
CATALOG_DOC = SKILL / "references" / "ai-conventions.md"
RULES = SKILL / "assets" / "templates" / "naming" / "rules.json"
CATALOG_DIR = SKILL / "assets" / "templates" / "stamps"
TESTS = CATALOG_DIR / "tests"

SCHEMA_VERSION = 1
TOP_KEYS = {"schema_version", "stamp", "revision", "description", "resource_group_layout", "stacks"}
TOP_REQUIRED = {"schema_version", "stamp", "revision", "description", "stacks"}
STACK_KEYS = {"tier", "modules", "upstream", "rg_segment"}
STACK_REQUIRED = {"tier", "modules", "upstream"}
MODULE_KEYS = {"module", "type", "qualifiers"}
IMPLIED_MODULES = {"naming", "resource_group"}
LAYOUTS = {None, "per-type", "single"}

NAME_RE = re.compile(r"^[a-z][a-z0-9-]*[a-z0-9]$")
MODULE_RE = re.compile(r"^[a-z][a-z0-9_]*$")
QUALIFIER_RE = re.compile(r"^[a-z0-9]+$")
SEGMENT_RE = re.compile(r"^[a-z0-9]{2,4}$")
CATALOG_ROW_RE = re.compile(r"^\| (\d+) \| `([a-z-]+)` \| ([^|]*)\|")


def load_catalog():
    """Tier and rg_segment per pack domain, read from the table in ai-conventions.md."""
    catalog = {}
    for line in CATALOG_DOC.read_text(encoding="utf-8").splitlines():
        m = CATALOG_ROW_RE.match(line)
        if not m:
            continue
        seg_cell = m.group(3).strip()
        segment = "" if seg_cell.startswith(("—", "-")) else seg_cell.strip("`").strip()
        catalog[m.group(2)] = {"tier": int(m.group(1)), "rg_segment": segment}
    if not catalog:
        sys.exit(f"error: no domain catalog rows found in {CATALOG_DOC}")
    return catalog


def load_type_keys():
    return set(json.loads(RULES.read_text(encoding="utf-8"))["types"])


def is_int(value):
    return isinstance(value, int) and not isinstance(value, bool)


def validate(path, catalog, types, convention=None):
    """Return (data, errors). Every problem is reported, not just the first."""
    path = pathlib.Path(path)
    errors = []

    def err(msg):
        errors.append(f"{path}: {msg}")

    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        err(f"cannot read manifest: {exc}")
        return None, errors
    if not isinstance(data, dict):
        err("manifest must be a JSON object")
        return None, errors

    for key in sorted(set(data) - TOP_KEYS):
        err(f'unknown key "{key}" (schema_version {SCHEMA_VERSION} keys: {", ".join(sorted(TOP_KEYS))})')
    for key in sorted(TOP_REQUIRED - set(data)):
        err(f'missing required key "{key}"')
    if data.get("schema_version") != SCHEMA_VERSION:
        err(f"schema_version must be {SCHEMA_VERSION}")
    stamp = data.get("stamp")
    if not isinstance(stamp, str) or not NAME_RE.match(stamp):
        err("stamp must be a lowercase hyphenated name, e.g. container-apps-web")
    elif path.name == "stamp.json" and path.parent.name != stamp:
        err(f'folder "{path.parent.name}" must match stamp "{stamp}"')
    if not is_int(data.get("revision")) or data["revision"] < 1:
        err("revision must be a positive integer")
    if not isinstance(data.get("description"), str) or not data["description"].strip():
        err("description must be a non-empty string")
    if data.get("resource_group_layout") not in LAYOUTS:
        err('resource_group_layout must be null (convention default), "per-type" or "single"')

    stacks = data.get("stacks")
    if not isinstance(stacks, dict) or not stacks:
        err("stacks must be a non-empty object keyed by domain")
        return data, errors

    # rg_segment uniqueness spans the pack catalog and this stamp's additions.
    segments = {row["rg_segment"]: d for d, row in catalog.items() if row["rg_segment"]}

    for domain, stack in stacks.items():
        where = f"stacks.{domain}"
        if not NAME_RE.match(domain):
            err(f"{where}: domain must be a lowercase hyphenated folder name")
        if domain == "resource-group":
            err(f"{where}: the resource-group stack is implied by the single layout; stamps never list it")
            continue
        if not isinstance(stack, dict):
            err(f"{where}: must be an object")
            continue
        for key in sorted(set(stack) - STACK_KEYS):
            err(f'{where}: unknown key "{key}"')
        for key in sorted(STACK_REQUIRED - set(stack)):
            err(f'{where}: missing required key "{key}"')

        tier = stack.get("tier")
        if not is_int(tier) or tier < 2:
            err(f"{where}: tier must be an integer >= 2 (tier 1 is the resource-group stack)")
            tier = None
        row = catalog.get(domain)
        segment = stack.get("rg_segment")
        if row:
            if tier is not None and tier != row["tier"]:
                err(f"{where}: tier {tier} contradicts the domain catalog (tier {row['tier']})")
            if segment is not None and segment != row["rg_segment"]:
                err(f'{where}: rg_segment for a catalog domain is fixed by the catalog ("{row["rg_segment"]}")')
        elif segment is None:
            err(f'{where}: "{domain}" is not a catalog domain; declare its rg_segment (lowercase, 2-4 characters, unique)')
        elif not isinstance(segment, str) or not SEGMENT_RE.match(segment):
            err(f"{where}: rg_segment must be lowercase, 2-4 characters")
        elif segments.get(segment, domain) != domain:
            err(f'{where}: rg_segment "{segment}" is already used by "{segments[segment]}"')
        else:
            segments[segment] = domain

        modules = stack.get("modules")
        if not isinstance(modules, list) or not modules:
            err(f"{where}: modules must be a non-empty list")
            modules = []
        seen = set()
        for i, entry in enumerate(modules):
            mwhere = f"{where}.modules[{i}]"
            if not isinstance(entry, dict):
                err(f'{mwhere}: must be an object with "module"')
                continue
            for key in sorted(set(entry) - MODULE_KEYS):
                err(f'{mwhere}: unknown key "{key}"')
            module = entry.get("module")
            if not isinstance(module, str) or not MODULE_RE.match(module):
                err(f"{mwhere}: module must be a modules/<name> folder name (lowercase, underscores)")
                continue
            if module in IMPLIED_MODULES:
                err(f'{mwhere}: "{module}" is implied - module "naming" is always first and '
                    '"resource_group" is decided by the resource group layout')
                continue
            if module in seen:
                err(f'{mwhere}: "{module}" listed twice - express several instances with qualifiers')
            seen.add(module)
            type_key = entry.get("type", module)
            if type_key is not None and (not isinstance(type_key, str) or type_key not in types):
                err(f'{mwhere}: unknown type key "{type_key}" (rules.json); set "type" to the rules.json key, '
                    "or null for a module whose resource has no Azure name")
            qualifiers = entry.get("qualifiers")
            if qualifiers is None:
                continue
            if type_key is None:
                err(f"{mwhere}: qualifiers need a named type; an unnamed module cannot render qualified names")
            elif (not isinstance(qualifiers, list) or not qualifiers
                  or any(not isinstance(q, str) or not QUALIFIER_RE.match(q) for q in qualifiers)):
                err(f"{mwhere}: qualifiers must be a non-empty list of lowercase alphanumeric tokens")
            elif len(set(qualifiers)) != len(qualifiers):
                err(f"{mwhere}: duplicate qualifier")

        upstream = stack.get("upstream")
        if not isinstance(upstream, list) or any(not isinstance(u, str) for u in upstream):
            err(f"{where}: upstream must be a list of domain names (may be empty)")
            upstream = []
        if len(set(upstream)) != len(upstream):
            err(f"{where}: duplicate upstream entry")
        for u in upstream:
            if u == domain:
                err(f"{where}: a stack cannot read itself")
            elif u not in stacks:
                err(f'{where}: upstream "{u}" is not a stack of this stamp - a stack reads only domains this workload owns')
            else:
                utier = stacks[u].get("tier") if isinstance(stacks[u], dict) else None
                if is_int(utier) and tier is not None and utier >= tier:
                    err(f'{where}: reads tier {utier} domain "{u}" from tier {tier} - a stack reads lower tiers only')

    if convention is not None:
        domains = convention.get("domains", {})
        for domain, stack in stacks.items():
            if domain == "resource-group" or not isinstance(stack, dict):
                continue
            want = catalog[domain]["rg_segment"] if domain in catalog else stack.get("rg_segment")
            if domain not in domains:
                err(f'stacks.{domain}: missing from convention.json domains - add it with rg_segment "{want}" '
                    "(additive edit, bump revision) before instantiating")
            elif want is not None and domains[domain] != want:
                err(f'stacks.{domain}: convention.json domains has rg_segment "{domains[domain]}", stamp expects "{want}"')
    return data, errors


def render(data):
    """Markdown: the decomposition table shown to the operator, then the modules required."""
    stacks = data["stacks"]
    order = sorted(stacks, key=lambda d: (stacks[d]["tier"], d))
    layout = data.get("resource_group_layout") or "convention default"
    out = [
        f"# Stamp `{data['stamp']}` revision {data['revision']}",
        "",
        data["description"].strip(),
        "",
        f"Resource group layout: {layout}. One stack per row; `module \"naming\"` first in every stack; "
        "the resource group is added per stack (per-type) or as a tier-1 stack (single) by the layout.",
        "",
        "| Tier | Domain stack | Modules | Reads (data.tf) |",
        "| --- | --- | --- | --- |",
    ]
    required = {}
    for d in order:
        s = stacks[d]
        cells = []
        for m in s["modules"]:
            type_key = m.get("type", m["module"])
            label = m["module"] + ("" if type_key else " (unnamed)")
            if m.get("qualifiers"):
                label += "[" + ", ".join(m["qualifiers"]) + "]"
            cells.append(f"`{label}`")
            required.setdefault(m["module"], type_key)
        reads = ", ".join(f"`{u}`" for u in sorted(s["upstream"], key=lambda u: (stacks[u]["tier"], u))) or "-"
        out.append(f"| {s['tier']} | `resources/{d}/` | {', '.join(cells)} | {reads} |")
    out += ["", "## Modules required", "", "| `modules/<name>` | rules.json type |", "| --- | --- |"]
    for m in sorted(required):
        out.append(f"| `{m}` | {'`' + required[m] + '`' if required[m] else 'none (unnamed)'} |")
    return "\n".join(out) + "\n"


def list_catalog(dirs):
    for base in dirs:
        base = pathlib.Path(base)
        entries = sorted(base.glob("*/stamp.json"))
        if not entries:
            print(f"no stamps in {base} (the catalog ships empty; compose a repository stamp - see references/stamps.md)")
            continue
        for mf in entries:
            try:
                d = json.loads(mf.read_text(encoding="utf-8"))
                summary = str(d.get("description", "")).strip().splitlines()[0]
                print(f"{d.get('stamp', mf.parent.name):28s} rev {d.get('revision', '?'):<4} {summary}  [{mf}]")
            except (OSError, ValueError) as exc:
                print(f"{mf.parent.name:28s} unreadable: {exc}")


def self_test(catalog, types):
    cases = json.loads((TESTS / "cases.json").read_text(encoding="utf-8"))
    failed = 0
    for case in cases:
        _, errors = validate(TESTS / case["file"], catalog, types)
        expect = case["expect"]
        ok = not errors if expect == "ok" else any(expect in e for e in errors)
        print(f"{'pass' if ok else 'FAIL'}  {case['file']}  (expect: {expect})")
        if not ok:
            failed += 1
            for e in errors:
                print(f"      {e}")
            if not errors:
                print("      (no errors reported)")
    print(f"{len(cases) - failed} passed, {failed} failed")
    return 1 if failed else 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p_val = sub.add_parser("validate", help="validate one or more manifests")
    p_val.add_argument("manifests", nargs="+")
    p_val.add_argument("--convention", help="modules/naming/convention.json; checks every stamp domain has a domains row")
    p_ren = sub.add_parser("render", help="print the decomposition table for a manifest")
    p_ren.add_argument("manifest")
    p_list = sub.add_parser("list", help="list catalog entries (default: the pack catalog and ./stamps if present)")
    p_list.add_argument("dirs", nargs="*")
    sub.add_parser("self-test", help="run the validator against assets/templates/stamps/tests")
    args = parser.parse_args(argv)

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    catalog, types = load_catalog(), load_type_keys()

    if args.command == "self-test":
        return self_test(catalog, types)
    if args.command == "list":
        dirs = args.dirs or [CATALOG_DIR] + ([pathlib.Path("stamps")] if pathlib.Path("stamps").is_dir() else [])
        list_catalog(dirs)
        return 0

    convention = None
    if args.command == "validate" and args.convention:
        convention = json.loads(pathlib.Path(args.convention).read_text(encoding="utf-8"))
    manifests = args.manifests if args.command == "validate" else [args.manifest]
    status = 0
    for mf in manifests:
        data, errors = validate(mf, catalog, types, convention)
        if errors:
            status = 1
            print("\n".join(errors), file=sys.stderr)
            continue
        if args.command == "render":
            print(render(data), end="")
        else:
            print(f"ok: {mf} ({len(data['stacks'])} stacks)")
    return status


if __name__ == "__main__":
    sys.exit(main())
