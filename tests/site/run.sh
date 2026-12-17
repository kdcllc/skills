#!/usr/bin/env bash
# Tests for the GitHub Pages site tooling: scripts/checks/site.sh (drift guard),
# scripts/site/hooks.py (via tests/site/test_hooks.py) and
# scripts/site/check-mermaid.sh --lint-only.
#
# Guard cases run on whole-tree scratch copies (tracked plus untracked
# non-ignored files, copied, never hard-linked) under one mktemp -d directory
# removed on exit. A failing `npx` stub sits first on PATH for the whole run, so
# any npx / mermaid-cli call fails the suite. Offline, no Chromium.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
GUARD_REL="scripts/checks/site.sh"

PASS=0
FAIL=0

TMP="$(mktemp -d "${TMPDIR:-/tmp}/site-tests.XXXXXX")"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

# Failing npx stub: records any call and exits non-zero.
STUBS="$TMP/stubs"
mkdir -p "$STUBS"
cat > "$STUBS/npx" <<STUB
#!/usr/bin/env bash
echo "npx called: \$*" >> "$TMP/npx-called"
exit 99
STUB
chmod +x "$STUBS/npx"
export PATH="$STUBS:$PATH"

pass() { echo "PASS $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL $1${2:+ ($2)}"; FAIL=$((FAIL + 1)); }

# Pristine whole-tree copy, made once.
PRISTINE="$TMP/pristine"
mkdir -p "$PRISTINE"
(cd "$REPO" && git ls-files -z --cached --others --exclude-standard \
  | xargs -0 cp --parents -t "$PRISTINE")

# Fresh scratch copy of the pristine tree; prints its path.
fresh() {
  local d="$TMP/case-$1"
  rm -rf "$d"
  cp -R "$PRISTINE" "$d"
  echo "$d"
}

# guard_case <name> <expected-substring> <mutation-function>
guard_case() {
  local name="$1" expect="$2" mutate="$3" d rc=0 err
  d="$(fresh "$name")"
  (cd "$d" && "$mutate")
  err="$(bash "$d/$GUARD_REL" "$d" 2>&1 >/dev/null)" || rc=$?
  if [ "$rc" -ne 1 ]; then
    fail "guard $name" "expected exit 1, got $rc"
  elif [[ "$err" != *"error: site:"* ]]; then
    fail "guard $name" "stderr lacks 'error: site:': $err"
  elif [[ "$err" != *"$expect"* ]]; then
    fail "guard $name" "stderr lacks '$expect': $err"
  else
    pass "guard $name"
  fi
}

PAGE="docs/skills/mp3-normalize.md"

m_a() { rm -f "$PAGE"; }
m_b() { grep -vxF '## How it works' "$PAGE" > "$PAGE.new"; mv "$PAGE.new" "$PAGE"; }
m_c() { grep -vxF '```mermaid' "$PAGE" > "$PAGE.new"; mv "$PAGE.new" "$PAGE"; }
m_d() { grep -vxF '<!-- include-readme: mp3-normalize -->' "$PAGE" > "$PAGE.new"; mv "$PAGE.new" "$PAGE"; }
m_e() { grep -vF 'skills/mp3-normalize.md' mkdocs.yml > mkdocs.new; mv mkdocs.new mkdocs.yml; }
m_f() { grep -vF '](skills/mp3-normalize.md)' docs/index.md > index.new; mv index.new docs/index.md; }
m_g() { printf '# No such skill\n' > docs/skills/no-such-skill.md; }
m_h() { printf '\nTODO(site) finish this\n' >> "$PAGE"; }
m_i() { sed 's/^flowchart TD$/pie/' "$PAGE" > "$PAGE.new"; mv "$PAGE.new" "$PAGE"; }
m_j() { sed 's/^flowchart TD$/flowchart TD\n  %%{init: {"theme":"dark"}}%%/' "$PAGE" > "$PAGE.new"; mv "$PAGE.new" "$PAGE"; }
m_k() {
  mkdir -p skills/zz-new
  printf -- '---\nname: zz-new\ndescription: x\n---\n# zz\n' > skills/zz-new/SKILL.md
}

