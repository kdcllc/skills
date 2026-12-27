#!/usr/bin/env bash
# Tests for skills/software-design (scripts, templates, references) and its content guard
# scripts/checks/software-design.sh. Last case: tests/software-design/replay/run.sh.
#
# Env: SOFTWARE_DESIGN_SKILL_DIR  skill copy under test (default: skills/software-design of this repo).
# Every fixture is built at run time under one `mktemp -d` root that is removed on exit. Two groups use
# the network: [typescript real adapter] (npm install) and [dotnet real adapter] (dotnet restore).
# Bash-only cases always run; cases that need a real stack tool (ruff, pyright) print SKIP when it
# is absent. CI installs the tools so nothing is skipped there.
# Env: SD_FAST=1 (default 0) skips the groups that need real stack tools or the network
#      ([python real tool], [python layers and naming, real tools], [adapter fingerprints, real tools], [typescript real adapter],
#      [dotnet real adapter], [replay runner] setup case, [replay]), one `SKIP ... (SD_FAST=1)` line each.
#      SD_STRICT_NETWORK=1 (default 0; CI sets 1) makes a failed `npm install` or `dotnet restore` a FAIL.
# Other stack-adapter cases use the `_example` adapter, generated stub adapters and canned tool output,
# without the network.
#
# Acceptance-criterion map (task NN, AC n -> case group below):
#  02 detect/preflight: AC1 fixtures -> [detect]; AC2 valid JSON -> [detect json]; AC3 silent preflight
#     and one `missing:` line -> [preflight]; AC4 cache hit <=2 s -> [preflight cache]
#  03 gate: AC1 silence -> [gate silence]; AC2 trim -> [gate trim]; AC3 fail-open -> [gate infra];
#     AC4 diff-guard TP/TN -> [diff-guard]; AC5 cursor fail-open -> [gate infra cursor];
#     AC6 cursor caller skipped -> [gate cursor caller]; AC7 no cache -> [gate no cache]
#  03a baseline filter: AC1-3b -> [gate baseline filter]
#  04 ratchet: AC1 triad -> [ratchet]; AC2 no upward edits -> [baseline refuses]
#  05 python: AC3 fingerprints stable -> [fingerprints]; AC4 verified table -> [verified tables];
#     AC5 mutation opt-in -> [mutation opt-in] (gate level) and [python mutation] (stub mutmut through the
#     real adapter); AC1/AC2 need ruff+pyright -> [python real tool] (SKIP when absent); AC3 also
#     [adapter fingerprints, tool-free] (PATH stubs) and [adapter fingerprints, real tools]
#  05a import-linter converter: AC1-3 -> [import-linter converter]
#  06 dotnet, 07 typescript: AC1/AC2 clean and domain->infra violation through the real adapter ->
#     [dotnet real adapter], [typescript real adapter] (SKIP visibly without the tool or the network);
#     AC3 fingerprints and AC5 mutation (stub dotnet-stryker, stub stryker) in the same groups;
#     AC4 -> [verified tables]. The replay tasks use the _example adapter and map to no AC.
#  08/08a install: AC1 fresh, AC2 idempotent, AC3 merge snippet, AC4 profiles, AC5 facts, portability,
#     lefthook names, validation -> [install]
#  09 postmortem: AC1-AC3 -> [postmortem]
#  follow-ups (rows B<n>): B77 2000 baselined lines, B78 timed-out unit -> [gate baseline filter];
#     B58 one `ratchet: ` -> [gate infra]; B29 .sln/.slnx -> [detect]; B50 lint-imports -> [preflight];
#     B72/B59/B82 -> [install]; B24 -> [diff-guard]; B73 -> [import-linter converter];
#     B60-B62 -> [typescript adapter, tool-free]; B80 -> [content guard]; B66/B79 -> [replay runner];
#     B91 -> [dotnet real adapter]; B84 SD_FAST, B85 SD_STRICT_NETWORK, B51 TS fixture, B37 portability
#     (timeout/gtimeout probe in lib/helpers.sh, no GNU-only flags)
#  11 content guard: AC1 TN, AC2 TPs -> [content guard]
#  Amendment A (task 17), layout unit and layer/naming templates: [layout] (check rules, naming styles,
#     nested excludes), [layout detect], [layout wiring] (gate, baseline, ratchet, detect --write, install,
#     guard); real tools: [python layers and naming, real tools], layer and naming cases appended to
#     [typescript real adapter] (depcruise, biome) and [dotnet real adapter] (ARCH rules, IDE1006)
#  issue #38 (all bash-only, stub tools, run under SD_FAST=1):
#    #38-1 skipped tool/stack keeps the baseline -> [ratchet skipped tool], [ratchet skipped stack],
#          [python skip contract]; #38-2 node in hooks -> [typescript no node], [node probe];
#    #38-3 no write in full scope, `gate --format` -> [full no fix]; #38-4 -> [ratchet uncommitted keep];
#    #38-5 -> [knip order]; #38-6 -> [ts test blame]; #38-7 -> [ts monorepo roots];
#    #38 minors -> [templates minors]
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
SKILL_DIR="${SOFTWARE_DESIGN_SKILL_DIR:-$REPO/skills/software-design}"
SKILL_DIR="$(cd "$SKILL_DIR" && pwd)"
SC="$SKILL_DIR/scripts"
GATE="$SC/gate"
GUARD="$REPO/scripts/checks/software-design.sh"
BASH_BIN="${BASH:-$(type -P bash)}"
SD_FAST="${SD_FAST:-0}"
SD_STRICT_NETWORK="${SD_STRICT_NETWORK:-0}"

PASS=0
FAIL=0
SKIP=0
SUMMARY_PRINTED=0
S="$(mktemp -d "${TMPDIR:-/tmp}/software-design.XXXXXX")"
S="$(cd "$S" && pwd -P)"
print_summary() { echo "PASS: $PASS FAIL: $FAIL SKIP: $SKIP"; SUMMARY_PRINTED=1; }
on_exit() {
  local rc=$?
  if [ "$SUMMARY_PRINTED" -eq 0 ]; then
    echo "ABORTED: suite stopped before all cases ran" >&2
    print_summary
    [ "$rc" -eq 0 ] && rc=1
  fi
  chmod -R u+rwx "$S" 2>/dev/null || true
  rm -rf "$S"
  exit "$rc"
}
trap on_exit EXIT

export LC_ALL=C
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE CDPATH CURSOR_PROJECT_DIR SD_MUTATION SD_EXAMPLE_LINES \
  SD_EXAMPLE_RC SD_EXAMPLE_MARKER SD_CHANGED_FILES
export GIT_CEILING_DIRECTORIES="$S" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

# shellcheck source=lib/helpers.sh
. "$HERE/lib/helpers.sh"

# Scratch copy of the skill so generated stub adapters never touch the tree under test.
CP="$S/skillcopy"
cp -R "$SKILL_DIR" "$CP"
MIN="$S/minbin"
mkpath "$MIN"

# ---------------------------------------------------------------------------------------------
echo "# [detect]"
D() { run "$BASH_BIN" "$SC/detect.sh" "$@"; }

d="$S/f-dotnet"; mkdir -p "$d"; : >"$d/App.csproj"; : >"$d/Program.cs"; echo '{}' >"$d/host.json"
D "$d"
eq "detect: exit 0" 0 "$RC"
has "detect: dotnet stack" "$OUT" '"stacks":["dotnet"]'
has "detect: host.json -> functions" "$OUT" '"hosting":"functions"'
has "detect: brownfield" "$OUT" '"mode":"brownfield"'

d="$S/f-py"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"; : >"$d/Dockerfile"; printf 'name: x\nservices:\n  api:\n    host: containerapp\n' >"$d/azure.yaml"
D "$d"
has "detect: python + azure.yaml containerapp" "$OUT" '"hosting":"container-apps"'
has "detect: python stack" "$OUT" '"stacks":["python"]'
has "detect: signal path" "$OUT" 'azure.yaml'

d="$S/f-aas"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"; : >"$d/Dockerfile"; printf 'services:\n  api:\n    host: appservice\n' >"$d/azure.yaml"
D "$d"; has "detect: azure.yaml beats Dockerfile (appservice)" "$OUT" '"hosting":"app-service"'

d="$S/f-ts"; mkdir -p "$d"; echo '{}' >"$d/package.json"; echo '{}' >"$d/tsconfig.json"; : >"$d/index.ts"; : >"$d/Dockerfile"
D "$d"
has "detect: typescript stack" "$OUT" '"stacks":["typescript"]'
has "detect: Dockerfile alone -> container-apps" "$OUT" '"hosting":"container-apps"'

d="$S/f-empty"; mkdir -p "$d"
D "$d"
eq "detect: empty root exits 0" 0 "$RC"
has "detect: empty stacks" "$OUT" '"stacks":[]'
has "detect: empty hosting unknown" "$OUT" '"hosting":"unknown"'
has "detect: empty is greenfield" "$OUT" '"mode":"greenfield"'

d="$S/f-manifest"; mkdir -p "$d"; : >"$d/pyproject.toml"
D "$d"; has "detect: manifest without sources is greenfield" "$OUT" '"mode":"greenfield"'

d="$S/f-mono"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"; echo '{}' >"$d/package.json"; : >"$d/b.ts"; : >"$d/go.mod"
D "$d"
has "detect: monorepo true" "$OUT" '"monorepo":true'
has "detect: unsupported go" "$OUT" '"unsupported":["go"'

d="$S/f-bicep"; mkdir -p "$d"; echo "resource x 'Microsoft.Web/sites@2022-03-01' = {}" >"$d/main.bicep"
D "$d"; has "detect: Bicep Microsoft.Web/sites -> app-service" "$OUT" '"hosting":"app-service"'
has "detect: Bicep signal" "$OUT" '"signals":["main.bicep"]'
d="$S/f-aks"; mkdir -p "$d"; echo '{}' >"$d/nx.json"; echo 'name: c' >"$d/Chart.yaml"
D "$d"; has "detect: Chart.yaml -> aks" "$OUT" '"hosting":"aks"'
has "detect: nx.json marks a monorepo" "$OUT" '"monorepo":true'
d="$S/f-lambda"; mkdir -p "$d"; echo 'service: x' >"$d/serverless.yml"
D "$d"; has "detect: serverless.yml -> lambda" "$OUT" '"hosting":"lambda"'
d="$S/f-ecs"; mkdir -p "$d"; echo '{"containerDefinitions":[]}' >"$d/taskdef.json"
D "$d"; has "detect: ECS task definition -> ecs" "$OUT" '"hosting":"ecs"'
d="$S/f-go"; mkdir -p "$d"; echo 'module x' >"$d/go.mod"; echo 'package main' >"$d/main.go"
D "$d"
has "detect: go-only has no gated stack" "$OUT" '"stacks":[]'
has "detect: go-only is unsupported" "$OUT" '"unsupported":["go"]'
has "detect: go-only is brownfield" "$OUT" '"mode":"brownfield"'

# B29: a solution file listing every project is not a monorepo; an unlisted .csproj is
sln_fx() { # DIR: two projects on disk
  mkdir -p "$1/src/A" "$1/tests/T"; : >"$1/src/A/A.csproj"; : >"$1/tests/T/T.csproj"
}
d="$S/f-sln"; sln_fx "$d"
printf 'Project("{FAE04EC0-301F-11D3-BF4B-00C04F79EFBC}") = "A", "src\\A\\A.csproj", "{1}"\nEndProject\nProject("{FAE04EC0-301F-11D3-BF4B-00C04F79EFBC}") = "T", "tests\\T\\T.csproj", "{2}"\nEndProject\n' >"$d/App.sln"
D "$d"; has "detect: .sln listing all projects -> monorepo false" "$OUT" '"monorepo":false'
mkdir -p "$d/tools/X"; : >"$d/tools/X/X.csproj"
D "$d"; has "detect: .sln plus an unlisted .csproj -> monorepo true" "$OUT" '"monorepo":true'
d="$S/f-slnx"; sln_fx "$d"
printf '<Solution>\n  <Project Path="src/A/A.csproj" />\n  <Project Path="tests/T/T.csproj" />\n</Solution>\n' >"$d/App.slnx"
D "$d"; has "detect: .slnx listing all projects -> monorepo false" "$OUT" '"monorepo":false'
mkdir -p "$d/tools/X"; : >"$d/tools/X/X.csproj"
D "$d"; has "detect: .slnx plus an unlisted .csproj -> monorepo true" "$OUT" '"monorepo":true'

d="$S/f-wr"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"
D --write "$d"
if [ -f "$d/design/profile.json" ] && [ "$(cat "$d/design/profile.json")" = "$OUT" ]; then pass "detect: --write bytes equal stdout"; else fail "detect: --write bytes equal stdout"; fi

D "$S/does-not-exist"
eq "detect: missing root exit 1" 1 "$RC"
has "detect: missing root message" "$ERR" "software-design: root not found:"

echo "# [detect json]"
if command -v jq >/dev/null 2>&1; then
  d="$S/we\"ird dir"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a \"q\".py"
  D "$d"; RCD=$RC
  if [ "$RCD" = 0 ] && printf '%s' "$OUT" | jq -e . >/dev/null 2>&1; then pass "detect: JSON valid with space and quote in path"; else fail "detect: JSON valid with space and quote in path" "$OUT"; fi
  for fx in f-dotnet f-py f-ts f-empty f-mono; do
    D "$S/$fx"
    if printf '%s' "$OUT" | jq -e . >/dev/null 2>&1; then pass "detect: jq -e . $fx"; else fail "detect: jq -e . $fx"; fi
  done
else
  skip "detect: JSON validity via jq" "jq absent"
fi

# ---------------------------------------------------------------------------------------------
echo "# [preflight]"
PB="$S/stubs"; mkdir -p "$PB"
for t in python3 ruff pyright; do printf '#!/bin/sh\nexit 0\n' >"$PB/$t"; chmod +x "$PB/$t"; done
d="$S/pf1"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"
runin "$d" "PATH=$PB:$MIN" bash "$SC/preflight.sh"
eq "preflight: all tools present exit 0" 0 "$RC"
eq "preflight: all tools present silent" "0/0" "$OB/$EB"
ls "$d"/design/.preflight-* >/dev/null 2>&1 && pass "preflight: pass cached under design/" || fail "preflight: pass cached under design/"
t0="$(date +%s)"
runin "$d" "PATH=$MIN" bash "$SC/preflight.sh"   # tools gone from PATH: only a cache hit stays silent
t1="$(date +%s)"
eq "preflight: cache hit silent without tools" "0/0/0" "$RC/$OB/$EB"
le "preflight: cache hit within 2 s" "$((t1 - t0))" 2
d="$S/pf2"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"
mv "$PB/ruff" "$PB/ruff.off"
runin "$d" "PATH=$PB:$MIN" bash "$SC/preflight.sh"
eq "preflight: one tool missing -> exactly one line" 1 "$(printf '%s\n' "$OUT" | grep -c '^missing: ')"
has "preflight: names ruff" "$OUT" "missing: ruff"
ls "$d"/design/.preflight-* >/dev/null 2>&1 && fail "preflight: failure not cached" || pass "preflight: failure not cached"
d="$S/pf3"; mkdir -p "$d"
runin "$d" "PATH=$MIN" bash "$SC/preflight.sh"
eq "preflight: no stacks silent exit 0" "0/0" "$RC/$OB"
run "$BASH_BIN" "$SC/preflight.sh" "$S/nope"
eq "preflight: missing root exit 1" 1 "$RC"
# B50: an .importlinter config needs lint-imports
PB2="$S/stubs2"; mkdir -p "$PB2"
for t in python3 ruff pyright; do printf '#!/bin/sh\nexit 0\n' >"$PB2/$t"; chmod +x "$PB2/$t"; done
d="$S/pf4"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"; : >"$d/.importlinter"
runin "$d" "PATH=$PB2:$MIN" bash "$SC/preflight.sh"
has "preflight: .importlinter without lint-imports -> missing line" "$OUT" "missing: lint-imports ("
d="$S/pf5"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"
runin "$d" "PATH=$PB2:$MIN" bash "$SC/preflight.sh"
hasno "preflight: no .importlinter -> lint-imports not required" "$OUT$ERR" "lint-imports"
# B15: .importlinter joins the cache hash, so adding one after a cached pass is not served from the cache
d="$S/pf6"; mkdir -p "$d"; : >"$d/pyproject.toml"; : >"$d/a.py"
runin "$d" "PATH=$PB2:$MIN" bash "$SC/preflight.sh"
eq "preflight B15: first run passes silent (precondition)" "0/0/0" "$RC/$OB/$EB"
ls "$d"/design/.preflight-* >/dev/null 2>&1 && pass "preflight B15: pass is cached (precondition)" || fail "preflight B15: pass is cached (precondition)"
: >"$d/.importlinter"
runin "$d" "PATH=$PB2:$MIN" bash "$SC/preflight.sh"
eq "preflight B15: .importlinter added after a cached pass -> exit 0" 0 "$RC"
has "preflight B15: cache miss reports missing: lint-imports" "$OUT" "missing: lint-imports"

# ---------------------------------------------------------------------------------------------
echo "# [gate silence]"
R="$(mkrepo g1)"
G() { runin "$R" "$@"; }
for sc in "file x.txt" "closure" "full"; do
  # shellcheck disable=SC2086
  G bash "$GATE" --scope $sc --stack _example
  eq "gate silence: --scope $sc exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
done
G bash "$GATE" --scope file --stack _example --harness claude x.txt
eq "gate silence: claude harness zero bytes" "0/0/0" "$RC/$OB/$EB"

echo "# [gate trim]"
: >"$S/L50"
i=1; while [ $i -le 30 ]; do echo "src/f$((i % 7)).py:$i R$i problem number $i with some text" >>"$S/L50"; i=$((i + 1)); done
head -20 "$S/L50" >>"$S/L50"
G SD_EXAMPLE_LINES="$S/L50" bash "$GATE" --scope closure --stack _example
eq "gate trim: exit 2" 2 "$RC"
le "gate trim: at most 22 lines" "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')" 22
has "gate trim: more line" "$OUT" "… 10 more"
case "$(printf '%s\n' "$OUT" | tail -1)" in "rerun: scripts/gate --scope closure --harness none --stack _example") pass "gate trim: last line is rerun";; *) fail "gate trim: last line is rerun" "$(printf '%s\n' "$OUT" | tail -1)";; esac
vb="$(printf '%s\n' "$OUT" | grep -v '^… ' | grep -v '^rerun: ' | wc -c | tr -d ' ')"
le "gate trim: violation bytes <= 2048" "$vb" 2048
eq "gate trim: 20 violation lines" 20 "$(printf '%s\n' "$OUT" | grep -vc -e '^… ' -e '^rerun: ')"
printf 'z.py:1 R b\na.py:10 R b\na.py:2 R b\na.py:2 R b\n' >"$S/Ls"
G SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --scope closure --stack _example
eq "gate trim: sorted by path then numeric line, deduped" "a.py:2 R b|a.py:10 R b|z.py:1 R b|rerun: scripts/gate --scope closure --harness none --stack _example" "$(printf '%s\n' "$OUT" | tr '\n' '|' | sed 's/|$//')"

echo "# [gate harness output]"
G SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --scope closure --stack _example --harness claude
eq "gate claude: exit 2, violations on stderr only" "2/0" "$RC/$OB"
has "gate claude: stderr has rerun" "$ERR" "rerun: scripts/gate --scope closure --harness claude"
G SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --scope closure --stack _example --harness cursor
eq "gate cursor: exit 2, JSON on stdout, stderr empty" "2/0" "$RC/$EB"
has "gate cursor: followup_message JSON" "$OUT" '{"followup_message":"a.py:2 R b\n'
G SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --scope closure --stack _example --harness copilot
has "gate copilot: block decision JSON" "$OUT" '{"decision":"block","reason":"a.py:2 R b'

echo "# [gate infra]"
G SD_EXAMPLE_RC=1 bash "$GATE" --scope closure --stack _example --harness copilot
eq "gate infra: copilot exit 0, one stderr line, stdout empty" "0/1/0" "$RC/$(errlines)/$OB"
has "gate infra: copilot notice" "$ERR" "software-design: skipped _example: example-tool not found"
G SD_EXAMPLE_RC=1 bash "$GATE" --scope closure --stack _example --harness cursor
eq "gate infra cursor: exit 0, one stderr line" "0/1" "$RC/$(errlines)"
has "gate infra cursor: notice" "$ERR" "software-design: skipped"
G SD_EXAMPLE_RC=1 bash "$GATE" --scope closure --stack _example --harness git
eq "gate infra: git exit 1, notice on stdout" "1/0" "$RC/$EB"
has "gate infra: git notice" "$OUT" "software-design: skipped _example: example-tool not found"
G SD_EXAMPLE_RC=1 bash "$GATE" --scope closure --stack _example --harness none
eq "gate infra: none exit 1" 1 "$RC"

