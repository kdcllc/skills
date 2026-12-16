#!/usr/bin/env python3
"""Render the Azure resource-type table in terraform-azure-modules/references/reference.md
from the naming module's rules.json, so the human-readable table and the
machine-readable rules never drift.

  python3 scripts/terraform-azure/render-rules-table.py --write skills/terraform-azure-modules/references/reference.md
  python3 scripts/terraform-azure/render-rules-table.py --check skills/terraform-azure-modules/references/reference.md

The table is replaced between the markers
  <!-- rules-table:begin -->  and  <!-- rules-table:end -->
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
RULES = HERE.parent.parent / "skills" / "terraform-azure" / "assets" / "templates" / "naming" / "rules.json"
BEGIN = "<!-- rules-table:begin -->"
END = "<!-- rules-table:end -->"


def render() -> str:
    rules = json.loads(RULES.read_text(encoding="utf-8"))["types"]
    lines = [
        BEGIN,
        "| Type key | Azure type | Abbr | Scope | Length | Rule |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for key, r in rules.items():
        rule = r["allowed"].replace("_", ", ")
        if r["lowercase"]:
            rule += ", lowercase"
        if r.get("note"):
            rule += " *"
        lines.append(
            f"| `{key}` | `{r['azure_type']}` | `{r['abbr']}` | {r['scope']} | "
            f"{r['min_length']}-{r['max_length']} | {rule} |"
        )
    lines.append("")
    lines.append(
        "\\* Not on the Learn rules page; conservative rule — see `note` in `rules.json` and confirm against current docs before relying on the limit."
    )
    lines.append(END)
    return "\n".join(lines)


def splice(text: str, table: str) -> str:
    start = text.index(BEGIN)
    end = text.index(END) + len(END)
    return text[:start] + table + text[end:]


def main(argv: list[str]) -> int:
    if len(argv) != 3 or argv[1] not in ("--write", "--check"):
        print(__doc__, file=sys.stderr)
        return 2
    target = pathlib.Path(argv[2])
    text = target.read_text(encoding="utf-8")
    if BEGIN not in text or END not in text:
        print(f"error: {target} lacks {BEGIN} / {END} markers", file=sys.stderr)
        return 1
    updated = splice(text, render())
    if argv[1] == "--write":
        if updated != text:
            target.write_text(updated, encoding="utf-8", newline="\n")
            print(f"updated {target}")
        else:
            print(f"unchanged {target}")
        return 0
    if updated != text:
        print(
            f"error: {target} rules table is stale; run: python3 scripts/terraform-azure/render-rules-table.py --write {target}",
            file=sys.stderr,
        )
        return 1
    print("rules table OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