README="skills/mp3-normalize/README.md"
# Replace the README's `## Use it` section body with $1 (printf format string).
use_it() {
  awk -v body="$1" '
    /^## / { if (skip) skip = 0 }
    $0 == "## Use it" { print; print ""; printf "%s\n\n", body; skip = 1; next }
    !skip { print }
  ' "$README" > "$README.new"
  mv "$README.new" "$README"
}
m_m() { use_it "One scenario only.

### Only one

**You say:** hi"; }
m_n() { grep -vxF '## Use it' "$README" > "$README.new"; mv "$README.new" "$README"; }
m_o() { use_it "TODO: fill in.

### One

### Two"; }
m_p() { use_it '```text
## Use it
### Fenced one
### Fenced two
```'; }
m_q() { use_it '```text
## Foo
```

### One

### Two'; }
m_r() { use_it '````text
```
### inner
````

### One

### Two'; }
crlf() { awk '{ printf "%s\r\n", $0 }' "$README" > "$README.new"; mv "$README.new" "$README"; }
m_u() { use_it '````text
```
### inner
````

### One'; }
m_s() { crlf; }
m_t() { m_m; crlf; }

# pass_case <name> <mutation-function>: the guard must exit 0.
pass_case() {
  local name="$1" mutate="$2" d rc=0 err
  d="$(fresh "$name")"
  (cd "$d" && "$mutate")
  err="$(bash "$d/$GUARD_REL" "$d" 2>&1 >/dev/null)" || rc=$?
  if [ "$rc" -eq 0 ]; then pass "guard $name"; else fail "guard $name" "rc=$rc $err"; fi
}

# True negative on the real tree.
rc=0
bash "$REPO/$GUARD_REL" "$REPO" >/dev/null 2>"$TMP/tn.err" || rc=$?
if [ "$rc" -eq 0 ]; then pass "guard true-negative real tree"; else fail "guard true-negative real tree" "rc=$rc $(cat "$TMP/tn.err")"; fi

# True negative on a scratch copy (proves the fixture itself is clean).
d="$(fresh tn)"
rc=0
bash "$d/$GUARD_REL" "$d" >/dev/null 2>&1 || rc=$?
if [ "$rc" -eq 0 ]; then pass "guard true-negative scratch copy"; else fail "guard true-negative scratch copy" "rc=$rc"; fi

guard_case "a missing page"            "docs/skills/mp3-normalize.md" m_a
guard_case "b no How it works"         "How it works"                 m_b
guard_case "c no mermaid fence"        "mermaid"                      m_c
guard_case "d no include marker"       "include-readme"               m_d
guard_case "e no nav entry"            "mkdocs.yml"                   m_e
guard_case "f no home link"            "docs/index.md"                m_f
guard_case "g orphan page"             "no-such-skill"                m_g
guard_case "h TODO(site)"              "TODO(site)"                   m_h
guard_case "i pie diagram"             "mermaid"                      m_i
guard_case "j init directive"          "mermaid"                      m_j
guard_case "k skill without page"      "zz-new"                       m_k
guard_case "m one scenario"            "needs a '## Use it' section with at least two '### ' scenarios" m_m
guard_case "n no Use it section"       "needs a '## Use it' section with at least two '### ' scenarios" m_n
guard_case "o Use it has TODO"         "'## Use it' still has TODO"   m_o
guard_case "p scenarios only in fence" "needs a '## Use it' section with at least two '### ' scenarios" m_p
pass_case  "q fenced ## Foo keeps section"  m_q
pass_case  "r 4-backtick nested fence"      m_r
pass_case  "s CRLF README passes"           m_s
guard_case "t CRLF README one scenario"     "needs a '## Use it' section with at least two '### ' scenarios" m_t
guard_case "u nested fence one scenario"    "needs a '## Use it' section with at least two '### ' scenarios" m_u

# Guard on absent docs/ names the missing path.
d="$(fresh nodocs)"
rm -rf "$d/docs"
rc=0
err="$(bash "$d/$GUARD_REL" "$d" 2>&1 >/dev/null)" || rc=$?
if [ "$rc" -eq 1 ] && [[ "$err" == *"error: site:"* && "$err" == *"docs/"* ]]; then
  pass "guard l missing docs dir"
else
  fail "guard l missing docs dir" "rc=$rc $err"
fi

# Mermaid checker, lint only.
MERMAID="$REPO/scripts/site/check-mermaid.sh"
mm_case() {
  local name="$1" want="$2" body="$3" f rc=0
  f="$TMP/mm-$name.md"
  printf '# t\n\n```mermaid\n%s\n```\n' "$body" > "$f"
  bash "$MERMAID" --lint-only "$f" >/dev/null 2>&1 || rc=$?
  if [ "$rc" -eq "$want" ]; then pass "mermaid $name"; else fail "mermaid $name" "expected $want, got $rc"; fi
}
mm_case pie-rejected 1 $'pie\n  "a" : 1'
mm_case init-rejected 1 $'flowchart TD\n  %%{init: {"theme":"dark"}}%%\n  A --> B'
mm_case flowchart-accepted 0 $'flowchart TD\n  A --> B'

# Hook unit tests (stdlib only, no mkdocs).
rc=0
python3 -I "$HERE/test_hooks.py" >"$TMP/hooks.out" 2>&1 || rc=$?
cat "$TMP/hooks.out"
if [ "$rc" -eq 0 ]; then pass "hooks unittest"; else fail "hooks unittest" "rc=$rc"; fi

# npx must never have been called.
if [ -e "$TMP/npx-called" ]; then
  fail "npx never called" "$(cat "$TMP/npx-called")"
else
  pass "npx never called"
fi

echo "PASS: $PASS FAIL: $FAIL"
[ "$FAIL" -eq 0 ]