SK="$CP/scripts/stacks"
mkstub "$CP" stubviol 2 "a.py:1 R1 m1"
mkstub "$CP" stubbiome 1 "biome not found"
mkstub "$CP" stubtsc 1 "tsc not found"
mkstub "$CP" stubruff 1 "ruff not found"
mkstub "$CP" stubclean 0 ""
CG="$CP/scripts/gate"
G bash "$CG" --scope closure --harness claude --stack stubviol --stack stubbiome
eq "gate mixed: violation wins, exit 2" 2 "$RC"
eq "gate mixed: skip notice precedes violations, rerun last" "software-design: skipped stubbiome: biome not found|a.py:1 R1 m1|rerun: scripts/gate --scope closure --harness claude --stack stubviol --stack stubbiome" "$(printf '%s\n' "$ERR" | tr '\n' '|' | sed 's/|$//')"
G bash "$CG" --scope closure --harness claude --stack stubruff --stack stubtsc
eq "gate mixed: two infra under claude -> exit 0, one aggregated line" "0/software-design: skipped stubruff: ruff not found; stubtsc: tsc not found" "$RC/$ERR"
G bash "$CG" --scope closure --harness git --stack stubruff --stack stubtsc
eq "gate mixed: two infra under git -> exit 1 aggregated on stdout" "1/software-design: skipped stubruff: ruff not found; stubtsc: tsc not found" "$RC/$OUT"
G bash "$CG" --scope closure --harness claude --stack stubclean --stack stubclean
eq "gate mixed: all clean -> zero bytes" "0/0/0" "$RC/$OB/$EB"
G bash "$CG" --scope closure --harness claude --stack nosuchstack
eq "gate: unknown --stack without adapter is skipped under claude" "0/software-design: skipped nosuchstack: no adapter for nosuchstack" "$RC/$ERR"
G bash "$CG" --scope closure --harness git --stack nosuchstack
eq "gate: unknown --stack without adapter exits 1 under git" 1 "$RC"
# a configurable stub: lines, stderr line, sleep, exit code from the environment
cat >"$SK/stubx.sh" <<'EOS'
sd_stubx_applies() { return 0; }
sd_stubx_fix() { return 0; }
sd_stubx_run() {
  [ -n "${SD_STUB_LINES:-}" ] && cat "$SD_STUB_LINES"
  [ -n "${SD_STUB_ERR:-}" ] && echo "$SD_STUB_ERR" >&2
  [ -n "${SD_STUB_SLEEP:-}" ] && sleep "$SD_STUB_SLEEP"
  return "${SD_STUB_RC:-0}"
}
sd_stubx_check_file() { sd_stubx_run; }
sd_stubx_check_closure() { sd_stubx_run; }
sd_stubx_check_full() { sd_stubx_run; }
sd_stubx_fingerprints() { return 0; }
EOS
# B58: the ratchet infra notice carries its unit prefix once
R58="$(mkrepo rt58)"; mkdir -p "$R58/design/baseline"; printf 'ghost|R|src/g.py|m\n' >"$R58/design/baseline/ghost-x.txt"
runin "$R58" bash "$CG" --scope full --stack stubx --harness claude
eq "gate infra: ratchet notice exit 0 under claude" 0 "$RC"
has "gate infra: ratchet notice text" "$ERR" "software-design: skipped ratchet: ghost: no adapter"
eq "gate infra: ratchet notice has 'ratchet: ' exactly once" 1 "$(printf '%s' "$ERR" | grep -o 'ratchet: ' | wc -l | tr -d ' ')"
# B62 (gate level): all violations baselined but the adapter reported a skipped reason -> never silent 0
R62="$(mkrepo sk62)"; mkdir -p "$R62/design/baseline"; printf 'x|R1|a.py|m1\n' >"$R62/design/baseline/stubx-x.txt"
printf 'a.py:1 R1 m1\n' >"$S/Lb62"
runin "$R62" SD_STUB_LINES="$S/Lb62" SD_STUB_RC=2 "SD_STUB_ERR=software-design: skipped eslint failed to run (exit 2)" bash "$CG" --scope closure --stack stubx --harness claude
eq "gate infra: fully baselined + skipped reason under claude -> exit 0, notice only" "0/software-design: skipped stubx: eslint failed to run (exit 2)/0" "$RC/$ERR/$OB"
runin "$R62" SD_STUB_LINES="$S/Lb62" SD_STUB_RC=2 "SD_STUB_ERR=software-design: skipped eslint failed to run (exit 2)" bash "$CG" --scope closure --stack stubx --harness none
eq "gate infra: fully baselined + skipped reason under none -> exit 1, not silent" 1 "$RC"
runin "$R62" SD_STUB_LINES="$S/Lb62" SD_STUB_RC=2 bash "$CG" --scope closure --stack stubx --harness none
eq "gate infra: fully baselined without a reason -> clean exit 0" "0/0" "$RC/$OB"

# B19/B34: adapter exit 2 + a stderr skip line + empty stdout is a skip, not an empty violation list
R19="$(mkrepo sk19)"
runin "$R19" SD_STUB_RC=2 "SD_STUB_ERR=software-design: skipped eslint failed to run (exit 2)" bash "$CG" --scope closure --stack stubx --harness none
eq "gate B19: skip-only exit 2 under none -> exit 1" 1 "$RC"
eq "gate B19: skip-only exit 2 under none -> the skip notice and nothing else" "software-design: skipped stubx: eslint failed to run (exit 2)" "$OUT"
runin "$R19" SD_STUB_RC=2 "SD_STUB_ERR=software-design: skipped eslint failed to run (exit 2)" bash "$CG" --scope closure --stack stubx --harness claude
eq "gate B19: skip-only exit 2 under claude -> exit 0, notice only" "0/software-design: skipped stubx: eslint failed to run (exit 2)/0" "$RC/$ERR/$OB"
runin "$R19" SD_STUB_RC=2 bash "$CG" --scope closure --stack stubx --harness none
eq "gate B19: true negative (exit 2, no skip line, no output) stays exit 2" 2 "$RC"
hasno "gate B19: true negative prints no skip notice" "$OUT" "skipped"

if [ -n "$TIMEOUT_BIN" ]; then
  mkstub "$CP" stubslow 2 "a.py:1 R1 m1
a.py:2 R2 m2" 5
  G bash "$CG" --scope closure --harness claude --timeout 1 --stack stubslow
  eq "gate timeout: kept violations -> exit 2" 2 "$RC"
  eq "gate timeout: notice first, kept lines, rerun last" "software-design: skipped stubslow: timeout after 1s|a.py:1 R1 m1|a.py:2 R2 m2|rerun: scripts/gate --scope closure --harness claude --timeout 1 --stack stubslow" "$(printf '%s\n' "$ERR" | tr '\n' '|' | sed 's/|$//')"
  mkstub "$CP" stubhang 0 "" 5
  G bash "$CG" --scope closure --harness claude --timeout 1 --stack stubhang
  eq "gate timeout: no output -> infra, exit 0 under claude" "0/software-design: skipped stubhang: timeout after 1s" "$RC/$ERR"
else
  skip "gate timeout" "no timeout or gtimeout binary"
fi

echo "# [gate arguments]"
G bash "$GATE" --scope bogus
eq "gate args: bad scope exit 1 (none)" 1 "$RC"
G bash "$GATE" --harness claude --scope bogus
eq "gate args: bad scope under claude fails open" "0/1" "$RC/$(errlines)"
has "gate args: bad scope notice" "$ERR" "software-design: skipped bad --scope bogus"
G bash "$GATE" --harness none
eq "gate args: missing --scope exit 1" 1 "$RC"
ND="$S/nogit"; mkdir -p "$ND"
runin "$ND" bash "$GATE" --scope file --harness claude --stack _example
eq "gate: file scope with no paths outside git fails open" "0/software-design: skipped not a git repo" "$RC/$ERR"
runin "$ND" bash "$GATE" --scope file --harness git --stack _example
eq "gate: file scope outside git exits 1 under git" 1 "$RC"
G bash "$GATE" --scope file --stack _example
eq "gate: empty change set under file scope exits 0 silently" "0/0/0" "$RC/$OB/$EB"

echo "# [gate cursor caller]"
MK="$S/marker"
rm -f "$MK"
G CURSOR_PROJECT_DIR=/x SD_EXAMPLE_MARKER="$MK" bash "$GATE" --harness claude --scope closure --stack _example
eq "cursor caller (env): exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
[ -e "$MK" ] && fail "cursor caller (env): adapter not invoked" || pass "cursor caller (env): adapter not invoked"
printf '{"cursor_version":"1.0","tool_input":{"file_path":"a.py"}}' >"$S/cur.json"
RUN_STDIN="$S/cur.json"
G SD_EXAMPLE_MARKER="$MK" SD_EXAMPLE_RC=2 bash "$GATE" --harness claude --scope closure --stack _example
RUN_STDIN=/dev/null
eq "cursor caller (stdin cursor_version): exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
[ -e "$MK" ] && fail "cursor caller (stdin): adapter not invoked" || pass "cursor caller (stdin): adapter not invoked"
printf '{"tool_input":{"file_path":"a.py"}}' >"$S/noncur.json"
RUN_STDIN="$S/noncur.json"
G SD_EXAMPLE_MARKER="$MK" SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --harness claude --scope closure --stack _example
RUN_STDIN=/dev/null
eq "non-cursor stdin control: runs and blocks" 2 "$RC"
[ -e "$MK" ] && pass "non-cursor stdin control: adapter invoked" || fail "non-cursor stdin control: adapter invoked"
rm -f "$MK"
G CURSOR_PROJECT_DIR=/x SD_EXAMPLE_MARKER="$MK" bash "$GATE" --harness git --scope closure --stack _example
[ -e "$MK" ] && pass "cursor env does not skip under --harness git" || fail "cursor env does not skip under --harness git"

# B63d: the cursor_version check ignores how the payload ends (0/1/2 newlines, CRLF)
for pl in 0 1 2 crlf; do
  case "$pl" in
    0) printf '{"cursor_version":"1.0"}' ;;
    1) printf '{"cursor_version":"1.0"}\n' ;;
    2) printf '{"cursor_version":"1.0"}\n\n' ;;
    crlf) printf '{"cursor_version":"1.0"}\r\n' ;;
  esac >"$S/curnl-$pl.json"
  rm -f "$MK"; RUN_STDIN="$S/curnl-$pl.json"
  G SD_EXAMPLE_MARKER="$MK" SD_EXAMPLE_RC=2 bash "$GATE" --harness claude --scope closure --stack _example
  RUN_STDIN=/dev/null
  eq "cursor caller B63d ($pl): exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
  [ -e "$MK" ] && fail "cursor caller B63d ($pl): adapter not invoked" || pass "cursor caller B63d ($pl): adapter not invoked"
done

echo "# [gate no cache]"
rm -f "$MK"
G SD_EXAMPLE_MARKER="$MK" bash "$GATE" --scope closure --stack _example; G SD_EXAMPLE_MARKER="$MK" bash "$GATE" --scope closure --stack _example
eq "no cache: clean run twice invokes adapter twice" 2 "$(grep -c invoked "$MK")"
G SD_EXAMPLE_RC=2 SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --scope closure --stack _example; A="$RC/$OUT"
G SD_EXAMPLE_RC=2 SD_EXAMPLE_LINES="$S/Ls" bash "$GATE" --scope closure --stack _example
eq "no cache: violating run twice yields the same result" "$A" "$RC/$OUT"
eq "no cache: gate wrote no files in the repo" "" "$(cd "$R" && git status --porcelain)"

echo "# [mutation opt-in]"
MM="$S/mut"; rm -f "$MM"
mkstub "$CP" stubmut 0 "" "" "$MM"
G bash "$CG" --scope full --stack stubmut
[ -e "$MM" ] && fail "mutation: off when SD_MUTATION unset" || pass "mutation: off when SD_MUTATION unset"
G SD_MUTATION=1 bash "$CG" --scope closure --stack stubmut
[ -e "$MM" ] && fail "mutation: never under closure scope" || pass "mutation: never under closure scope"
G SD_MUTATION=1 bash "$CG" --scope full --stack stubmut
[ -e "$MM" ] && pass "mutation: runs under full with SD_MUTATION=1" || fail "mutation: runs under full with SD_MUTATION=1"

# ---------------------------------------------------------------------------------------------
echo "# [gate baseline filter]"
printf 'src/a.py:3 X1 old  problem\nsrc/b.py:9 X2 new problem\n' >"$S/L"
printf 'src/a.py:5 X1 old problem\n' >"$S/L2"
R="$(mkrepo bf1)"
mkdir -p "$R/design/baseline"
printf 'example|X1|src/a.py|old problem\n' >"$R/design/baseline/_example-example.txt"
: >"$R/design/baseline/_example.baselined"
for sc in "file x.txt" "closure" "full"; do
  # shellcheck disable=SC2086
  runin "$R" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope $sc --stack _example
  eq "baseline filter: --scope $sc exit 2" 2 "$RC"
  has "baseline filter: --scope $sc keeps new line" "$OUT" "src/b.py:9 X2"
  hasno "baseline filter: --scope $sc drops baselined line" "$OUT" "src/a.py:3 X1"
  # shellcheck disable=SC2086
  runin "$R" SD_EXAMPLE_LINES="$S/L2" bash "$GATE" --scope $sc --stack _example
  eq "baseline filter: --scope $sc all baselined -> clean" "0/0/0" "$RC/$OB/$EB"
done
runin "$R" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope closure --stack _example --harness claude
eq "baseline filter: claude harness, kept line only" "2/1" "$RC/$(printf '%s\n' "$ERR" | grep -c 'src/b.py:9 X2')"
# B17: a TMPDIR whose path holds a backslash (`\t`) must not change the filter result (awk -v would
# expand the escape in the output path)
runin "$R" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope closure --stack _example; A17="$RC/$OUT"
BSD="$S/tmp\\tdir"; mkdir -p "$BSD"
case "$BSD" in *\\*) pass "baseline filter: B17 TMPDIR holds a backslash (precondition)" ;; *) fail "baseline filter: B17 TMPDIR holds a backslash (precondition)" "$BSD" ;; esac
runin "$R" "TMPDIR=$BSD" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope closure --stack _example
eq "baseline filter: B17 backslash TMPDIR gives the same result as a plain TMPDIR" "$A17" "$RC/$OUT"
has "baseline filter: B17 backslash TMPDIR keeps the new line" "$OUT" "src/b.py:9 X2"
hasno "baseline filter: B17 backslash TMPDIR drops the baselined line" "$OUT" "src/a.py:3 X1"
R2="$(mkrepo bf2)"
runin "$R2" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope closure --stack _example
eq "baseline filter: no baseline -> exit 2" 2 "$RC"
has "baseline filter: no baseline keeps baselined-looking line" "$OUT" "src/a.py:3 X1"
has "baseline filter: no baseline keeps new line" "$OUT" "src/b.py:9 X2"
runin "$R" SD_EXAMPLE_RC=1 bash "$GATE" --scope closure --stack _example --harness git
eq "baseline filter: infra error still exits 1 with baseline" 1 "$RC"
R3="$(mkrepo bf3)"
mkdir -p "$R3/design/baseline"
printf 'ruff|X1|src/a.py|old problem\n' >"$R3/design/baseline/python-ruff.txt"
runin "$R3" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope file x.txt --stack _example
has "baseline filter: other stack's baseline does not filter" "$OUT" "src/a.py:3 X1"
# diff-guard and ratchet findings are never filtered
printf 'def t():\n    assert 1 == 1\n' >"$R/test_a.py"; (cd "$R" && git add test_a.py && git commit -q -m t && printf 'def t():\n    pass\n' >test_a.py)
runin "$R" SD_EXAMPLE_LINES="$S/L2" bash "$GATE" --scope closure --stack _example
eq "baseline filter: diff-guard finding survives a clean baselined stack" 2 "$RC"
has "baseline filter: diff-guard line kept" "$OUT" "diff-guard/removed-assertion"
runin "$R" SD_EXAMPLE_LINES="$S/L" bash "$GATE" --scope full --stack _example
has "baseline filter: ratchet finding kept under full" "$OUT" "ratchet/new example|X2"
# B77: 2000 baselined violations through a stub adapter finish fast (the per-line filter took ~20 s)
R="$(mkrepo bf77)"; mkdir -p "$R/design/baseline"
awk -v d="$S" -v r="$R" 'BEGIN{for(i=1;i<=2000;i++){printf "src/f%d.py:%d R%d message number %d\n", i, i, i, i > (d "/big.txt"); printf "x|R%d|src/f%d.py|message number %d\n", i, i, i > (r "/design/baseline/stubx-x.txt")}}'
t0="$(date +%s)"
runin "$R" SD_STUB_LINES="$S/big.txt" SD_STUB_RC=2 bash "$CG" --scope closure --stack stubx --harness none
t1="$(date +%s)"
eq "baseline filter: 2000 baselined lines -> exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
# B33: the call count is the signal (the gate normalizes once per unit, not once per line); the time
# bound is only a loose backstop against a slow machine. `bash -x` traces calls without product changes.
runin "$R" SD_STUB_LINES="$S/big.txt" SD_STUB_RC=2 bash -x "$CG" --scope closure --stack stubx --harness none
eq "baseline filter: B33 trace precondition (xtrace reached the filter)" 1 "$(printf '%s\n' "$ERR" | grep -c '^+* filter_baselined stubx')"
eq "baseline filter: B33 2000 lines -> sd_fingerprint_normalize runs once per unit" 1 "$(printf '%s\n' "$ERR" | grep -c '^+* sd_fingerprint_normalize k$')"
le "baseline filter: 2000 baselined lines finish within 10 s (backstop)" "$((t1 - t0))" 10
# B78: a timed-out unit is filtered too
if [ -n "$TIMEOUT_BIN" ]; then
  R="$(mkrepo bf78)"; mkdir -p "$R/design/baseline"; printf 'x|X1|src/a.py|old problem\n' >"$R/design/baseline/stubx-x.txt"
  runin "$R" SD_STUB_LINES="$S/L" SD_STUB_SLEEP=5 SD_STUB_RC=2 bash "$CG" --scope closure --stack stubx --timeout 1 --harness none
  eq "baseline filter: timed-out unit keeps the new line -> exit 2" 2 "$RC"
  has "baseline filter: timed-out unit keeps new line" "$OUT" "src/b.py:9 X2"
  hasno "baseline filter: timed-out unit drops baselined line" "$OUT" "src/a.py:3 X1"
  has "baseline filter: timed-out unit still records the timeout" "$OUT" "timeout after 1s"
  runin "$R" SD_STUB_LINES="$S/L2" SD_STUB_SLEEP=5 SD_STUB_RC=2 bash "$CG" --scope closure --stack stubx --timeout 1 --harness none
  hasno "baseline filter: timed-out, only baselined lines -> no violation output" "$OUT" "src/a.py:"
  has "baseline filter: timed-out, only baselined lines -> timeout notice" "$OUT" "timeout after 1s"
else
  skip "baseline filter: timed-out unit" "no timeout or gtimeout binary"
fi

echo "# [diff-guard]"
R="$(mkrepo dg)"
printf 'def test_a():\n    assert f() == 1\n    assert g()\n' >"$R/t.py"; (cd "$R" && git add -A && git commit -q -m t)
printf 'def test_a():\n    assert f() == 1\n' >"$R/t.py"
runin "$R" bash "$SC/diff-guard.sh"
eq "diff-guard: deleted assert flagged exit 2" 2 "$RC"
has "diff-guard: names the rule and file" "$OUT" "t.py:"
has "diff-guard: rule id" "$OUT" "diff-guard/removed-assertion"
printf 'def test_a():\n    assert f() == 1\n    assert g()\n\n# comment\n' >"$R/t.py"
runin "$R" bash "$SC/diff-guard.sh"
eq "diff-guard: unrelated edit flags nothing" "0/0/0" "$RC/$OB/$EB"
printf 'def test_a():\n    assert g()\n    assert f() == 1\n' >"$R/t.py"
runin "$R" bash "$SC/diff-guard.sh"
eq "diff-guard: reordered assertions are not a removal" "0/0" "$RC/$OB"
printf 'def test_a():\n    assert f() == 1\n    assert g()\n@pytest.mark.skip\ndef test_b(): pass\nit.only("x")\n' >"$R/t.py"
runin "$R" bash "$SC/diff-guard.sh"
has "diff-guard: added skip" "$OUT" "diff-guard/added-skip"
has "diff-guard: added only" "$OUT" "diff-guard/added-only"
runin "$R" bash "$SC/diff-guard.sh" no-such-ref
eq "diff-guard: bad base ref exit 1" 1 "$RC"
runin "$ND" bash "$SC/diff-guard.sh"
eq "diff-guard: not a git repo exit 1" 1 "$RC"
R="$(mkrepo dg2)"
mkdir -p "$R/design/baseline"; printf 'ruff 1\n' >"$R/design/baseline/counts.txt"; (cd "$R" && git add -A && git commit -q -m b)
printf 'ruff 5\n' >"$R/design/baseline/counts.txt"
runin "$R" bash "$SC/diff-guard.sh"
has "diff-guard: baseline count growth flagged" "$OUT" "diff-guard/baseline-grew"
# B24: a newly added counts.txt is not a rise from 0
R="$(mkrepo dg3)"
mkdir -p "$R/design/baseline"; printf 'x\n' >"$R/design/baseline/ruff.txt"; printf 'ruff 1\n' >"$R/design/baseline/other.txt"; (cd "$R" && git add -A && git commit -q -m b)
printf 'ruff 3\n' >"$R/design/baseline/counts.txt"; (cd "$R" && git add -A)
runin "$R" bash "$SC/diff-guard.sh"
hasno "diff-guard: new counts.txt is not 'rose from 0'" "$OUT" "rose from 0"
(cd "$R" && git commit -q -m c); printf 'ruff 5\n' >"$R/design/baseline/counts.txt"
runin "$R" bash "$SC/diff-guard.sh"
has "diff-guard: raised existing count flagged" "$OUT" "baseline-grew"
# B17 diff-guard: a TMPDIR whose path holds a backslash must not hide the base counts (awk -v would
# expand `\t` in the temp path, read nothing, and make every key look grown)
DBS="$S/dgtmp\\tdir"; mkdir -p "$DBS"
case "$DBS" in *\\*) pass "diff-guard: B17 TMPDIR holds a backslash (precondition)" ;; *) fail "diff-guard: B17 TMPDIR holds a backslash (precondition)" "$DBS" ;; esac
dgb17() { # dgb17 <name> <base counts> <working counts>
  R="$(mkrepo "$1")"; mkdir -p "$R/design/baseline"
  printf '%s\n' "$2" >"$R/design/baseline/counts.txt"; (cd "$R" && git add -A && git commit -q -m b)
  printf '%s\n' "$3" >"$R/design/baseline/counts.txt"
  runin "$R" "TMPDIR=$DBS" bash "$SC/diff-guard.sh"
}
dgb17 dgb17a 'python-ruff 3' 'python-ruff 2'
hasno "diff-guard: B17 diff-guard backslash TMPDIR, lowered stem count -> no baseline-grew" "$OUT" "baseline-grew"
eq "diff-guard: B17 diff-guard backslash TMPDIR, lowered stem count -> exit 0" 0 "$RC"
dgb17 dgb17b 'ruff 3' 'python-ruff 3'
hasno "diff-guard: B17 diff-guard backslash TMPDIR, legacy base line -> no rose from" "$OUT" "rose from"
eq "diff-guard: B17 diff-guard backslash TMPDIR, legacy base line -> exit 0" 0 "$RC"
dgb17 dgb17c 'python-ruff 3' 'python-ruff 4'
has "diff-guard: B17 diff-guard backslash TMPDIR, positive control reads the base" "$OUT" "rose from 3 to 4"

# ---------------------------------------------------------------------------------------------
echo "# [baseline refuses] and [ratchet]"
printf 'a.py:3 R1 first  problem\nb.py:4 R2 second problem\n' >"$S/B2"
R="$(mkrepo rt)"
runin "$R" bash "$SC/ratchet.sh"
eq "ratchet: no baseline dir -> silent exit 0" "0/0/0" "$RC/$OB/$EB"
runin "$R" SD_EXAMPLE_LINES="$S/B2" bash "$SC/baseline.sh" --stack _example
eq "baseline: records exit 0" 0 "$RC"
BL="$R/design/baseline"
eq "baseline: fingerprint file content" "example|R1|a.py|first problem
example|R2|b.py|second problem" "$(cat "$BL/_example-example.txt")"
eq "baseline: counts.txt keyed by stem" "_example-example 2" "$(cat "$BL/counts.txt")"
[ -f "$BL/_example.baselined" ] && pass "baseline: .baselined marker" || fail "baseline: .baselined marker"
runin "$R" SD_EXAMPLE_LINES="$S/B2" bash "$SC/ratchet.sh"
eq "ratchet: unchanged -> exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
printf 'a.py:3 R1 first problem\nb.py:4 R2 second problem\nc.py:1 R3 third\n' >"$S/B3"
runin "$R" SD_EXAMPLE_LINES="$S/B3" bash "$SC/ratchet.sh"
eq "ratchet: one added -> exit 2" 2 "$RC"
has "ratchet: new fingerprint line" "$OUT" "c.py:0 ratchet/new example|R3 third"
has "ratchet: count rose line" "$OUT" "design/baseline/counts.txt:0 ratchet/count _example-example 2→3"
cksum "$BL"/* >"$S/ck1"
printf 'a.py:7 R1 first problem\n' >"$S/B1"
runin "$R" SD_EXAMPLE_LINES="$S/B1" bash "$SC/ratchet.sh"
eq "ratchet: fewer -> exit 0 silent" "0/0/0" "$RC/$OB/$EB"
eq "ratchet: baseline lowered" "example|R1|a.py|first problem" "$(cat "$BL/_example-example.txt")"
eq "ratchet: counts lowered (stem key)" "_example-example 1" "$(cat "$BL/counts.txt")"
runin "$R" SD_EXAMPLE_LINES="$S/B3" bash "$SC/ratchet.sh"
eq "ratchet: never raised back (re-adding is a violation)" 2 "$RC"
cksum "$BL"/* >"$S/ck2"
cp "$S/ck2" "$S/ck3"
runin "$R" SD_EXAMPLE_LINES="$S/B3" bash "$SC/baseline.sh" --stack _example
eq "baseline: refuses to overwrite without --force" 1 "$RC"
has "baseline: refusal message" "$ERR" "baseline exists for _example; use --force"
cksum "$BL"/* >"$S/ck4"
eq "baseline: refusal leaves files unchanged" "$(cat "$S/ck3")" "$(cat "$S/ck4")"
runin "$R" SD_EXAMPLE_LINES="$S/B3" bash "$SC/baseline.sh" --stack _example --force
eq "baseline: --force replaces" 0 "$RC"
eq "baseline: --force counts (stem key)" "_example-example 3" "$(cat "$BL/counts.txt")"
runin "$ND" bash "$SC/baseline.sh"
eq "baseline: no stacks detected exit 1" 1 "$RC"

# B35: counts.txt is keyed by baseline-file stem (<stack>-<tool>); two stacks sharing a tool stay independent.
# stka and stkb are stub adapters whose fingerprints come from $SD_FPA / $SD_FPB (tool `x` in both).
for n in a b; do
  cat >"$SK/stk$n.sh" <<EOS
sd_stk${n}_applies() { return 0; }
sd_stk${n}_fix() { return 0; }
sd_stk${n}_run() { return 0; }
sd_stk${n}_check_file() { return 0; }
sd_stk${n}_check_closure() { return 0; }
sd_stk${n}_check_full() { return 0; }
sd_stk${n}_fingerprints() { [ -n "\${SD_FP$(printf %s "$n" | tr a-z A-Z):-}" ] && cat "\$SD_FP$(printf %s "$n" | tr a-z A-Z)"; return 0; }
EOS
done
BS="$CP/scripts"
printf 'x|R1|a.py|m1\nx|R2|a.py|m2\nx|R3|a.py|m3\n' >"$S/FA3"
printf 'x|R1|a.py|m1\nx|R2|a.py|m2\nx|R3|a.py|m3\nx|R4|a.py|m4\n' >"$S/FA4"
printf 'x|R1|a.py|m1\nx|R2|a.py|m2\n' >"$S/FA2"
printf 'x|R1|b.py|m1\nx|R2|b.py|m2\n' >"$S/FB2"
printf 'x|R1|b.py|m1\n' >"$S/FB1"
R="$(mkrepo b35)"; BL="$R/design/baseline"
runin "$R" SD_FPA="$S/FA3" SD_FPB="$S/FB2" bash "$BS/baseline.sh" --stack stka --stack stkb
eq "B35 baseline: two stacks sharing a tool -> two stem counts" "stka-x 3
stkb-x 2" "$(cat "$BL/counts.txt")"
eq "B35 baseline: no bare tool key" 0 "$(grep -c '^x ' "$BL/counts.txt")"
runin "$R" SD_FPA="$S/FA3" SD_FPB="$S/FB2" bash "$BS/ratchet.sh"
eq "B35 ratchet: unchanged -> silent exit 0" "0/0/0" "$RC/$OB/$EB"
runin "$R" SD_FPA="$S/FA4" SD_FPB="$S/FB2" bash "$BS/ratchet.sh"
eq "B35 ratchet: rise in one stack exits 2" 2 "$RC"
has "B35 ratchet: rise names the stem" "$OUT" "ratchet/count stka-x 3→4"
hasno "B35 ratchet: the other stack's count is not flagged" "$OUT" "stkb-x"
runin "$R" SD_FPA="$S/FA3" SD_FPB="$S/FB1" bash "$BS/ratchet.sh"
eq "B35 ratchet: lowering one stack exits 0 silent" "0/0/0" "$RC/$OB/$EB"
eq "B35 ratchet: lowering rewrites only that stem" "stka-x 3
stkb-x 1" "$(cat "$BL/counts.txt")"
# a legacy `<tool> N` counts.txt is read as the count of every matching stem
R="$(mkrepo b35r)"; BL="$R/design/baseline"; mkdir -p "$BL"
LC_ALL=C sort "$S/FA2" >"$BL/stka-x.txt"
LC_ALL=C sort "$S/FB2" >"$BL/stkb-x.txt"
printf 'x 2\n' >"$BL/counts.txt"
runin "$R" SD_FPA="$S/FA3" SD_FPB="$S/FB2" bash "$BS/ratchet.sh"
has "B35 legacy: rise measured against the legacy count, named by stem" "$OUT" "ratchet/count stka-x 2→3"
# ratchet lowering stka over legacy `x 5` writes stkb-x 5 and drops the legacy line
R="$(mkrepo b35l)"; BL="$R/design/baseline"; mkdir -p "$BL"
LC_ALL=C sort "$S/FA3" >"$BL/stka-x.txt"; LC_ALL=C sort "$S/FB2" >"$BL/stkb-x.txt"
printf 'x 5\n' >"$BL/counts.txt"
runin "$R" SD_FPA="$S/FA2" SD_FPB="$S/FB2" bash "$BS/ratchet.sh"
eq "B35 legacy: ratchet lowering is silent exit 0" "0/0/0" "$RC/$OB/$EB"
eq "B35 legacy: lowering stka over legacy x 5 writes stkb-x 5 and drops x" "stka-x 2
stkb-x 5" "$(cat "$BL/counts.txt")"
# a partial baseline.sh --stack stka over a legacy line keeps stkb-x at the legacy count
R="$(mkrepo b35p)"; BL="$R/design/baseline"; mkdir -p "$BL"
LC_ALL=C sort "$S/FA3" >"$BL/stka-x.txt"; LC_ALL=C sort "$S/FB2" >"$BL/stkb-x.txt"
printf 'x 5\n' >"$BL/counts.txt"
runin "$R" SD_FPA="$S/FA3" bash "$BS/baseline.sh" --stack stka --force
eq "B35 legacy: partial baseline --stack stka keeps stkb-x at the legacy count" "stka-x 3
stkb-x 5" "$(cat "$BL/counts.txt")"
# diff-guard: stem keys against the base's whole counts.txt
dgc() { # name BASE-COUNTS HEAD-COUNTS -> repo with the base committed and the head in the work tree
  local d; d="$(mkrepo "$1")"; mkdir -p "$d/design/baseline"
  printf '%s\n' "x" >"$d/design/baseline/stka-x.txt"; printf '%b' "$2" >"$d/design/baseline/counts.txt"
  (cd "$d" && git add -A && git commit -q -m b); printf '%b' "$3" >"$d/design/baseline/counts.txt"
  printf '%s' "$d"
}
R="$(dgc dgs 'stka-x 3\n' 'stka-x 4\n')"; runin "$R" bash "$SC/diff-guard.sh"
eq "B35 diff-guard: stem count rise exits 2" 2 "$RC"
has "B35 diff-guard: stem rise names key and counts" "$OUT" "diff-guard/baseline-grew count for stka-x rose from 3 to 4"
R="$(dgc dgl 'x 5\n' 'stka-x 5\n')"; runin "$R" bash "$SC/diff-guard.sh"
eq "B35 diff-guard: legacy -> stem rewrite (x 5 -> stka-x 5) is not flagged" "0/0/0" "$RC/$OB/$EB"
R="$(dgc dgl6 'x 5\n' 'stka-x 6\n')"; runin "$R" bash "$SC/diff-guard.sh"
eq "B35 diff-guard: stka-x 6 over legacy x 5 exits 2" 2 "$RC"
has "B35 diff-guard: legacy rise says from 5 to 6" "$OUT" "count for stka-x rose from 5 to 6"
R="$(dgc dgl4 'x 5\n' 'x 5\nstka-x 4\n')"; runin "$R" bash "$SC/diff-guard.sh"
eq "B35 diff-guard: base x 5, head x 5 + stka-x 4 -> exit 0" "0/0/0" "$RC/$OB/$EB"

echo "# [fingerprints]"
fp() { (. "$SC/lib/common.sh"; sd_fingerprint_normalize "$1" <"$2"); }
# B17: sd_trim passes the rerun string through ENVIRON, so a backslash in a quoted path survives (awk -v would expand `\t`)
TR="$( . "$SC/lib/common.sh"; printf 'x.py:1 R1 m\n' | sd_trim "scripts/gate --scope file $(printf %q 'src/a\tb.py')" )"
has "trim B17: rerun line keeps the literal double backslash of a %q-quoted path" "$TR" 'rerun: scripts/gate --scope file src/a\\tb.py'
printf 'a.py:3 R1 some   spaced\tmessage\n' >"$S/f1"; printf 'a.py:30 R1 some spaced message\n' >"$S/f2"
eq "fingerprint: line number and whitespace excluded" "$(fp t "$S/f1")" "$(fp t "$S/f2")"
eq "fingerprint: format" "t|R1|a.py|some spaced message" "$(fp t "$S/f1")"
eq "fingerprint: deterministic" "$(fp t "$S/L")" "$(fp t "$S/L")"
EX() { (. "$SC/stacks/_example.sh"; SD_EXAMPLE_LINES="$1" sd__example_fingerprints); }
eq "fingerprints: _example adapter stable under a shifted line" "$(EX "$S/f1")" "$(EX "$S/f2")"

# ---------------------------------------------------------------------------------------------
echo "# [import-linter converter]"
CV() { (cd "$S/ilcwd" && . "$SC/lib/common.sh" && . "$SC/stacks/python.sh" && sd_python__conv_importlinter <"$1"); }
mkdir -p "$S/ilcwd"
hdr='=========
Contracts
=========

Analyzed 3 files, 1 dependencies.
---------------------------------

Domain is pure BROKEN

Contracts: 0 kept, 1 broken.

----------------
Broken contracts
----------------

Domain is pure
--------------

app.domain is not allowed to import app.infrastructure:
'
EXPECT="app/domain/model.py:1 import-linter app.domain.model -> app.infrastructure.db breaks contract: Domain is pure"
printf '%s\n-   app.domain.model -> app.infrastructure.db (l.1)\n' "$hdr" >"$S/il3"
eq "import-linter: three-space form parses to one line" "$EXPECT" "$(CV "$S/il3")"
printf '%s\n- app.domain.model -> app.infrastructure.db (l.1)\n' "$hdr" >"$S/il1"
eq "import-linter: one-space form parses" "$EXPECT" "$(CV "$S/il1")"
printf '%s\n-\tapp.domain.model  ->  app.infrastructure.db (l.1)\n' "$hdr" >"$S/ilt"
eq "import-linter: tab and double spaces parse" "$EXPECT" "$(CV "$S/ilt")"
{ cat "$S/il3"; printf '    -   x.y -> z.w (l.2)\n'; } >"$S/ili"
eq "import-linter: indented detail line ignored" "$EXPECT" "$(CV "$S/ili")"
printf 'Contracts\n---------\n\nAll kept.\n' >"$S/ilk"
eq "import-linter: no broken contract -> no output" "" "$(CV "$S/ilk")"
RF() { (. "$SC/lib/common.sh"; . "$SC/stacks/python.sh"; sd_python__conv_ruff); }
FL() { (. "$SC/lib/common.sh"; . "$SC/stacks/python.sh"; sd_python__conv_flake8); }
eq "flake8 converter: leading ./ stripped (B73)" "src/x.py:3 F401 'os' imported but unused" "$(printf "./src/x.py:3:1: F401 'os' imported but unused\n" | FL)"
eq "ruff converter: concise line" "a.py:1 F401 os imported but unused" "$(printf 'a.py:1:8: F401 [*] os imported but unused\n' | RF)"

# ---------------------------------------------------------------------------------------------
echo "# [missing tool -> infra] (PATH without ruff, node, dotnet)"
for st in python typescript dotnet; do
  R="$(mkrepo mt-$st)"
  case "$st" in
    python) : >"$R/pyproject.toml"; echo "x = 1" >"$R/a.py" ;;
    typescript) echo '{}' >"$R/package.json"; echo '{}' >"$R/tsconfig.json"; echo "export const x = 1" >"$R/a.ts" ;;
    dotnet) : >"$R/App.csproj"; echo "class A {}" >"$R/A.cs" ;;
  esac
  runin "$R" "PATH=$MIN" bash "$GATE" --scope closure --harness git --stack "$st"
  eq "missing tool: $st exits 1 under git" 1 "$RC"
  has "missing tool: $st notice names the unit" "$OUT" "software-design: skipped $st:"
  runin "$R" "PATH=$MIN" bash "$GATE" --scope closure --harness claude --stack "$st"
  eq "missing tool: $st fails open under claude" "0/1" "$RC/$(errlines)"
done

echo "# [python real tool]"
if [ "$SD_FAST" = 1 ]; then
  skip "python real tool: ruff violation reported" "(SD_FAST=1)"
elif command -v ruff >/dev/null 2>&1 && command -v pyright >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
  R="$(mkrepo pyreal)"
  printf '[tool.ruff]\nline-length = 100\n' >"$R/pyproject.toml"; printf 'print(undefined_name)\n' >"$R/a.py"
  runin "$R" bash "$GATE" --scope file --stack python --harness none a.py
  eq "python real tool: undefined name exit 2" 2 "$RC"
  has "python real tool: F821 reported" "$OUT" "a.py:1 F821"
else
  skip "python real tool: ruff violation reported" "ruff/pyright/python3 absent"
fi

# ---------------------------------------------------------------------------------------------
echo "# [python layers and naming, real tools]"
if [ "$SD_FAST" = 1 ]; then
  skip "python layers and naming: import-linter 4-layer contract and ruff N" "(SD_FAST=1)"
elif command -v lint-imports >/dev/null 2>&1 && command -v ruff >/dev/null 2>&1; then
  PT="$SKILL_DIR/assets/templates/python"
  PL="$(mkrepo pylay)"; cp "$PT/.importlinter" "$PT/pyproject.toml" "$PL/"
  for l in domain application infrastructure interfaces; do mkdir -p "$PL/src/app/$l"; : >"$PL/src/app/$l/__init__.py"; echo "v = 1" >"$PL/src/app/$l/m.py"; done
  : >"$PL/src/app/__init__.py"
  il() { runin "$PL" bash -c '. "$1/lib/common.sh"; . "$1/stacks/python.sh"; sd_python__run_importlinter' _ "$SC"; }
  il; eq "python layers (import-linter): clean 4-layer tree exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
  for pair in domain:application domain:infrastructure domain:interfaces application:infrastructure application:interfaces; do
    f="${pair%%:*}"; t="${pair#*:}"
    printf 'from app.%s import m\nw = m.v\n' "$t" >"$PL/src/app/$f/bad.py"; il
    eq "python layers (import-linter): $f -> $t is forbidden (exit 2)" 2 "$RC"
    has "python layers (import-linter): $f -> $t names the importer and the contract" "$OUT" "src/app/$f/bad.py:1 import-linter app.$f.bad -> app.$t.m breaks contract: Layered architecture"
    rm "$PL/src/app/$f/bad.py"
  done
  for pair in application:domain infrastructure:domain infrastructure:application interfaces:domain interfaces:application interfaces:infrastructure infrastructure:interfaces; do
    f="${pair%%:*}"; t="${pair#*:}"
    printf 'from app.%s import m\nw = m.v\n' "$t" >"$PL/src/app/$f/ok.py"; il
    eq "python layers (import-linter): $f -> $t is allowed (exit 0, silent)" "0/0/0" "$RC/$OB/$EB"
    rm "$PL/src/app/$f/ok.py"
  done
  printf 'def BadName():\n    return 1\n\n\nclass bad_class:\n    pass\n' >"$PL/src/app/domain/naming_bad.py"
  runin "$PL" ruff check --no-cache src
  eq "python naming (ruff N): non-conforming names exit 1" 1 "$RC"
  has "python naming (ruff N): N802 function name" "$OUT" "N802 Function name \`BadName\` should be lowercase"
  has "python naming (ruff N): N801 class name" "$OUT" "N801 Class name \`bad_class\` should use CapWords convention"
  printf 'def good_name():\n    return 1\n\n\nclass GoodClass:\n    pass\n' >"$PL/src/app/domain/naming_bad.py"
  runin "$PL" ruff check --no-cache src
  eq "python naming (ruff N): conforming names exit 0" 0 "$RC"
else
  skip "python layers and naming: import-linter 4-layer contract and ruff N" "lint-imports/ruff absent"
fi

# ---------------------------------------------------------------------------------------------
echo "# [adapter fingerprints, tool-free] (PATH stubs emit canned tool output)"
# adapter_run ROOT PATH [VAR=val...] FUNCTION: source the real adapter and call FUNCTION in ROOT.
fp_py() { runin "$1" "PATH=$2" "STUB_LINE=$3" bash -c '. "$1/lib/common.sh"; . "$1/stacks/python.sh"; sd_python_fingerprints' _ "$SC"; }
PS="$S/pystubs"; mkdir -p "$PS"
printf '#!/bin/sh\nexit 0\n' >"$PS/python3"; printf '#!/bin/sh\nexit 0\n' >"$PS/pyright"; printf '#!/bin/sh\nexit 0\n' >"$PS/vulture"
printf '#!/bin/sh\necho "a.py:${STUB_LINE:-1}:8: F401 [*] os imported but unused"\nexit 1\n' >"$PS/ruff"
chmod +x "$PS"/*
R="$(mkrepo pyfp)"; : >"$R/pyproject.toml"; echo "import os" >"$R/a.py"
fp_py "$R" "$PS:$MIN" 1; A="$RC/$OUT"
eq "python fingerprints (stub): parsed and normalized" "0/ruff|F401|a.py|os imported but unused" "$A"
fp_py "$R" "$PS:$MIN" 1; eq "python fingerprints (stub): stable across two runs" "$A" "$RC/$OUT"
fp_py "$R" "$PS:$MIN" 9; eq "python fingerprints (stub): unchanged when the line shifts" "$A" "$RC/$OUT"
runin "$R" "PATH=$MIN" bash -c '. "$1/lib/common.sh"; . "$1/stacks/python.sh"; sd_python_fingerprints' _ "$SC"
eq "python fingerprints: missing tools -> infra exit 1" 1 "$RC"

echo "# [adapter fingerprints, real tools]"
if [ "$SD_FAST" = 1 ]; then
  skip "python fingerprints (real tools)" "(SD_FAST=1)"
elif command -v ruff >/dev/null 2>&1 && command -v pyright >/dev/null 2>&1 && command -v vulture >/dev/null 2>&1; then
  R="$(mkrepo pyfpreal)"; printf '[tool.ruff]\nline-length = 100\n' >"$R/pyproject.toml"; printf 'import os\n' >"$R/a.py"
  fp_py "$R" "$PATH" 1; A="$RC/$OUT"
  eq "python fingerprints (real): exit 0" 0 "$RC"; has "python fingerprints (real): ruff F401 line" "$OUT" "ruff|F401|a.py|"
  fp_py "$R" "$PATH" 1; eq "python fingerprints (real): stable across two runs" "$A" "$RC/$OUT"
  printf '# note\nimport os\n' >"$R/a.py"
  fp_py "$R" "$PATH" 1; eq "python fingerprints (real): unchanged when a line shifts" "$A" "$RC/$OUT"
else
  skip "python fingerprints (real tools)" "ruff, pyright or vulture absent"
fi

# ---------------------------------------------------------------------------------------------
echo "# [typescript adapter, tool-free] (PATH stubs of node and npx; B60 B61 B62)"
TB="$S/tsbin"; mkdir -p "$TB"; TBN="$S/tsbin-nonpx"; mkdir -p "$TBN"
printf '#!/bin/sh\nexit 0\n' >"$TBN/node"; chmod +x "$TBN/node"
cp "$TBN/node" "$TB/node"
cat >"$TB/npx" <<'STUB'
#!/bin/sh
# npx --no-install TOOL ARGS: biome prints $STUB_BIOME (exit $STUB_BIOME_RC), tsc prints $STUB_TSC (exit $STUB_TSC_RC)
shift
case "$1" in
  biome) [ -n "${STUB_BIOME:-}" ] && cat "$STUB_BIOME"; exit "${STUB_BIOME_RC:-0}" ;;
  tsc) [ -n "${STUB_TSC:-}" ] && cat "$STUB_TSC"; exit "${STUB_TSC_RC:-0}" ;;
esac
exit 0
STUB
chmod +x "$TB/npx"
TSF="$(mkrepo tsfake)"; mkdir -p "$TSF/src" "$TSF/node_modules/.bin"
echo '{}' >"$TSF/package.json"; echo '{}' >"$TSF/tsconfig.json"; echo 'export const a = 1;' >"$TSF/src/a.ts"
printf 'node_modules\n' >"$TSF/.gitignore"
for t in biome tsc; do printf '#!/bin/sh\nexit 0\n' >"$TSF/node_modules/.bin/$t"; chmod +x "$TSF/node_modules/.bin/$t"; done
(cd "$TSF" && git add -A && git commit -q -m fx); echo 'export const a = 2;' >"$TSF/src/a.ts"
# B60: node present, runner missing -> the reason names the runner, not node
runin "$TSF" "PATH=$TBN:$MIN" bash "$GATE" --scope closure --stack typescript --harness git
eq "typescript tool-free: runner missing exits 1 under git" 1 "$RC"
has "typescript tool-free: reason names npx, not node" "$OUT" "software-design: skipped typescript: npx not found (install npx)"
# isolated HOME and no version-manager variables, so the #38-2 node probe cannot find a real node
mkdir -p "$S/nonode-home"
runin "$TSF" "HOME=$S/nonode-home" NVM_DIR= VOLTA_HOME= "PATH=$MIN" bash "$GATE" --scope closure --stack typescript --harness git
has "typescript tool-free: node missing keeps the node reason" "$OUT" "node not found in the hook environment"
# B61: location-less TS5083 is kept, attributed to tsconfig.json:1 (closure and file scope)
printf "error TS5083: Cannot read file '/x/tsconfig.base.json'.\n" >"$S/tsc5083"
runin "$TSF" "PATH=$TB:$MIN" "STUB_TSC=$S/tsc5083" STUB_TSC_RC=2 bash "$GATE" --scope closure --stack typescript --harness none
eq "typescript tool-free: location-less tsc error exit 2 (closure)" 2 "$RC"
has "typescript tool-free: tsconfig.json:1 TS5083 (closure)" "$OUT" "tsconfig.json:1 TS5083 Cannot read file"
runin "$TSF" "PATH=$TB:$MIN" "STUB_TSC=$S/tsc5083" STUB_TSC_RC=2 bash "$GATE" --scope file src/a.ts --stack typescript --harness none
eq "typescript tool-free: location-less tsc error exit 2 (file scope, tsconfig not in file list)" 2 "$RC"
has "typescript tool-free: tsconfig.json:1 TS5083 (file scope)" "$OUT" "tsconfig.json:1 TS5083 Cannot read file"
printf "src/a.ts(3,5): error TS2322: Type 'x' is not assignable.\n" >"$S/tsc2322"
runin "$TSF" "PATH=$TB:$MIN" "STUB_TSC=$S/tsc2322" STUB_TSC_RC=2 bash "$GATE" --scope closure --stack typescript --harness none
has "typescript tool-free: located diagnostic unchanged" "$OUT" "src/a.ts:3 TS2322 Type 'x' is not assignable."
# B62: violation lines plus a tool that fails without output -> adapter exit 2 with a skipped line
printf '::error title=lint/style,file=src/a.ts,line=1::bad style\n' >"$S/biome1"
adapter_ts() { runin "$TSF" "PATH=$TB:$MIN" "STUB_BIOME=$S/biome1" STUB_BIOME_RC=1 STUB_TSC_RC=3 SD_CHANGED_FILES=src/a.ts bash -c '. "$1/lib/common.sh"; . "$1/stacks/typescript.sh"; sd_typescript_check_closure' _ "$SC"; }
adapter_ts
eq "typescript tool-free: adapter exit 2 with violation and failed tool" 2 "$RC"
has "typescript tool-free: adapter prints the violation" "$OUT" "src/a.ts:1 lint/style bad style"
eq "typescript tool-free: adapter stderr is one skipped line" "software-design: skipped tsc failed to run (exit 3; check its config)" "$ERR"
# B24: a tool that exits non-zero with no output is reported as failed to run (sd_ts_failed), not silent
adapter_ts_bare() { runin "$TSF" "PATH=$TB:$MIN" STUB_BIOME_RC=3 SD_CHANGED_FILES=src/a.ts bash -c '. "$1/lib/common.sh"; . "$1/stacks/typescript.sh"; sd_typescript_check_closure' _ "$SC"; }
adapter_ts_bare
eq "typescript tool-free B24: biome exit 3 with no output -> adapter exit 1" 1 "$RC"
eq "typescript tool-free B24: biome failure names the tool and exit" "biome failed to run (exit 3; check its config)" "$ERR"
eq "typescript tool-free B24: nothing on stdout" 0 "$OB"
runin "$TSF" "PATH=$TB:$MIN" STUB_BIOME_RC=3 bash "$GATE" --scope closure --stack typescript --harness git
eq "typescript tool-free B24: gate exit 1 under git, not a silent pass" 1 "$RC"
has "typescript tool-free B24: gate notice says biome failed to run" "$OUT" "software-design: skipped typescript: biome failed to run (exit 3; check its config)"
runin "$TSF" "PATH=$TB:$MIN" "STUB_BIOME=$S/biome1" STUB_BIOME_RC=1 STUB_TSC_RC=3 bash "$GATE" --scope closure --stack typescript --harness claude
eq "typescript tool-free: gate exit 2" 2 "$RC"
eq "typescript tool-free: gate notice precedes the violation, rerun last" "software-design: skipped typescript: tsc failed to run (exit 3; check its config)|src/a.ts:1 lint/style bad style|rerun: scripts/gate --scope closure --harness claude --stack typescript" "$(printf '%s\n' "$ERR" | tr '\n' '|' | sed 's/|$//')"

# --- typescript: real tools installed into a fixture (network: npm registry) -----------------
echo "# [typescript real adapter]"
TS_OK=0; TS_WHY=""; TS_NET=0
if [ "$SD_FAST" = 1 ]; then TS_WHY="(SD_FAST=1)"
elif ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then TS_WHY="node/npm absent"
elif [ -z "$TIMEOUT_BIN" ]; then TS_WHY="no timeout or gtimeout binary"
else
  TSR="$(mkrepo tsfx)"; mkdir -p "$TSR/src/domain" "$TSR/src/infrastructure"
  TT="$SKILL_DIR/assets/templates/typescript"
  cp "$TT/biome.json" "$TSR/biome.json"; cp "$TT/tsconfig.strict.json" "$TSR/tsconfig.json"; cp "$TT/.dependency-cruiser.cjs" "$TSR/"
  # biome's multi-line JSON form (2-space indent), so no `biome format --write` is needed
  printf '{\n  "name": "fx",\n  "version": "1.0.0",\n  "private": true,\n  "type": "module"\n}\n' >"$TSR/package.json"
  printf 'node_modules\n' >"$TSR/.gitignore"
  printf 'export const ID = 1;\n' >"$TSR/src/infrastructure/db.ts"; printf 'export const order = 2;\n' >"$TSR/src/domain/order.ts"
  # typescript 5: dependency-cruiser does not support 7
  if (cd "$TSR" && run_timeout 240 npm install --no-audit --no-fund --silent typescript@5 @biomejs/biome dependency-cruiser knip >"$S/npm.log" 2>&1); then
    (cd "$TSR" && git add -A && git commit -q -m fx)
    TS_OK=1
  else TS_WHY="npm install failed (offline?)"; TS_NET=1; fi
fi
if [ "$TS_OK" = 1 ]; then
  runin "$TSR" bash "$GATE" --scope closure --stack typescript --harness none
  eq "typescript real: clean fixture exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
  printf 'import { ID } from "../infrastructure/db";\nexport const order = ID;\n' >"$TSR/src/domain/order.ts"
  runin "$TSR" bash "$GATE" --scope closure --stack typescript --harness none
  eq "typescript real: domain -> infrastructure exit 2" 2 "$RC"
  has "typescript real: names the architecture rule" "$OUT" "src/domain/order.ts:1 domain-not-to-outer-layers"
  fp_ts() { runin "$TSR" bash -c '. "$1/lib/common.sh"; . "$1/stacks/typescript.sh"; sd_typescript_fingerprints' _ "$SC"; }
  fp_ts; A="$RC/$OUT"
  eq "typescript fingerprints (real): exit 0" 0 "$RC"; has "typescript fingerprints (real): depcruise line" "$OUT" "depcruise|domain-not-to-outer-layers|src/domain/order.ts|"
  fp_ts; eq "typescript fingerprints (real): stable across two runs" "$A" "$RC/$OUT"
  printf '// note\nimport { ID } from "../infrastructure/db";\nexport const order = ID;\n' >"$TSR/src/domain/order.ts"
  fp_ts; eq "typescript fingerprints (real): unchanged when a line shifts" "$A" "$RC/$OUT"
  # fingerprints and mutation through stubs of the tools' output (parse path), real adapter
  mutts() { runin "$TSR" "SD_CHANGED_FILES=src/domain/order.ts" "SD_STUB=$1" bash -c '. "$1/lib/common.sh"; . "$1/stacks/typescript.sh"; sd_typescript_mutation' _ "$SC"; }
  mv "$TSR/node_modules/.bin/stryker" "$TSR/node_modules/.bin/stryker.real" 2>/dev/null
  printf '#!/bin/sh\nif [ "$SD_STUB" = survive ]; then printf "[Survived] Replace x with y\\nsrc/domain/order.ts:3:5\\n"; fi\nexit 0\n' >"$TSR/node_modules/.bin/stryker"; chmod +x "$TSR/node_modules/.bin/stryker"
  mutts survive; eq "typescript mutation (stub stryker): surviving mutant -> exit 2" 2 "$RC"
  has "typescript mutation: surviving mutant line" "$OUT" "src/domain/order.ts:3 stryker-survived Replace x with y"
  mutts none; eq "typescript mutation (stub stryker): no survivors -> exit 0, silent" "0/0" "$RC/$OB"
  rm -f "$TSR/node_modules/.bin/stryker"
  mutts survive; eq "typescript mutation: tool missing -> infra exit 1" 1 "$RC"
  # 4-layer rules (dependency-cruiser) and naming (biome useNamingConvention) with the shipped templates
  printf 'export const order = 2;\n' >"$TSR/src/domain/order.ts"
  for l in domain application infrastructure interfaces; do mkdir -p "$TSR/src/$l"; printf 'export const v = 1;\n' >"$TSR/src/$l/index.ts"; done
  dc() { runin "$TSR" node_modules/.bin/depcruise src --config .dependency-cruiser.cjs; }
  dc; eq "typescript layers (depcruise): clean 4-layer tree exit 0" 0 "$RC"
  for pair in domain:application:domain-not-to-outer-layers domain:infrastructure:domain-not-to-outer-layers domain:interfaces:domain-not-to-outer-layers \
    application:infrastructure:application-not-to-adapters application:interfaces:application-not-to-adapters; do
    f="${pair%%:*}"; rest="${pair#*:}"; t="${rest%%:*}"; rule="${rest#*:}"
    printf 'import { v } from "../%s/index";\nexport const w = v;\n' "$t" >"$TSR/src/$f/u.ts"; dc
    eq "typescript layers (depcruise): $f -> $t is forbidden (exit 1)" 1 "$RC"
    has "typescript layers (depcruise): $f -> $t names $rule" "$OUT" "$rule"
    rm "$TSR/src/$f/u.ts"
  done
  for pair in application:domain infrastructure:domain infrastructure:application interfaces:domain interfaces:application interfaces:infrastructure infrastructure:interfaces; do
    f="${pair%%:*}"; t="${pair#*:}"
    printf 'import { v } from "../%s/index";\nexport const w = v;\n' "$t" >"$TSR/src/$f/u.ts"; dc
    eq "typescript layers (depcruise): $f -> $t is allowed (exit 0)" 0 "$RC"
    rm "$TSR/src/$f/u.ts"
  done
  bl() { runin "$TSR" node_modules/.bin/biome lint src; }
  bl; eq "typescript naming (biome): clean tree exit 0" 0 "$RC"
  printf 'const Bad_Name = 1;\nclass lowercase {}\nexport { Bad_Name, lowercase };\n' >"$TSR/src/interfaces/bad.ts"; bl
  eq "typescript naming (biome): Bad_Name and lowercase class exit 1" 1 "$RC"
  has "typescript naming (biome): const name flagged" "$OUT$ERR" "src/interfaces/bad.ts:1:7 lint/style/useNamingConvention"
  has "typescript naming (biome): class name flagged" "$OUT$ERR" "src/interfaces/bad.ts:2:7 lint/style/useNamingConvention"
  printf 'const goodName = 1;\nclass Lowercase {}\nexport { goodName, Lowercase };\n' >"$TSR/src/interfaces/bad.ts"; bl
  eq "typescript naming (biome): camelCase const and PascalCase class exit 0" 0 "$RC"
  rm "$TSR/src/interfaces/bad.ts"
else
  if [ "$TS_NET" = 1 ] && [ "$SD_STRICT_NETWORK" = 1 ]; then fail "typescript real adapter (clean, violation, fingerprints, mutation)" "$TS_WHY (SD_STRICT_NETWORK=1: see $(tail -3 "$S/npm.log" 2>/dev/null | tr '\n' ' '))"
  else skip "typescript real adapter (clean, violation, fingerprints, mutation)" "$TS_WHY"; fi
fi

# --- dotnet: real SDK, NuGet restore of xunit/NetArchTest, NetArchTest template ---------------
echo "# [dotnet real adapter]"
DN_OK=0; DN_WHY=""; DN_NET=0
if [ "$SD_FAST" = 1 ]; then DN_WHY="(SD_FAST=1)"
elif ! command -v dotnet >/dev/null 2>&1; then DN_WHY="dotnet absent"
elif [ -z "$TIMEOUT_BIN" ]; then DN_WHY="no timeout or gtimeout binary"
else
  DT="$SKILL_DIR/assets/templates/dotnet"
  DNR="$(mkrepo dnfx)"; mkdir -p "$DNR/src/Domain" "$DNR/src/Infrastructure" "$DNR/tests"
  cp "$DT/Directory.Build.props" "$DNR/"; cp -R "$DT/tests/Architecture.Tests" "$DNR/tests/"
  for p in Domain Infrastructure; do
    ref=""; [ "$p" = Domain ] && ref='<ItemGroup><ProjectReference Include="..\Infrastructure\Infrastructure.csproj" /></ItemGroup>'
    printf '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net8.0</TargetFramework></PropertyGroup>%s</Project>\n' "$ref" >"$DNR/src/$p/$p.csproj"
  done
  printf 'namespace Shop.Infrastructure;\npublic class Db { public int N => 1; }\n' >"$DNR/src/Infrastructure/Db.cs"
  printf 'namespace Shop.Domain;\npublic class Order { public int Id => 1; }\n' >"$DNR/src/Domain/Order.cs"
  printf 'bin/\nobj/\n' >"$DNR/.gitignore"
  (cd "$DNR" && git add -A && git commit -q -m fx)
  export DOTNET_ROLL_FORWARD=LatestMajor DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
  if (cd "$DNR/tests/Architecture.Tests" && run_timeout 180 dotnet restore >"$S/dn.log" 2>&1); then DN_OK=1; else DN_WHY="dotnet restore failed (NuGet offline?)"; DN_NET=1; fi
fi
if [ "$DN_OK" = 1 ]; then
  runin "$DNR" bash "$GATE" --scope closure --stack dotnet --harness none
  eq "dotnet real: clean fixture exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
  printf 'namespace Shop.Domain;\npublic class Order { public int Id => new Shop.Infrastructure.Db().N; }\n' >"$DNR/src/Domain/Order.cs"
  runin "$DNR" bash "$GATE" --scope closure --stack dotnet --harness none
  eq "dotnet real: domain -> infrastructure exit 2" 2 "$RC"
  if printf '%s\n' "$OUT" | grep -Eq '^src/Domain/Order\.cs:[0-9]+ arch\.domain-no-outer-layer Shop\.Domain\.Order'; then pass "dotnet real: file, line and architecture rule on one line"; else fail "dotnet real: file, line and architecture rule on one line" "$OUT"; fi
  fp_dn() { runin "$DNR" bash -c '. "$1/lib/common.sh"; . "$1/stacks/dotnet.sh"; sd_dotnet_fingerprints' _ "$SC"; }
  fp_dn; A="$RC/$OUT"
  eq "dotnet fingerprints (real): exit 0" 0 "$RC"
  has "dotnet fingerprints (real): arch line" "$OUT" "netarchtest|arch.domain-no-outer-layer|src/Domain/Order.cs|"
  fp_dn; eq "dotnet fingerprints (real): stable across two runs" "$A" "$RC/$OUT"
  printf '// note\nnamespace Shop.Domain;\npublic class Order { public int Id => new Shop.Infrastructure.Db().N; }\n' >"$DNR/src/Domain/Order.cs"
  fp_dn; eq "dotnet fingerprints (real): unchanged when a line shifts" "$A" "$RC/$OUT"
  # mutation: stub dotnet-stryker in front of PATH, real adapter
  DS="$S/dnstubs"; mkdir -p "$DS"
  printf '#!/bin/sh\necho "The final mutation score is ${SD_STUB_SCORE:-90.00} %%"\nexit 0\n' >"$DS/dotnet-stryker"; chmod +x "$DS/dotnet-stryker"
  mutdn() { runin "$DNR" "PATH=$DS:$PATH" "SD_CHANGED_FILES=src/Domain/Order.cs" "SD_STUB_SCORE=$1" bash -c '. "$1/lib/common.sh"; . "$1/stacks/dotnet.sh"; sd_dotnet_mutation' _ "$SC"; }
  mutdn 40.00; eq "dotnet mutation (stub stryker): low score -> exit 2" 2 "$RC"
  has "dotnet mutation: score line" "$OUT" "src/Domain/Order.cs:1 mutation.score"
  mutdn 90.00; eq "dotnet mutation (stub stryker): good score -> exit 0, silent" "0/0" "$RC/$OB"
  mutdn x; eq "dotnet mutation: non-numeric score is never clean (exit 2)" 2 "$RC"
  runin "$DNR" "PATH=$MIN:$(dirname "$(command -v dotnet)")" "SD_CHANGED_FILES=src/Domain/Order.cs" bash -c '. "$1/lib/common.sh"; . "$1/stacks/dotnet.sh"; sd_dotnet_mutation' _ "$SC"
  eq "dotnet mutation: stryker missing -> infra exit 1" 1 "$RC"
  # 4-layer rules (NetArchTest template) with unprefixed namespaces, and IDE1006 naming
  DL="$S/dnlay"; mkdir -p "$DL/tests" "$DL/src"
  cp "$DT/Directory.Build.props" "$DL/"; cp -R "$DT/tests/Architecture.Tests" "$DL/tests/"
  dn_proj() { # NAME REFS...
    local n="$1" refs="" r; shift
    for r in "$@"; do refs="$refs<ProjectReference Include=\"..\\$r\\$r.csproj\" />"; done
    mkdir -p "$DL/src/$n"
    printf '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net8.0</TargetFramework></PropertyGroup><ItemGroup>%s</ItemGroup></Project>\n' "$refs" >"$DL/src/$n/$n.csproj"
  }
  dn_proj Domain; dn_proj Application Domain; dn_proj Infrastructure Domain; dn_proj Api Application Infrastructure
  mkdir -p "$DL/src/Domain/Interfaces"
  printf 'namespace Domain;\npublic class Order { public int Id => 1; }\n' >"$DL/src/Domain/Order.cs"
  printf 'namespace Domain.Interfaces;\npublic interface IRepo { int Count(); }\n' >"$DL/src/Domain/Interfaces/IRepo.cs"
  printf 'namespace Application;\npublic class Svc { public Domain.Order O => new Domain.Order(); public Domain.Interfaces.IRepo? R { get; set; } }\n' >"$DL/src/Application/Svc.cs"
  printf 'namespace Infrastructure;\npublic class Db { public int N => 1; }\n' >"$DL/src/Infrastructure/Db.cs"
  printf 'namespace Api;\npublic class Host { public int N => new Infrastructure.Db().N; public Application.Svc S => new Application.Svc(); }\n' >"$DL/src/Api/Host.cs"
  arch() { runin "$DL/tests/Architecture.Tests" "$TIMEOUT_BIN" 300 dotnet test --filter Category=Architecture --nologo; }
  arch
  eq "dotnet layers (unprefixed namespaces): Api -> Infrastructure, Application -> Domain.Interfaces allowed (exit 0)" 0 "$RC"
  has "dotnet layers (unprefixed namespaces): both rules ran and passed" "$OUT" "Passed!"
  dn_proj Application Domain Infrastructure
  printf 'namespace Application;\npublic class Bad { public int N => new Infrastructure.Db().N; }\n' >"$DL/src/Application/Bad.cs"
  arch
  eq "dotnet layers: Application -> Infrastructure is forbidden (exit 1)" 1 "$RC"
  has "dotnet layers: names the application-no-adapter rule and the type" "$OUT" "ARCH|application-no-adapter|Application.Bad"
  rm "$DL/src/Application/Bad.cs"; dn_proj Application Domain
  arch; eq "dotnet layers: removing the dependency restores exit 0" 0 "$RC"
  NM="$S/dnnm"; mkdir -p "$NM"; cp "$DT/Directory.Build.props" "$DT/.editorconfig" "$NM/"
  printf '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net8.0</TargetFramework></PropertyGroup></Project>\n' >"$NM/Nm.csproj"
  printf 'namespace Nm;\npublic class Good { public void GoodMethod(int goodParam) { var goodLocal = goodParam; System.GC.KeepAlive(goodLocal); } }\n' >"$NM/Good.cs"
  runin "$NM" "$TIMEOUT_BIN" 300 dotnet build --nologo --no-incremental
  eq "dotnet naming (IDE1006): conforming names build" 0 "$RC"
  hasno "dotnet naming (IDE1006): no IDE1006 for conforming names" "$OUT" "IDE1006"
  printf 'namespace Nm;\npublic class Good { public void bad_method() { } }\n' >"$NM/Good.cs"
  runin "$NM" "$TIMEOUT_BIN" 300 dotnet build --nologo --no-incremental
  has "dotnet naming (IDE1006): bad_method reported as IDE1006" "$OUT" "Good.cs(2,"
  has "dotnet naming (IDE1006): the diagnostic id" "$OUT" "warning IDE1006"
else
  if [ "$DN_NET" = 1 ] && [ "$SD_STRICT_NETWORK" = 1 ]; then fail "dotnet real adapter (clean, violation, fingerprints, mutation)" "$DN_WHY (SD_STRICT_NETWORK=1)"
  else skip "dotnet real adapter (clean, violation, fingerprints, mutation)" "$DN_WHY"; fi
fi

echo "# [python mutation] (stub mutmut, real adapter)"
MB="$S/mutbin"; mkdir -p "$MB"
cat >"$MB/mutmut" <<'STUB'
#!/bin/sh
case "$1" in
  run) exit 0 ;;
  results) if [ "${SD_STUB:-}" = survive ]; then echo "    app.orders.x_f__mutmut_1: survived"; fi
           echo "    app.orders.x_g__mutmut_2: killed"; exit 0 ;;
esac
exit 0
STUB
chmod +x "$MB/mutmut"
R="$(mkrepo pymut)"; mkdir -p "$R/src/app"; echo "x = 1" >"$R/src/app/orders.py"
mutpy() { runin "$R" "PATH=$1" "SD_CHANGED_FILES=src/app/orders.py" "SD_STUB=$2" bash -c '. "$1/lib/common.sh"; . "$1/stacks/python.sh"; sd_python_mutation' _ "$SC"; }
mutpy "$MB:$MIN" survive
eq "python mutation (stub mutmut): surviving mutant -> exit 2" 2 "$RC"
eq "python mutation: surviving mutant line" "src/app/orders.py:1 mutmut surviving mutant app.orders.x_f__mutmut_1" "$OUT"
mutpy "$MB:$MIN" none; eq "python mutation (stub mutmut): no survivors -> exit 0, silent" "0/0" "$RC/$OB"
mutpy "$MIN" none; eq "python mutation: mutmut missing -> infra exit 1" 1 "$RC"

# ---------------------------------------------------------------------------------------------
echo "# [verified tables] and reference limits"
for st in python dotnet typescript; do
  n="$(awk '/^## Verified/{f=1;next} /^## /{f=0} f' "$SKILL_DIR/references/stacks/$st.md" | grep -c '^| ')"
  ge "verified table: $st >= 6 rows" "$n" 6
done
ge "hooks.md: >= 3 'checked 2026-12' facts (08a reworded one of four)" "$(grep -c 'checked 2026-12' "$SKILL_DIR/references/hooks.md")" 3
eq "hooks.md: no stale cursor.com checked line" 0 "$(grep -c 'checked 2026-12-16, cursor.com' "$SKILL_DIR/references/hooks.md")"
ge "hooks.md: documents cursor_version" "$(grep -c 'cursor_version' "$SKILL_DIR/references/hooks.md")" 1
ge "hooks.md: names cursor-hooks.strict.json" "$(grep -c 'cursor-hooks.strict.json' "$SKILL_DIR/references/hooks.md")" 1
le "invariants.md <= 120 lines" "$(wc -l <"$SKILL_DIR/references/invariants.md" | tr -d ' ')" 120
n="$(grep -cE '^[0-9]+\. ' "$SKILL_DIR/references/review-checklist.md")"
ge "review-checklist: >= 1 numbered item" "$n" 1
le "review-checklist: <= 10 numbered items" "$n" 10

# ---------------------------------------------------------------------------------------------
echo "# [install]"
fx() { # name -> vendored python fixture repo (skill copied inside)
  local d; d="$(mkrepo "$1")"
  : >"$d/requirements.txt"; echo "x = 1" >"$d/a.py"
  mkdir -p "$d/.agents/skills"; cp -R "$SKILL_DIR" "$d/.agents/skills/software-design"
  printf '%s' "$d"
}
snap() { (cd "$1" && find . -type f -not -path './.git/*' | LC_ALL=C sort | xargs cksum); }
R="$(fx in1)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
run bash "$IN" "$R"
eq "install fresh: exit 0" 0 "$RC"
for p in .claude/settings.json .cursor/hooks.json .github/hooks/software-design.json lefthook.yml pyproject.toml design/adr/0001-architecture.md; do
  has "install fresh: created $p" "$OUT" "created: $p"
done
has "install fresh: hook points at the vendored gate" "$(cat "$R/.claude/settings.json")" ".agents/skills/software-design/scripts/gate"
hasno "install fresh: no absolute fixture path in configs" "$(cat "$R/.claude/settings.json" "$R/.cursor/hooks.json" "$R/lefthook.yml")" "$R"
run bash "$IN" "$R"
eq "install idempotent: second run silent exit 0" "0/0/0" "$RC/$OB/$EB"
# B72: the first re-run refreshes design/profile.json (the created pyproject.toml is a new detect
# signal); after that the tree is a fixed point.
before="$(snap "$R")"
run bash "$IN" "$R"
eq "install idempotent: third run silent exit 0" "0/0/0" "$RC/$OB/$EB"
eq "install idempotent: tree unchanged" "$before" "$(snap "$R")"
R="$(fx in2)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
mkdir -p "$R/.claude"; echo '{"custom":true}' >"$R/.claude/settings.json"; c0="$(cksum <"$R/.claude/settings.json")"
run bash "$IN" "$R"
has "install existing: merge line" "$OUT" "merge: .claude/settings.json"
has "install existing: snippet printed" "$OUT" '"Stop"'
eq "install existing: file untouched" "$c0" "$(cksum <"$R/.claude/settings.json")"
R="$(fx in3)"; IN="$R/.agents/skills/software-design/scripts/install.sh"; run bash "$IN" --profile lean "$R"
R2="$(fx in4)"; IN2="$R2/.agents/skills/software-design/scripts/install.sh"; run bash "$IN2" --profile strict "$R2"
eq "install profiles: lean has no PostToolUse" 0 "$(grep -c PostToolUse "$R/.claude/settings.json")"
ge "install profiles: strict has PostToolUse" "$(grep -c PostToolUse "$R2/.claude/settings.json")" 1
R="$(fx in5)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
: >"$R/.lefthook.yml"
run bash "$IN" "$R"
[ -e "$R/lefthook.yml" ] && fail "install: existing .lefthook.yml -> no second lefthook.yml" || pass "install: existing .lefthook.yml -> no second lefthook.yml"
# B82: an existing lefthook.yaml (not .yml) gets the merge snippet and no second config
R="$(fx in5b)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
: >"$R/lefthook.yaml"
run bash "$IN" "$R"
has "install: existing lefthook.yaml -> merge line" "$OUT" "merge: lefthook.yaml"
[ -e "$R/lefthook.yml" ] && fail "install: existing lefthook.yaml -> no lefthook.yml created" || pass "install: existing lefthook.yaml -> no lefthook.yml created"
# (B82 unknown --hooks value exits 1 and writes nothing: covered by the [install validation] loop below)
# B72: design/profile.json is created when absent, never rewritten, merge: when it differs
R="$(fx in5c)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
run bash "$IN" "$R"
has "install profile: absent -> created: design/profile.json" "$OUT" "created: design/profile.json"
run bash "$IN" "$R"
hasno "install profile: identical on re-run -> no output for it" "$OUT$ERR" "design/profile.json"
printf '{"stacks":["python"],"edited":1}\n' >"$R/design/profile.json"; c0="$(cksum <"$R/design/profile.json")"
run bash "$IN" "$R"
has "install profile: differing -> merge: design/profile.json" "$OUT" "merge: design/profile.json"
eq "install profile: differing file left unchanged" "$c0" "$(cksum <"$R/design/profile.json")"
# B13: the comparison is byte-exact; a trailing blank line is a difference, not trimmed away
R="$(fx in5d)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
run bash "$IN" "$R"; run bash "$IN" "$R"
eq "install B13: exact profile.json -> silent (precondition)" "0/0/0" "$RC/$OB/$EB"
printf '\n' >>"$R/design/profile.json"; c0="$(cksum <"$R/design/profile.json")"
run bash "$IN" "$R"
has "install B13: profile.json plus a trailing blank line -> merge line" "$OUT" "merge: design/profile.json"
eq "install B13: the file with the blank line is left unchanged" "$c0" "$(cksum <"$R/design/profile.json")"
# B63a: the lefthook variant follows the existing config's format (never a YAML snippet for a TOML or JSON config)
R="$(fx in63t)"; IN="$R/.agents/skills/software-design/scripts/install.sh"; : >"$R/lefthook.toml"
run bash "$IN" "$R"
has "install B63a: existing lefthook.toml -> merge line" "$OUT" "merge: lefthook.toml"
has "install B63a: TOML snippet has a TOML table header" "$OUT" "[pre-push.commands.software-design]"
hasno "install B63a: no YAML snippet for a TOML config" "$OUT" "pre-push:"
[ -e "$R/lefthook.yml" ] && fail "install B63a: no lefthook.yml next to lefthook.toml" || pass "install B63a: no lefthook.yml next to lefthook.toml"
if command -v python3 >/dev/null 2>&1 && python3 -c 'import tomllib' >/dev/null 2>&1; then
  printf '%s\n' "$OUT" | awk '/^(created|merge): /{ f = ($0 == "merge: lefthook.toml"); next } f' >"$S/lt63.toml"
  if python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$S/lt63.toml" 2>"$S/lt63.err"; then pass "install B63a: rendered TOML snippet parses"; else fail "install B63a: rendered TOML snippet parses" "$(cat "$S/lt63.err")"; fi
else
  skip "install B63a: rendered TOML snippet parses" "python3 tomllib absent"
fi
R="$(fx in63j)"; IN="$R/.agents/skills/software-design/scripts/install.sh"; mkdir -p "$R/.config"; : >"$R/.config/lefthook.json"
run bash "$IN" "$R"
has "install B63a: existing .config/lefthook.json -> merge line" "$OUT" "merge: .config/lefthook.json"
has "install B63a: JSON snippet has a quoted pre-push key" "$OUT" '"pre-push": {'
hasno "install B63a: no YAML or TOML snippet for a JSON config" "$OUT" "[pre-push"
R="$(fx in63s)"; IN="$R/.agents/skills/software-design/scripts/install.sh"; : >"$R/lefthook.toml"
run bash "$IN" --profile strict "$R"
has "install B63a: strict profile -> strict TOML variant (pre-commit table)" "$OUT" "[pre-commit.commands.software-design]"
R="$(fx in63l)"; IN="$R/.agents/skills/software-design/scripts/install.sh"; : >"$R/lefthook.toml"
run bash "$IN" --profile lean "$R"
hasno "install B63a: lean profile -> no pre-commit table" "$OUT" "[pre-commit.commands.software-design]"
# B63b: an empty element in --stack is refused, not silently dropped
R="$(fx in63b)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
b0="$(cd "$R" && git status --porcelain --untracked-files=all)"
for a in "," "python," ",python" "python,,dotnet"; do
  run bash "$IN" --stack "$a" "$R"
  eq "install B63b: --stack [$a] exit 1" 1 "$RC"
  has "install B63b: --stack [$a] says bad stack" "$ERR" "bad stack"
done
eq "install B63b: nothing written" "$b0" "$(cd "$R" && git status --porcelain --untracked-files=all)"
# B63c: two roots are an error, not last-one-wins
run bash "$IN" "$R" "$S"
eq "install B63c: two roots exit 1" 1 "$RC"
has "install B63c: two roots message" "$ERR" "more than one root"
eq "install B63c: two roots wrote nothing" "$b0" "$(cd "$R" && git status --porcelain --untracked-files=all)"
run "$BASH_BIN" "$SC/detect.sh" "$R" "$S"
eq "detect B63c: two roots exit 1" 1 "$RC"
has "detect B63c: two roots message" "$ERR" "more than one root"
# B59: rendered stack workflows carry the gate path, scope, harness, stack and current action pins
for st in python typescript dotnet; do
  R="$(fx in59-$st)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
  run bash "$IN" --stack "$st" "$R"
  wf="$(cat "$R/.github/workflows/software-design-$st.yml" 2>/dev/null)"
  has "install B59: $st workflow runs the rendered gate" "$wf" "bash \".agents/skills/software-design/scripts/gate\" --scope full --harness git --stack $st"
  hasno "install B59: $st workflow has no {{GATE}} placeholder" "$wf" "{{GATE}}"
  has "install B59: $st workflow pins checkout@v7" "$wf" "actions/checkout@v7"
  case "$st" in python) pin="actions/setup-python@v6" ;; typescript) pin="actions/setup-node@v7" ;; dotnet) pin="actions/setup-dotnet@v6" ;; esac
  has "install B59: $st workflow pins $pin" "$wf" "$pin"
done
R="$(fx in6)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
b0="$(cd "$R" && git status --porcelain --untracked-files=all)"
for a in "--hooks claude,bogus" "--hooks" "--profile" "--profile max" "--stack ruby" "--stack" "--nope"; do
  # shellcheck disable=SC2086
  run bash "$IN" $a "$R"
  eq "install validation [$a]: exit 1, one stderr line" "1/1" "$RC/$(errlines)"
done
eq "install validation: nothing written" "$b0" "$(cd "$R" && git status --porcelain --untracked-files=all)"
[ -e "$R/design/profile.json" ] && fail "install validation: no profile.json" || pass "install validation: no profile.json"
R="$(mkrepo in7)"; : >"$R/requirements.txt"; echo "x = 1" >"$R/a.py"
run bash "$SC/install.sh" "$R"
eq "install portability: skill outside root refused" 1 "$RC"
has "install portability: vendor hint" "$ERR" "vendor it first"
eq "install portability: one stderr line" 1 "$(errlines)"
run bash "$SC/install.sh" --allow-absolute "$R"
eq "install portability: --allow-absolute exit 0" 0 "$RC"
has "install portability: warning" "$ERR" "not portable"
run bash "$SC/install.sh" --dry-run "$S/nope-root"
eq "install: missing root exit 1" 1 "$RC"

# ---------------------------------------------------------------------------------------------
echo "# [postmortem]"
R="$(mkrepo pm)"; mkdir -p "$R/tests"; echo "def test_x(): pass" >"$R/tests/test_x.py"; echo "# agents" >"$R/AGENTS.md"
ln -s AGENTS.md "$R/link.py"
runin "$R" bash "$SC/postmortem.sh" x --artifact AGENTS.md
eq "postmortem: prose-only artifact refused exit 2" 2 "$RC"
runin "$R" bash "$SC/postmortem.sh" x --artifact link.py
eq "postmortem: symlink to prose refused" 2 "$RC"
runin "$R" bash "$SC/postmortem.sh" x
eq "postmortem: missing artifact refused" 2 "$RC"
runin "$R" bash "$SC/postmortem.sh" x --artifact tests/test_missing.py
eq "postmortem: nonexistent artifact refused" 2 "$RC"
runin "$R" bash "$SC/postmortem.sh" '../bad' --artifact tests/test_x.py
eq "postmortem: bad slug refused" 2 "$RC"
runin "$R" bash "$SC/postmortem.sh" x --artifact tests/test_x.py --layer 9
eq "postmortem: bad layer refused" 2 "$RC"
runin "$R" bash "$SC/postmortem.sh" x --artifact tests/test_x.py --layer 3
eq "postmortem: valid fix accepted" 0 "$RC"
eq "postmortem: prints the written path" "$R/design/replay/x.yaml" "$OUT"
has "postmortem: yaml records the artifact path" "$(cat "$R/design/replay/x.yaml")" "tests/test_x.py"
runin "$R" bash "$SC/postmortem.sh" x --artifact tests/test_x.py
eq "postmortem: existing slug refused" 2 "$RC"

# ---------------------------------------------------------------------------------------------
echo "# [content guard]"
TREE="$S/tree"
fresh() { rm -rf "$TREE"; mkdir -p "$TREE/skills"; cp -R "$SKILL_DIR" "$TREE/skills/software-design"; }
fresh
run bash "$GUARD" "$TREE"
eq "content guard: true negative on a clean copy" "0/0" "$RC/$EB"
tp() { # name -> run guard on the mutated copy, expect exit 1 and a software-design error
  run bash "$GUARD" "$TREE"
  eq "content guard TP: $1 exit 1" 1 "$RC"
  has "content guard TP: $1 message" "$ERR" "error: software-design:"
}
fresh; rm "$TREE/skills/software-design/references/hooks.md"; tp "missing references/hooks.md"
fresh; echo "print(1)" >"$TREE/skills/software-design/scripts/x.py"; tp "python source under scripts/"
fresh; echo "console.log(1)" >"$TREE/skills/software-design/scripts/x.js"; tp "node source under scripts/"
fresh; i=0; while [ $i -lt 200 ]; do echo "filler line $i" >>"$TREE/skills/software-design/SKILL.md"; i=$((i + 1)); done; tp "SKILL.md over 150 lines"
fresh; sed -i.bak -e 's/^\(##* *\)Do not/\1Avoid/' "$TREE/skills/software-design/SKILL.md"; rm -f "$TREE/skills/software-design/SKILL.md.bak"; tp "SKILL.md without a Do not section"
fresh; chmod -x "$TREE/skills/software-design/scripts/gate"; tp "gate not executable"
fresh; echo "# nested" >"$TREE/skills/software-design/assets/templates/SKILL.md"; tp "nested SKILL.md under assets/"
fresh; sed -i.bak 's/^## Verified/## Checked/' "$TREE/skills/software-design/references/stacks/python.md"; rm -f "$TREE/skills/software-design/references/stacks/python.md.bak"; tp "python.md without ## Verified"
fresh; rm "$TREE/skills/software-design/scripts/stacks/dotnet.sh"; tp "missing dotnet adapter"
fresh; echo 'sd_zig_applies() { return 1; }' >"$TREE/skills/software-design/scripts/stacks/zig.sh"; tp "stack script without a reference (B80)"
fresh; echo "module.exports = {};" >"$TREE/skills/software-design/scripts/x.cjs"; tp "scripts/*.cjs file (B80)"
fresh; run bash "$GUARD" "$TREE"
eq "content guard: true negative again after the TPs" "0/0" "$RC/$EB"

# ---------------------------------------------------------------------------------------------
echo "# [layout]"
# layout.sh check on fixture repos built from core utilities and git only (SD_FAST-safe).
LC() { local d="$1"; shift; runin "$d" bash "$SC/layout.sh" check "$@"; }
PYL='layer python domain src/app/domain
layer python application src/app/application
layer python infrastructure src/app/infrastructure
layer python interfaces src/app/interfaces
source python py
naming python file snake_case
naming python dir snake_case
tests python tests/
'
lpy() { # NAME [layout text] -> clean python layout fixture (a layout line number is its line in PYL)
  local d l; d="$(mkrepo "$1")"; mkdir -p "$d/design"; printf '%s' "${2:-$PYL}" >"$d/design/layout.txt"
  for l in domain application infrastructure interfaces; do mkfiles "$d" "src/app/$l/entity.py"; done
  mkfiles "$d" src/app/__init__.py src/app/main.py tests/test_entity.py tests/entity_test.py scripts/Tool.py
  printf '%s' "$d"
}
L="$(lpy lay-clean)"; LC "$L"
eq "layout: clean fixture -> exit 0, zero bytes" "0/0/0" "$RC/$OB/$EB"
# layout/missing-layer (full and closure only), line number of the layer directive
L="$(lpy lay-ml)"; rm -rf "$L/src/app/infrastructure"; LC "$L"
eq "layout missing-layer: exit 2" 2 "$RC"
eq "layout missing-layer: exact line (directive line 3)" "design/layout.txt:3 layout/missing-layer python infrastructure src/app/infrastructure" "$OUT"
LC "$L" --scope closure; eq "layout missing-layer: closure scope reports it" 2 "$RC"
LC "$L" --scope file src/app/domain/entity.py
eq "layout missing-layer: file scope skips it (exit 0, silent)" "0/0/0" "$RC/$OB/$EB"
# layout/misplaced and its true negatives (ancestor dir, source root dir, outside the root, test file)
L="$(lpy lay-mp)"; mkfiles "$L" src/app/stray/helper.py; LC "$L"
eq "layout misplaced: exit 2" 2 "$RC"
eq "layout misplaced: exact line" "src/app/stray/helper.py:1 layout/misplaced python source file outside every python layer" "$OUT"
L="$(lpy lay-mp2)"; mkfiles "$L" src/app/domain_events/x.py; LC "$L"
eq "layout misplaced: layer dir matches per path component (domain_events)" "src/app/domain_events/x.py:1 layout/misplaced python source file outside every python layer" "$OUT"
L="$(lpy lay-mp3)"; mkfiles "$L" src/app/domain/inner/deep.py src/app/tests_helper_ok.py; LC "$L"
eq "layout misplaced TN: nested file under a layer, root-dir file, ancestor file (main.py, __init__.py) and file outside the root (scripts/Tool.py)" "0/0/0" "$RC/$OB/$EB"
L="$(lpy lay-mp4)"; mkfiles "$L" src/app/stray/helper.py; printf 'exclude src/app/stray/\n' >>"$L/design/layout.txt"; LC "$L"
eq "layout exclude: an excluded dir is never misplaced" "0/0/0" "$RC/$OB/$EB"
# source root from several contexts: longest common parent is src/
ML='layer python domain src/orders/domain
layer python domain src/billing/domain
naming python file snake_case
'
L="$(mkrepo lay-ctx)"; mkdir -p "$L/design"; printf '%s' "$ML" >"$L/design/layout.txt"
mkfiles "$L" src/orders/domain/a.py src/billing/domain/b.py src/orders/__init__.py src/main.py src/other/x.py
LC "$L"
eq "layout source root: several contexts -> root src/, only the stray dir is misplaced" "src/other/x.py:1 layout/misplaced python source file outside every python layer" "$OUT"
# layers at the repository root: misplaced checks nothing, naming still applies inside layer dirs
RL='layer python domain domain
layer python application application
naming python file snake_case
'
L="$(mkrepo lay-rootl)"; mkdir -p "$L/design"; printf '%s' "$RL" >"$L/design/layout.txt"
mkfiles "$L" domain/ok_name.py domain/BadName.py application/x.py tools/Stray.py loose.py
LC "$L"
eq "layout root layers: no misplaced; naming still flags a bad name inside a layer; files outside layers are never checked" "domain/BadName.py:1 layout/naming python file BadName is not snake_case" "$OUT"
# layout/naming for files and dirs, with true negatives
L="$(lpy lay-nf)"; mkfiles "$L" src/app/domain/BadName.py; LC "$L"
eq "layout naming file: exact line" "src/app/domain/BadName.py:1 layout/naming python file BadName is not snake_case" "$OUT"
L="$(lpy lay-nd)"; mkfiles "$L" src/app/domain/Bad_Dir/x.py; LC "$L"
eq "layout naming dir: exact line" "src/app/domain/Bad_Dir/x.py:1 layout/naming python dir Bad_Dir is not snake_case" "$OUT"
L="$(lpy lay-nok)"; mkfiles "$L" src/app/domain/good_dir/good_name.py src/app/domain/utils.py src/app/domain/_compat.py src/app/domain/__init__.py src/app/domain/2024.py src/app/domain/__pycache__/x.py src/app/domain/v2/a1.py; LC "$L"
eq "layout naming TN: snake names, single word, leading underscore, dunder, digits-only, digit suffix" "0/0/0" "$RC/$OB/$EB"
L="$(lpy lay-nbad)"; mkfiles "$L" src/app/domain/_Bad.py src/app/domain/with-dash.py src/app/domain/a__b.py; LC "$L"
eq "layout naming: leading underscore is stripped only for the match; dash and double underscore inside a name fail" "src/app/domain/_Bad.py:1 layout/naming python file _Bad is not snake_case
src/app/domain/a__b.py:1 layout/naming python file a__b is not snake_case
src/app/domain/with-dash.py:1 layout/naming python file with-dash is not snake_case" "$OUT"
# each style accepts a conforming and rejects a non-conforming name (files and dirs in one fixture per style)
style_case() { # STYLE LEAF "good names" "bad names"
  local st="$1" leaf="$2" good="$3" bad="$4" d n exp="" ld=domain la=application
  [ "$st" = PascalCase ] && { ld=Domain; la=Application; } # layer dir names are checked too
  d="$(mkrepo "lay-st-$st")"; mkdir -p "$d/design"
  printf 'layer python domain src/app/%s\nlayer python application src/app/%s\nnaming python file %s\nnaming python dir %s\n' "$ld" "$la" "$st" "$st" >"$d/design/layout.txt"
  mkfiles "$d" "src/app/$la/$leaf.py"
  for n in $good; do mkfiles "$d" "src/app/$ld/$n.py" "src/app/$ld/$n/$leaf.py"; done
  for n in $bad; do
    mkfiles "$d" "src/app/$ld/$n.py" "src/app/$ld/$n/$leaf.py"
    exp="$exp
src/app/$ld/$n.py:1 layout/naming python file $n is not $st
src/app/$ld/$n/$leaf.py:1 layout/naming python dir $n is not $st"
  done
  exp="$(printf '%s\n' "$exp" | grep . | LC_ALL=C sort)"
  LC "$d"
  eq "layout naming $st: conforming ($good) accepted, non-conforming ($bad) rejected, file and dir" "$exp" "$OUT"
}
style_case snake_case x "user_account utils order2" "UserAccount orderItem user-account"
style_case kebab-case x "user-account utils" "user_account UserAccount orderItem"
style_case camelCase x "userAccount utils" "OrderItem user_account user-account"
style_case PascalCase X "UserAccount Utils" "orderItem user_account"
# .NET dotted names and the test-location rule per stack
NL='layer dotnet domain src/App.Domain
layer dotnet application src/App.Application
layer dotnet infrastructure src/App.Infrastructure
layer dotnet interfaces src/App.Api
source dotnet cs
naming dotnet file PascalCase
naming dotnet dir PascalCase
tests dotnet tests/*.Tests/
'
L="$(mkrepo lay-dn)"; mkdir -p "$L/design"; printf '%s' "$NL" >"$L/design/layout.txt"
mkfiles "$L" src/App.Domain/Order.cs src/App.Domain/Order.Service.cs src/App.Application/Svc.cs src/App.Infrastructure/Db.cs src/App.Api/Program.cs tests/App.Tests/OrderTests.cs
LC "$L"
eq "layout dotnet TN: dotted dirs checked per segment, Order.Service.cs checks Order, tests outside the source root" "0/0/0" "$RC/$OB/$EB"
mkfiles "$L" src/App.Domain/invoice.cs src/App.Domain/Sub.dir/Y.cs src/App.Api/Web.api/Z.cs tests/Integ/App.Tests/X.cs; LC "$L"
eq "layout dotnet: file, dotted dir segment and test-location lines" "src/App.Api/Web.api/Z.cs:1 layout/naming dotnet dir api is not PascalCase
src/App.Domain/Sub.dir/Y.cs:1 layout/naming dotnet dir dir is not PascalCase
src/App.Domain/invoice.cs:1 layout/naming dotnet file invoice is not PascalCase
tests/Integ/App.Tests/X.cs:1 layout/test-location dotnet test file outside the declared test locations" "$OUT"
# layout/test-location: python, typescript; clean and triggering
L="$(lpy lay-tl)"; mkfiles "$L" src/app/domain/test_y.py src/app/domain/z_test.py; LC "$L"
eq "layout test-location python: test_*.py and *_test.py outside tests/" "src/app/domain/test_y.py:1 layout/test-location python test file outside the declared test locations
src/app/domain/z_test.py:1 layout/test-location python test file outside the declared test locations" "$OUT"
TL='layer typescript domain src/domain
layer typescript application src/application
naming typescript file kebab-case
tests typescript **/__tests__/
'
L="$(mkrepo lay-ts)"; mkdir -p "$L/design"; printf '%s' "$TL" >"$L/design/layout.txt"
mkfiles "$L" src/domain/a-b.ts src/domain/__tests__/a-b.test.ts src/domain/user.service.ts src/application/c.ts; LC "$L"
eq "layout test-location typescript TN: tests under __tests__, dotted user.service.ts checks user" "0/0/0" "$RC/$OB/$EB"
mkfiles "$L" src/domain/a.spec.tsx src/application/b.test.ts; LC "$L"
eq "layout test-location typescript: *.spec.tsx and *.test.ts outside __tests__" "src/application/b.test.ts:1 layout/test-location typescript test file outside the declared test locations
src/domain/a.spec.tsx:1 layout/test-location typescript test file outside the declared test locations" "$OUT"
# configuration errors and absent file
L="$(lpy lay-bad)"; printf 'layer python bogus src/app/domain\n' >"$L/design/layout.txt"; LC "$L"
eq "layout malformed (unknown layer): exit 1, no stdout" "1/0" "$RC/$OB"
has "layout malformed (unknown layer): stderr names layout.txt:<n>:" "$ERR" "layout.txt:1: unknown layer bogus"
ci=0
for case_ in "frob python x|2|unknown directive frob" "naming python file Snake|2|unknown naming style Snake" "naming python path snake_case|2|naming kind must be file or dir" "tests python|2|malformed tests line" "exclude|2|malformed exclude line" "layer python domain|2|malformed layer line"; do
  ci=$((ci + 1)); L="$(lpy "lay-bad2-$ci")"; printf '# header\n%s\n' "${case_%%|*}" >"$L/design/layout.txt"; LC "$L"
  want="${case_#*|}"; ln="${want%%|*}"; why="${want#*|}"
  eq "layout malformed ($why): exit 1, empty stdout" "1/0" "$RC/$OB"
  has "layout malformed ($why): stderr layout.txt:$ln:" "$ERR" "layout.txt:$ln: $why"
done
L="$(lpy lay-abs)"; mkfiles "$L" src/app/stray/q.py; rm -f "$L/design/layout.txt"; LC "$L"
eq "layout absent layout.txt: exit 0, silent, even with a stray file" "0/0/0" "$RC/$OB/$EB"
LC "$L" --scope bogus; eq "layout absent layout.txt: usage errors still exit 1 for a bad scope" 1 "$RC"
run bash "$SC/layout.sh" frob; eq "layout: unknown subcommand exits 1" 1 "$RC"
# --stack filters to the named stacks' directives; no matching directive means nothing to check
L="$(lpy lay-stk)"; mkfiles "$L" src/app/stray/q.py
LC "$L" --stack typescript; eq "layout --stack with no directive for it: exit 0, silent" "0/0/0" "$RC/$OB/$EB"
LC "$L" --stack python; eq "layout --stack python: the violation is reported" 2 "$RC"
# default excludes at any depth (nested), with a control showing the files are violations without them
DX='layer dotnet domain src/App.Domain
layer dotnet application src/App.Application
layer dotnet infrastructure src/App.Infrastructure
layer dotnet interfaces src/App.Api
layer typescript domain web/domain
layer typescript application web/application
naming dotnet file PascalCase
naming dotnet dir PascalCase
naming typescript file kebab-case
'
EXCL='exclude **/node_modules/
exclude **/bin/
exclude **/obj/
exclude **/.venv/
exclude **/dist/
exclude **/migrations/
exclude **/Migrations/
exclude *.config.*
exclude conftest.py
exclude setup.py
exclude *.d.ts
'
nx_fx() { # NAME with-excludes(0|1)
  local d; d="$(mkrepo "$1")"; mkdir -p "$d/design"; printf '%s' "$DX" >"$d/design/layout.txt"
  [ "$2" = 1 ] && printf '%s' "$EXCL" >>"$d/design/layout.txt"
  mkfiles "$d" src/App.Domain/Order.cs src/App.Application/Svc.cs src/App.Infrastructure/Db.cs src/App.Api/Program.cs web/domain/a.ts web/application/b.ts \
    src/App.Api/obj/x.cs web/node_modules/a/b.ts src/App.Infrastructure/Migrations/20240101_Initial.cs web/app.config.ts web/dist/out.ts
  printf '%s' "$d"
}
L="$(nx_fx lay-nx0 0)"; LC "$L"
eq "layout nested exclude control: without the exclude lines every generated path is a violation" 2 "$RC"
has "layout nested exclude control: obj/x.cs flagged" "$OUT" "src/App.Api/obj/x.cs:1 layout/naming dotnet file x is not PascalCase"
has "layout nested exclude control: node_modules/a/b.ts flagged" "$OUT" "web/node_modules/a/b.ts:1 layout/misplaced typescript source file outside every typescript layer"
has "layout nested exclude control: Migrations file flagged" "$OUT" "src/App.Infrastructure/Migrations/20240101_Initial.cs:1 layout/naming dotnet"
L="$(nx_fx lay-nx1 1)"; LC "$L"
eq "layout nested exclude: obj/, node_modules/, Migrations/, *.config.*, dist/ produce no violation with the default excludes" "0/0/0" "$RC/$OB/$EB"
# fingerprints: one layout| line per violation, stable when nothing changes
L="$(lpy lay-fp)"; mkfiles "$L" src/app/stray/b.py; runin "$L" bash "$SC/layout.sh" fingerprints
eq "layout fingerprints: one normalized line per violation" "layout|layout/misplaced|src/app/stray/b.py|python source file outside every python layer" "$OUT"
# no temp-dir leftovers (TMPDIR points at a scratch dir)
LT="$S/layout-tmp"; mkdir -p "$LT"
L="$(lpy lay-tmp)"; mkfiles "$L" src/app/stray/b.py
runin "$L" "TMPDIR=$LT" bash "$SC/layout.sh" check; runin "$L" "TMPDIR=$LT" bash "$SC/layout.sh" fingerprints
runin "$L" "TMPDIR=$LT" bash "$SC/layout.sh" detect .
printf 'frob\n' >"$L/design/layout.txt"; runin "$L" "TMPDIR=$LT" bash "$SC/layout.sh" check
eq "layout: no temp-dir leftovers after check, fingerprints, detect and a malformed-config exit" 0 "$(ls -A "$LT" | wc -l | tr -d ' ')"

# ---------------------------------------------------------------------------------------------
echo "# [layout detect]"
LD() { run bash "$SC/layout.sh" detect "$1"; }
dl() { printf '%s\n' "$OUT" | grep -E "^($1) " || true; } # directive lines of the last detect output
pyfx() { # NAME files...: python repo
  local d; d="$(mkrepo "$1")"; : >"$d/pyproject.toml"; shift; mkfiles "$d" "$@"; printf '%s' "$d"
}
SNK="src/app/domain/order_item.py src/app/domain/line_total.py src/app/domain/tax_rule.py src/app/domain/pay_method.py"
# layers: existing dirs are detected, the others are suggested next to them
d="$(pyfx ld-py1 $SNK src/app/domain/user_account.py src/app/application/use_case.py tests/test_a.py)"; LD "$d"
eq "layout detect python layers: existing dirs detected, missing ones suggested beside them" "layer python domain src/app/domain  # detected
layer python application src/app/application  # detected
layer python infrastructure src/app/infrastructure  # suggested
layer python interfaces src/app/interfaces  # suggested" "$(dl layer)"
eq "layout detect python tests: existing tests/ pattern detected" "tests python tests/  # detected" "$(dl tests)"
eq "layout detect python naming: 5 of 5 snake_case files is >= 80% of >= 5 -> detected" "naming python file snake_case  # detected" "$(dl naming | grep ' file ')"
eq "layout detect python naming dir: no dirs below the layer -> suggested standard" "naming python dir snake_case  # suggested" "$(dl naming | grep ' dir ')"
A="$OUT"; LD "$d"; eq "layout detect: deterministic (two runs, identical output)" "$A" "$OUT"
d="$(pyfx ld-py2 $SNK src/app/domain/UserAccount.py)"; LD "$d"
eq "layout detect naming boundary: 4 of 5 = exactly 80% -> detected" "naming python file snake_case  # detected" "$(dl naming | grep ' file ')"
d="$(pyfx ld-py3 src/app/domain/order_item.py src/app/domain/line_total.py src/app/domain/tax_rule.py src/app/domain/UserAccount.py src/app/domain/PayMethod.py)"; LD "$d"
eq "layout detect naming fallback: 3 of 5 = 60% -> standard suggested" "naming python file snake_case  # suggested" "$(dl naming | grep ' file ')"
d="$(pyfx ld-py4 src/app/domain/order_item.py src/app/domain/line_total.py src/app/domain/tax_rule.py src/app/domain/pay_method.py)"; LD "$d"
eq "layout detect naming fallback: only 4 classified files (< 5) -> suggested" "naming python file snake_case  # suggested" "$(dl naming | grep ' file ')"
d="$(pyfx ld-py5 src/app/domain/a_b/x_y.py src/app/domain/c_d/x_y.py src/app/domain/e_f/x_y.py src/app/domain/g_h/x_y.py src/app/domain/i_j/x_y.py)"; LD "$d"
eq "layout detect naming dir: 5 snake_case dirs -> detected" "naming python dir snake_case  # detected" "$(dl naming | grep ' dir ')"
d="$(pyfx ld-py6 a.py)"; LD "$d"
eq "layout detect python with nothing yet: every directive is the standard, suggested" "layer python domain app/domain  # suggested
layer python application app/application  # suggested
layer python infrastructure app/infrastructure  # suggested
layer python interfaces app/interfaces  # suggested" "$(dl layer)"
eq "layout detect python tests: no test files -> standard tests/ suggested" "tests python tests/  # suggested" "$(dl tests)"
d="$(pyfx ld-py7 src/app/domain/a_b.py src/app/domain/test_a.py src/app/domain/c_test.py)"; LD "$d"
eq "layout detect python tests: colocated test files -> both globs detected" "tests python test_*.py  # detected
tests python *_test.py  # detected" "$(dl tests)"
# typescript
tsfx() { local d; d="$(mkrepo "$1")"; echo '{}' >"$d/package.json"; echo '{}' >"$d/tsconfig.json"; shift; mkfiles "$d" "$@"; printf '%s' "$d"; }
d="$(tsfx ld-ts1 src/domain/user-account.ts src/domain/order-item.ts src/domain/line-total.ts src/domain/tax-rule.ts src/domain/pay-method.ts src/application/use-case.ts src/domain/__tests__/user-account.test.ts)"; LD "$d"
eq "layout detect typescript layers: detected for existing dirs, suggested for the rest" "layer typescript domain src/domain  # detected
layer typescript application src/application  # detected
layer typescript infrastructure src/infrastructure  # suggested
layer typescript interfaces src/interfaces  # suggested" "$(dl layer)"
eq "layout detect typescript naming: kebab-case detected (5 files)" "naming typescript file kebab-case  # detected" "$(dl naming | grep ' file ')"
eq "layout detect typescript tests: existing __tests__ pattern detected" "tests typescript **/__tests__/  # detected" "$(dl tests)"
d="$(tsfx ld-ts2 a.ts)"; LD "$d"
eq "layout detect typescript with nothing yet: layers, naming and tests are the suggested standard" "layer typescript domain src/domain  # suggested
layer typescript application src/application  # suggested
layer typescript infrastructure src/infrastructure  # suggested
layer typescript interfaces src/interfaces  # suggested
naming typescript file kebab-case  # suggested
naming typescript dir kebab-case  # suggested
tests typescript *.test.ts  # suggested
tests typescript *.test.tsx  # suggested" "$(dl 'layer|naming|tests')"
d="$(tsfx ld-ts3 src/domain/a.ts src/domain/a.test.ts src/domain/b.spec.ts)"; LD "$d"
eq "layout detect typescript tests: colocated .test and .spec files detected" "tests typescript *.test.ts  # detected
tests typescript *.test.tsx  # detected
tests typescript *.spec.ts  # detected
tests typescript *.spec.tsx  # detected" "$(dl tests)"
# dotnet: names come from the .sln, else from the directory name
dnfx() { local d; d="$1"; mkdir -p "$d"; (cd "$d" && git init -q .); shift; mkfiles "$d" "$@"; printf '%s' "$d"; }
d="$(dnfx "$S/ld-dn1" Shop.sln src/Shop.Domain/Shop.Domain.csproj src/Shop.Domain/Order.cs src/Shop.Domain/Item.cs src/Shop.Application/Shop.Application.csproj src/Shop.Application/Svc.cs src/Shop.Infrastructure/Shop.Infrastructure.csproj src/Shop.Infrastructure/Db.cs src/Shop.Api/Shop.Api.csproj src/Shop.Api/Program.cs tests/Shop.Tests/Shop.Tests.csproj tests/Shop.Tests/OrderTests.cs)"; LD "$d"
eq "layout detect dotnet layers: from the csproj names, detected" "layer dotnet domain src/Shop.Domain  # detected
layer dotnet application src/Shop.Application  # detected
layer dotnet infrastructure src/Shop.Infrastructure  # detected
layer dotnet interfaces src/Shop.Api  # detected" "$(dl layer)"
eq "layout detect dotnet tests: tests/*.Tests/ detected" "tests dotnet tests/*.Tests/  # detected" "$(dl tests)"
eq "layout detect dotnet naming: PascalCase file detected (5 files)" "naming dotnet file PascalCase  # detected" "$(dl naming | grep ' file ')"
d="$(dnfx "$S/ld-dn2" Shop.sln App.csproj Program.cs)"; LD "$d"
eq "layout detect dotnet suggested names come from Shop.sln" "layer dotnet domain src/Shop.Domain  # suggested
layer dotnet application src/Shop.Application  # suggested
layer dotnet infrastructure src/Shop.Infrastructure  # suggested
layer dotnet interfaces src/Shop.Api  # suggested" "$(dl layer)"
eq "layout detect dotnet tests: no test projects -> standard suggested" "tests dotnet tests/*.Tests/  # suggested" "$(dl tests)"
d="$(dnfx "$S/ld-dn3/my-app" App.csproj Program.cs)"; LD "$d"
eq "layout detect dotnet suggested names without a sln come from the dir (my-app -> MyApp)" "layer dotnet domain src/MyApp.Domain  # suggested
layer dotnet application src/MyApp.Application  # suggested
layer dotnet infrastructure src/MyApp.Infrastructure  # suggested
layer dotnet interfaces src/MyApp.Api  # suggested" "$(dl layer)"
d="$(dnfx "$S/ld-dn4" Shop.sln Zeta.slnx App.csproj Program.cs)"; LD "$d"
has "layout detect dotnet: with both .sln and .slnx the first by name wins (Shop)" "$OUT" "layer dotnet domain src/Shop.Domain  # suggested"
# detect output is a valid layout the unit accepts
d="$(pyfx ld-py8 $SNK src/app/domain/user_account.py src/app/application/use_case.py src/app/infrastructure/db_repo.py src/app/interfaces/web_api.py tests/test_a.py)"
LD "$d"; mkdir -p "$d/design"; printf '%s\n' "$OUT" >"$d/design/layout.txt"; LC "$d"
eq "layout detect: its own proposal checks clean on the repository it came from" "0/0/0" "$RC/$OB/$EB"
LD "$S/does-not-exist"; eq "layout detect: missing root exits 1" 1 "$RC"

# ---------------------------------------------------------------------------------------------
echo "# [layout wiring]"
wfx() { # NAME -> committed repo with a layout (no manifest, so only the layout unit has work) and one violation b.py
  local d; d="$(lpy "$1")"; mkfiles "$d" src/app/stray/b.py
  (cd "$d" && git add -A && git commit -q -m fx)
  printf '%s' "$d"
}
W="$(wfx wr1)"; mv "$W/design/layout.txt" "$S/wr1.layout"
runin "$W" bash "$GATE" --scope full --harness none
eq "layout wiring: gate without layout.txt runs no layout unit (exit 0, silent)" "0/0/0" "$RC/$OB/$EB"
mv "$S/wr1.layout" "$W/design/layout.txt"
runin "$W" bash "$GATE" --scope full --harness none
eq "layout wiring: gate with layout.txt reports the violation, exit 2" 2 "$RC"
has "layout wiring: gate violation line" "$OUT" "src/app/stray/b.py:1 layout/misplaced python source file outside every python layer"
runin "$W" bash "$GATE" --scope file --harness none src/app/stray/b.py
eq "layout wiring: gate runs the unit in file scope too" 2 "$RC"
runin "$W" bash "$GATE" --scope file --harness none src/app/domain/entity.py
eq "layout wiring: file scope on a clean file -> exit 0, silent" "0/0/0" "$RC/$OB/$EB"
# baseline: only new violations fail afterwards
runin "$W" bash "$SC/baseline.sh"
eq "layout wiring baseline: default run records the layout pseudo-stack, exit 0" 0 "$RC"
BL="$W/design/baseline"
eq "layout wiring baseline: fingerprint file" "layout|layout/misplaced|src/app/stray/b.py|python source file outside every python layer" "$(cat "$BL/layout-layout.txt")"
eq "layout wiring baseline: counts line" "layout-layout 1" "$(cat "$BL/counts.txt")"
[ -f "$BL/layout.baselined" ] && pass "layout wiring baseline: .baselined marker" || fail "layout wiring baseline: .baselined marker"
runin "$W" bash "$GATE" --scope full --harness none
eq "layout wiring baseline: the baselined violation no longer fails (exit 0, silent)" "0/0/0" "$RC/$OB/$EB"
mkfiles "$W" src/app/stray/c.py
runin "$W" bash "$GATE" --scope full --harness none
eq "layout wiring baseline: a new violation fails" 2 "$RC"
has "layout wiring baseline: the new violation is reported" "$OUT" "src/app/stray/c.py:1 layout/misplaced python source file outside every python layer"
hasno "layout wiring baseline: the baselined one stays hidden" "$OUT" "src/app/stray/b.py:1"
rm "$W/src/app/stray/c.py"
# ratchet lowers, never raises
mkfiles "$W" src/app/stray/e.py
runin "$W" bash "$SC/baseline.sh" --force
eq "layout wiring ratchet: two baselined" "layout-layout 2" "$(cat "$BL/counts.txt")"
rm "$W/src/app/stray/e.py"
runin "$W" bash "$SC/ratchet.sh"
eq "layout wiring ratchet: fewer violations -> exit 0, silent" "0/0/0" "$RC/$OB/$EB"
eq "layout wiring ratchet: counts lowered 2 -> 1" "layout-layout 1" "$(cat "$BL/counts.txt")"
eq "layout wiring ratchet: baseline file lowered" "layout|layout/misplaced|src/app/stray/b.py|python source file outside every python layer" "$(cat "$BL/layout-layout.txt")"
rm "$W/src/app/stray/b.py"
(cd "$W" && git add -A && git commit -q -m fixb) # #38-4: uncommitted paths keep their baseline lines
runin "$W" bash "$SC/ratchet.sh"
eq "layout wiring ratchet: all fixed -> counts 0" "layout-layout 0" "$(cat "$BL/counts.txt")"
mkfiles "$W" src/app/stray/d.py
runin "$W" bash "$SC/ratchet.sh"
eq "layout wiring ratchet: the count is never raised, re-adding is a violation (exit 2)" 2 "$RC"
has "layout wiring ratchet: count rose line" "$OUT" "design/baseline/counts.txt:0 ratchet/count layout-layout 0→1"
eq "layout wiring ratchet: counts file untouched by the failure" "layout-layout 0" "$(cat "$BL/counts.txt")"
# layout.txt deleted: baseline files and counts stay byte-identical
W="$(wfx wr2)"; runin "$W" bash "$SC/baseline.sh"; BL="$W/design/baseline"
cksum "$BL"/* >"$S/wr2.before"; rm "$W/design/layout.txt"
runin "$W" bash "$SC/ratchet.sh"
eq "layout wiring ratchet: layout.txt deleted -> exit 0, silent" "0/0/0" "$RC/$OB/$EB"
cksum "$BL"/* >"$S/wr2.after"
eq "layout wiring ratchet: layout.txt deleted -> baseline and counts byte-identical" "$(cat "$S/wr2.before")" "$(cat "$S/wr2.after")"
eq "layout wiring ratchet: layout.txt deleted -> layout-layout count kept" "layout-layout 1" "$(cat "$BL/counts.txt")"
runin "$W" bash "$GATE" --scope full --harness none
eq "layout wiring gate: layout.txt deleted -> no layout unit (exit 0, silent)" "0/0/0" "$RC/$OB/$EB"
# --stack reaches the layout unit only when given explicitly (stub python adapter, no real tools)
CPW="$S/skillcopy-w"; cp -R "$SKILL_DIR" "$CPW"; mkstub "$CPW" python 0 ""
d="$(mkrepo wr3)"; : >"$d/pyproject.toml"; mkdir -p "$d/design"
printf 'layer typescript domain src/domain\nlayer typescript application src/application\nnaming typescript file kebab-case\n' >"$d/design/layout.txt"
mkfiles "$d" src/domain/BadName.ts src/application/ok.ts
runin "$d" bash "$CPW/scripts/gate" --scope full --harness none
eq "layout wiring --stack: detected stacks are not passed to layout.sh (typescript directives still checked)" 2 "$RC"
has "layout wiring --stack: violation of the undetected stack reported" "$OUT" "src/domain/BadName.ts:1 layout/naming typescript file BadName is not kebab-case"
runin "$d" bash "$CPW/scripts/gate" --scope full --harness none --stack python
eq "layout wiring --stack: an explicit --stack python reaches layout.sh (typescript directives filtered out, exit 0, silent)" "0/0/0" "$RC/$OB/$EB"
# detect --write and install create layout.txt when absent, never overwrite
d="$(mkrepo wr4)"; : >"$d/pyproject.toml"; mkfiles "$d" src/app/domain/order_item.py
run bash "$SC/detect.sh" --write "$d"
eq "layout wiring detect --write: exit 0" 0 "$RC"
case "$OUT" in '{"stacks":'*'}') pass "layout wiring detect --write: stdout is the JSON profile only" ;; *) fail "layout wiring detect --write: stdout is the JSON profile only" "$OUT" ;; esac
eq "layout wiring detect --write: stdout is one line" 1 "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')"
has "layout wiring detect --write: stderr announces the file" "$ERR" "wrote: design/layout.txt"
has "layout wiring detect --write: layout.txt holds the proposal" "$(cat "$d/design/layout.txt")" "layer python domain src/app/domain  # detected"
printf 'layer python domain mine/d\n' >"$d/design/layout.txt"; c0="$(cksum <"$d/design/layout.txt")"
run bash "$SC/detect.sh" --write "$d"
eq "layout wiring detect --write: an existing layout.txt is byte-identical afterwards" "$c0" "$(cksum <"$d/design/layout.txt")"
hasno "layout wiring detect --write: no wrote: notice for an existing file" "$ERR" "wrote: design/layout.txt"
run bash "$SC/detect.sh" "$d"; hasno "layout wiring detect without --write: writes nothing and says nothing about layout" "$ERR" "layout.txt"
R="$(fx in-layout)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
run bash "$IN" --dry-run "$R"; has "layout wiring install --dry-run: would create layout.txt" "$OUT" "would create: design/layout.txt"
[ ! -e "$R/design/layout.txt" ] && pass "layout wiring install --dry-run: nothing written" || fail "layout wiring install --dry-run: nothing written"
run bash "$IN" "$R"
has "layout wiring install: reports creating layout.txt" "$OUT" "created: design/layout.txt"
[ -s "$R/design/layout.txt" ] && pass "layout wiring install: layout.txt created and non-empty" || fail "layout wiring install: layout.txt created and non-empty"
R="$(fx in-layout2)"; IN="$R/.agents/skills/software-design/scripts/install.sh"
mkdir -p "$R/design"; printf '# mine\nlayer python domain keep/domain\n' >"$R/design/layout.txt"; c0="$(cksum <"$R/design/layout.txt")"
run bash "$IN" "$R"
eq "layout wiring install: an existing layout.txt is byte-identical afterwards" "$c0" "$(cksum <"$R/design/layout.txt")"
hasno "layout wiring install: nothing reported for the existing layout.txt" "$OUT" "design/layout.txt"
# the content guard requires layout.sh
fresh; run bash "$GUARD" "$TREE"; eq "layout wiring guard: true negative with layout.sh present" "0/0" "$RC/$EB"
fresh; rm "$TREE/skills/software-design/scripts/layout.sh"; run bash "$GUARD" "$TREE"
eq "layout wiring guard: missing layout.sh exit 1" 1 "$RC"
has "layout wiring guard: names layout.sh" "$ERR" "missing required path: skills/software-design/scripts/layout.sh"
fresh; chmod -x "$TREE/skills/software-design/scripts/layout.sh"; run bash "$GUARD" "$TREE"
eq "layout wiring guard: layout.sh without the x bit exit 1" 1 "$RC"

# ---------------------------------------------------------------------------------------------
# Issue #38. A generated `typescript` stub adapter drives ratchet and gate without any tool:
# $FP = fingerprints it prints, $SKIP_LINE = its stderr, $FP_RC = its fingerprints exit code,
# $MARK = argv log of its fix step, $OUT_LINES = violation lines of its checks.
C38="$S/skillcopy-38"; cp -R "$SKILL_DIR" "$C38"
cat >"$C38/scripts/stacks/typescript.sh" <<'STUB'
sd_typescript_applies() { return 0; }
sd_typescript_fix() { echo "$*" >>"$MARK"; }
sd_typescript_check_file() { cat "$OUT_LINES" 2>/dev/null; [ ! -s "$OUT_LINES" ] || return 2; }
sd_typescript_check_closure() { sd_typescript_check_file; }
sd_typescript_check_full() { sd_typescript_check_file; }
sd_typescript_fingerprints() { cat "$FP" 2>/dev/null; [ -z "${SKIP_LINE:-}" ] || echo "$SKIP_LINE" >&2; return "${FP_RC:-0}"; }
STUB
S38="$C38/scripts"
export MARK="$S/38.mark" OUT_LINES="$S/38.lines" FP="$S/38.fp"
: >"$OUT_LINES"; : >"$FP"
r38() { local d; d="$(mkrepo "$1")"; mkdir -p "$d/design/baseline"; printf '%s' "$d"; }
ci38() { (cd "$1" && git add -A && git commit -q -m c); }
sums38() { (cd "$1" && cksum design/baseline/*); }
SKIPPED_KNIP='software-design: skipped-tool knip: not found'
two_tools() { # NAME -> committed repo with a knip and a tsc baseline
  local d; d="$(r38 "$1")"
  printf 'knip|knip-exports|x.ts|a\n' >"$d/design/baseline/typescript-knip.txt"
  printf 'tsc|T1|a.ts|m\ntsc|T2|b.ts|m\n' >"$d/design/baseline/typescript-tsc.txt"
  printf 'typescript-knip 1\ntypescript-tsc 2\n' >"$d/design/baseline/counts.txt"
  ci38 "$d"; printf '%s' "$d"
}

echo "# [ratchet skipped tool] (#38-1)"
# pre-fix: a skipped tool produced no fingerprints, so its baseline file was emptied and its count set to 0
d="$(two_tools r38-tool)"; echo 'tsc|T2|b.ts|m' >"$FP"; k0="$(cksum <"$d/design/baseline/typescript-knip.txt")"
runin "$d" "SKIP_LINE=$SKIPPED_KNIP" bash "$S38/ratchet.sh"
eq "ratchet skipped tool: exit 0" 0 "$RC"
eq "ratchet skipped tool: skipped stem file byte-identical" "$k0" "$(cksum <"$d/design/baseline/typescript-knip.txt")"
eq "ratchet skipped tool: skipped counts line kept, other stem lowered" "typescript-knip 1|typescript-tsc 1" "$(tr '\n' '|' <"$d/design/baseline/counts.txt" | sed 's/|$//')"
eq "ratchet skipped tool: other stem file lowered" "tsc|T2|b.ts|m" "$(cat "$d/design/baseline/typescript-tsc.txt")"

echo "# [ratchet skipped stack] (#38-1)"
# pre-fix: SD_SKIPPED_STACKS was ignored and the stack's baseline was lowered to the empty output
d="$(two_tools r38-stack)"; : >"$FP"; before="$(sums38 "$d")"
runin "$d" SD_SKIPPED_STACKS=typescript bash "$S38/ratchet.sh"
eq "ratchet skipped stack: SD_SKIPPED_STACKS exit 1" 1 "$RC"
eq "ratchet skipped stack: reason line" "software-design: skipped ratchet: typescript: adapter skipped in this run" "$ERR"
eq "ratchet skipped stack: SD_SKIPPED_STACKS baseline byte-identical" "$before" "$(sums38 "$d")"
runin "$d" FP_RC=1 bash "$S38/ratchet.sh"
eq "ratchet skipped stack: fingerprints exit 1 -> ratchet exit 1" 1 "$RC"
eq "ratchet skipped stack: fingerprints exit 1 -> baseline byte-identical" "$before" "$(sums38 "$d")"

echo "# [typescript no node] (#38-1 #38-2) (real adapter, node removed from PATH)"
# pre-fix: the message was "node not found (install Node.js)" and the full-scope ratchet emptied the baseline
d="$(r38 r38-nonode)"; mkdir -p "$d/src" "$S/38-emptyhome"
echo '{}' >"$d/package.json"; echo '{}' >"$d/tsconfig.json"; echo 'export const a = 1;' >"$d/src/a.ts"
echo 'tsc|TS2322|src/a.ts|x' >"$d/design/baseline/typescript-tsc.txt"; echo 'typescript-tsc 1' >"$d/design/baseline/counts.txt"
ci38 "$d"; before="$(sums38 "$d")"
runin "$d" -i "HOME=$S/38-emptyhome" "TMPDIR=$S" "PATH=$MIN" bash "$GATE" --scope full --stack typescript --harness git
eq "typescript no node: exit 1 under git" 1 "$RC"
has "typescript no node: message names the hook environment" "$OUT" "node not found in the hook environment"
eq "typescript no node: baseline unchanged" "$before" "$(sums38 "$d")"

echo "# [node probe] (#38-2)"
# pre-fix: there was no probe, node from nvm was never found by a hook
mkdir -p "$S/38-nvmbin" "$S/38-nvmhome/.nvm"
printf '#!/bin/sh\nexit 0\n' >"$S/38-nvmbin/node"; chmod +x "$S/38-nvmbin/node"
echo "PATH=\"$S/38-nvmbin:\$PATH\"" >"$S/38-nvmhome/.nvm/nvm.sh"
run env -i "HOME=$S/38-nvmhome" "PATH=$MIN" bash -c 'set -u; . "$1/stacks/typescript.sh"; sd_ts_node_probe && command -v node' _ "$SC"
eq "node probe: exit 0 with nvm under HOME" 0 "$RC"
eq "node probe: node resolves to the nvm install" "$S/38-nvmbin/node" "$OUT"

echo "# [full no fix] (#38-3)"
# pre-fix: full scope ran the adapter's fix step, and `gate --format` was an unknown flag
d="$(mkrepo r38-fmt)"; echo 'x = 1' >"$d/a.py"; echo y >"$d/x"
for a in .agents/skills/x .claude .cursor .github/skills/x; do mkdir -p "$d/$a"; echo 'y = 1' >"$d/$a/y.py"; done
ci38 "$d"; echo u >"$d/new.txt"
rm -f "$MARK"; runin "$d" bash "$S38/gate" --scope full --harness none --stack typescript
eq "full no fix: full scope exit 0" 0 "$RC"
[ ! -e "$MARK" ] && pass "full no fix: fix marker absent in full scope" || fail "full no fix: fix marker absent in full scope" "$(cat "$MARK")"
runin "$d" bash "$S38/gate" --scope file --stack typescript x
[ -s "$MARK" ] && pass "full no fix: fix marker present in file scope" || fail "full no fix: fix marker present in file scope"
rm -f "$MARK"; runin "$d" bash "$S38/gate" --format --stack typescript
eq "full no fix: --format exit 0" 0 "$RC"
eq "full no fix: --format reports the stack" "software-design: formatted typescript" "$OUT"
argv="$(cat "$MARK" 2>/dev/null)"
[ -n "$argv" ] && pass "full no fix: --format fix argv non-empty" || fail "full no fix: --format fix argv non-empty"
has "full no fix: --format argv holds the tracked .py file" " $argv " " a.py "
for a in .agents/ .claude/ .cursor/ .github/skills/; do hasno "full no fix: --format argv has no $a path" "$argv" "$a"; done

echo "# [ratchet uncommitted keep] (#38-4)"
# pre-fix: a fix not yet committed (e.g. made by the gate's own fix step) lowered the baseline
d="$(r38 r38-keep)"; echo bad >"$d/a.ts"
echo 'tsc|T1|a.ts|m' >"$d/design/baseline/typescript-tsc.txt"; echo 'typescript-tsc 1' >"$d/design/baseline/counts.txt"
ci38 "$d"; : >"$FP"; echo good >"$d/a.ts"; before="$(sums38 "$d")"
runin "$d" bash "$S38/ratchet.sh"
eq "ratchet uncommitted keep: exit 0" 0 "$RC"
eq "ratchet uncommitted keep: baseline and counts byte-identical" "$before" "$(sums38 "$d")"
ci38 "$d"; runin "$d" bash "$S38/ratchet.sh"
eq "ratchet uncommitted keep: lowered once committed" "0/typescript-tsc 0" "$(wc -l <"$d/design/baseline/typescript-tsc.txt" | tr -d ' ')/$(cat "$d/design/baseline/counts.txt")"

echo "# [knip order] (#38-5)"
# pre-fix: names kept knip's own order, so a reordered report looked like a new violation
kn() { printf 'x.ts:1 knip-exports c, a, b\n' | (. "$SC/lib/common.sh"; sd_fingerprint_normalize "$1"); }
eq "knip order: normalize sorts names (tool knip)" "knip|knip-exports|x.ts|a, b, c" "$(kn knip)"
eq "knip order: sorting keys on the rule prefix (tool k)" "k|knip-exports|x.ts|a, b, c" "$(kn k)"
d="$(r38 r38-knip)"; : >"$d/x.ts"
echo 'knip|knip-exports|x.ts|b, a' >"$d/design/baseline/typescript-knip.txt"; echo 'typescript-knip 1' >"$d/design/baseline/counts.txt"
ci38 "$d"; echo 'knip|knip-exports|x.ts|a, b' >"$FP"
runin "$d" bash "$S38/ratchet.sh"
eq "knip order: unsorted legacy baseline is not reported new by ratchet" "0/0/0" "$RC/$OB/$EB"
echo 'x.ts:1 knip-exports b, a' >"$OUT_LINES"
for form in 'a, b' 'b, a'; do
  echo "knip|knip-exports|x.ts|$form" >"$d/design/baseline/typescript-knip.txt"; ci38 "$d" >/dev/null 2>&1
  runin "$d" bash "$S38/gate" --scope full --harness none --stack typescript
  eq "knip order: gate filter drops the unsorted line against baseline '$form'" "0/0/0" "$RC/$OB/$EB"
done
: >"$OUT_LINES"; : >"$FP"
unset MARK OUT_LINES FP

stub38() { mkdir -p "$(dirname "$1")"; printf '#!/bin/sh\n%s\n' "$2" >"$1"; chmod +x "$1"; }
NB="$S/38-nodebin"; stub38 "$NB/node" 'exit 0'

echo "# [ts test blame] (#38-6) (PATH stub vitest output)"
# pre-fix: the first changed path (here a skill template) was blamed for every test failure
R="$S/38-blame"; tpl=.agents/skills/software-design/assets/templates/typescript/.dependency-cruiser.cjs
mkdir -p "$R/api/src"; mkfiles "$R" "$tpl" api/src/x.ts api/src/x.test.ts
echo '{}' >"$R/package.json"; echo '{}' >"$R/tsconfig.json"; stub38 "$R/node_modules/.bin/vitest" 'exit 0'
tl() { stub38 "$NB/npx" "$1"; runin "$R" "PATH=$NB:$MIN" "SD_CHANGED_FILES=$tpl
api/src/x.ts" bash -c '. "$1/stacks/typescript.sh"; sd_ts_tests_lines' _ "$SC"; }
tl 'printf " FAIL  api/src/x.test.ts > a > b\n"; exit 1'
eq "ts test blame: the failing test file is blamed" "api/src/x.test.ts:1 tests FAIL  api/src/x.test.ts > a > b" "$OUT"
tl 'echo "Error: boom"; exit 1'
eq "ts test blame: no file in the output -> first changed source, not the skill template" "api/src/x.ts:1 tests Error: boom" "$OUT"

echo "# [ts monorepo roots] (#38-7) (PATH stub runner)"
# pre-fix: only the repo root was gated; nested packages got no tsc or depcruise
R="$S/38-mono"; mkdir -p "$R/api/src" "$R/pkg-no-ts" "$R/design" "$R/node_modules/x"
for p in . api node_modules/x; do echo '{}' >"$R/$p/package.json"; echo '{}' >"$R/$p/tsconfig.json"; done
echo '{}' >"$R/pkg-no-ts/package.json"; echo 'export const x = 1;' >"$R/api/src/x.ts"; echo 'module.exports = {}' >"$R/.dependency-cruiser.cjs"
roots38() { runin "$R" bash -c '. "$1/stacks/typescript.sh"; sd_ts_roots' _ "$SC"; printf '%s' "$OUT" | tr '\n' ' '; }
eq "ts monorepo roots: root and nested package listed" ". api" "$(roots38)"
printf 'ts-root-exclude api/ # c\n' >"$R/design/layout.txt"
eq "ts monorepo roots: ts-root-exclude removes a root" "." "$(roots38)"
printf 'ts-root-exclude api\nts-root pkg-no-ts\n' >"$R/design/layout.txt"
eq "ts monorepo roots: ts-root adds a root" ". pkg-no-ts" "$(roots38)"
runin "$R" bash "$SC/layout.sh" check
eq "ts monorepo roots: layout check accepts the directives" "0/0/0" "$RC/$OB/$EB"
rm "$R/design/layout.txt"
for t in tsc depcruise biome; do stub38 "$R/node_modules/.bin/$t" 'exit 0'; done
LOG="$S/38-mono.log"
stub38 "$NB/npx" 'echo "$PWD :: $*" >>'"$LOG"'
case "$2" in
  tsc) case "$PWD/ $*" in
         */api/\ *) echo "src/x.ts(1,1): error TS2322: x"; exit 2 ;;
         *"-p api/tsconfig.json"*) echo "api/src/x.ts(1,1): error TS2322: x"; exit 2 ;;
       esac ;;
  depcruise) case "$PWD" in */api) echo "  error r1: src/x.ts → src/x.ts"; exit 1 ;; *) echo "no dependency violations found" ;; esac ;;
esac
exit 0'
closure38() { : >"$LOG"; runin "$1" "PATH=$NB:$MIN" SD_CHANGED_FILES=api/src/x.ts bash -c '. "$1/stacks/typescript.sh"; sd_typescript_check_closure' _ "$SC"; }
closure38 "$R"
eq "ts monorepo roots: closure exit 2" 2 "$RC"
eq "ts monorepo roots: repo-relative lines for the nested root" "api/src/x.ts:1 TS2322 x|api/src/x.ts:1 r1 api/src/x.ts → api/src/x.ts" "$(printf '%s\n' "$OUT" | tr '\n' '|' | sed 's/|$//')"
has "ts monorepo roots: tsc ran for the nested root" "$(cat "$LOG")" "$R :: --no-install tsc --noEmit -p api/tsconfig.json"
has "ts monorepo roots: depcruise ran inside the nested root" "$(cat "$LOG")" "$R/api :: --no-install depcruise src -c $R/.dependency-cruiser.cjs"
# tsc installed only in the package: it runs inside api/ and its paths get the prefix exactly once
R2="$S/38-mono2"; mkdir -p "$R2/api/src"; echo '{}' >"$R2/package.json"
echo '{}' >"$R2/api/package.json"; echo '{}' >"$R2/api/tsconfig.json"; echo 'export const x = 1;' >"$R2/api/src/x.ts"
stub38 "$R2/node_modules/.bin/biome" 'exit 0'; stub38 "$R2/api/node_modules/.bin/tsc" 'exit 0'
closure38 "$R2"
eq "ts monorepo roots: run inside the package -> exactly api/src/x.ts" "api/src/x.ts:1 TS2322 x" "$OUT"
has "ts monorepo roots: tsc ran with the package as cwd" "$(cat "$LOG")" "$R2/api :: --no-install tsc --noEmit -p tsconfig.json"
hasno "ts monorepo roots: no doubled prefix" "$OUT" "api/api/"

echo "# [python skip contract] (#38-1) (ruff off PATH)"
# pre-fix: a missing ruff printed no skipped-tool line and ratchet emptied python-ruff.txt
d="$(r38 r38-py)"; echo '[project]' >"$d/pyproject.toml"; echo 'x=1' >"$d/a.py"
echo 'ruff|F401|a.py|os unused' >"$d/design/baseline/python-ruff.txt"; echo 'python-ruff 1' >"$d/design/baseline/counts.txt"
ci38 "$d"; before="$(sums38 "$d")"
PYB="$S/38-pybin"; for t in python3 pyright vulture; do stub38 "$PYB/$t" 'exit 0'; done
runin "$d" "PATH=$PYB:$MIN" bash -c '. "$1/lib/common.sh"; . "$1/stacks/python.sh"; sd_python_fingerprints' _ "$SC"
has "python skip contract: skipped-tool ruff line" "$ERR" "software-design: skipped-tool ruff:"
runin "$d" "PATH=$PYB:$MIN" bash "$SC/ratchet.sh"
eq "python skip contract: ratchet exit 0" 0 "$RC"
eq "python skip contract: python-ruff.txt and counts byte-identical" "$before" "$(sums38 "$d")"

echo "# [templates minors] (#38 minors)"
# pre-fix: biome rewrote names, linted .agents/, depcruise set extensionAlias, workflows had no permissions
TPL="$SKILL_DIR/assets/templates"; bj="$(cat "$TPL/typescript/biome.json")"
has "templates minors: biome useNamingConvention fix none" "$bj" '"useNamingConvention": { "level": "error", "fix": "none" }'
has "templates minors: biome excludes .agents" "$bj" '"!!**/.agents"'
hasno "templates minors: no extensionAlias in the depcruise template" "$(cat "$TPL/typescript/.dependency-cruiser.cjs")" "extensionAlias"
for st in dotnet python typescript; do
  eq "templates minors: $st workflow has top-level permissions" "permissions:|  contents: read" "$(grep -A1 '^permissions:' "$TPL/$st/.github/workflows/software-design-$st.yml" | tr '\n' '|' | sed 's/|$//')"
done

# ---------------------------------------------------------------------------------------------
echo "# [replay runner] (B66 B79)"
# a copy of the runner with only the two python tasks (they need ruff, pyright ...); the other bundled
# tasks need no tool and would always run
RP="$S/rpcopy"; mkdir -p "$RP/tasks"
cp "$HERE/replay/run.sh" "$RP/run.sh"; cp "$HERE/replay/tasks/python-ratchet-new-violation.yaml" "$HERE/replay/tasks/python-domain-imports-infra.yaml" "$RP/tasks/"
# all tasks skipped (PATH without ruff, node, dotnet) -> exit 1 and a clear line, never a green 0/0
run env PATH="$MIN" SD_GATE="$GATE" "$BASH_BIN" "$RP/run.sh"
eq "replay runner: all tasks skipped exits 1" 1 "$RC"
has "replay runner: all-skipped line" "$OUT" "replay: no task ran"
# a gate dir without baseline.sh: the setup failure is a SETUP line, exit 1, no wc noise on stderr
if [ "$SD_FAST" = 1 ]; then
  skip "replay runner: setup error" "(SD_FAST=1)"
elif command -v ruff >/dev/null 2>&1 && command -v pyright >/dev/null 2>&1 && command -v lint-imports >/dev/null 2>&1 && command -v vulture >/dev/null 2>&1; then
  rm -f "$RP/tasks/python-domain-imports-infra.yaml"; mkdir -p "$RP/gate"
  cp -R "$SC"/. "$RP/gate/"; rm -f "$RP/gate/baseline.sh"
  run env SD_GATE="$RP/gate/gate" "$BASH_BIN" "$RP/run.sh"
  eq "replay runner: missing baseline.sh -> exit 1" 1 "$RC"
  has "replay runner: SETUP line" "$OUT" "SETUP python-ratchet-new-violation:"
  hasno "replay runner: no wc error on stderr" "$ERR" "wc:"
else
  skip "replay runner: setup error" "ruff, pyright, lint-imports or vulture absent"
fi

echo "# [replay] (last case)"
if [ "$SD_FAST" = 1 ]; then
  skip "replay" "(SD_FAST=1)"
else
  run env SD_GATE="$GATE" bash "$HERE/replay/run.sh"
  printf '%s\n' "$OUT" | sed 's/^/  | /'
  eq "replay: exit 0" 0 "$RC"
  case "$OUT" in *"replay: "*" caught, 0 false blocks, "*) pass "replay: summary shows 0 false blocks" ;; *) fail "replay: summary shows 0 false blocks" ;; esac
  # after B19 the replay classifier still reads gate exits correctly: every defect caught, no setup errors
  cm="$(printf '%s\n' "$OUT" | sed -n 's/^replay: \([0-9]*\)\/\([0-9]*\) caught.*/\1 \2/p')"
  case "$cm" in
    [0-9]*" "[0-9]*) set -- $cm; eq "replay: every replay caught (caught == total, total > 0)" "$2/yes" "$1/$([ "$2" -gt 0 ] && echo yes || echo no)" ;;
    *) fail "replay: every replay caught (caught == total, total > 0)" "no 'N/M caught' summary" ;;
  esac
  hasno "replay: no setup errors" "$OUT" "SETUP "
  n="$(printf '%s\n' "$OUT" | grep -c '^SKIP ')"
  [ "$n" -gt 0 ] && skip "replay: $n task(s) skipped" "stack tools absent (CI installs them)"
fi

print_summary
[ "$FAIL" -eq 0 ]
