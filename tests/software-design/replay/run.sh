#!/usr/bin/env bash
# Deterministic replay eval for the software-design gates. No LLM, no network.
# For each task: build a throwaway git fixture from inline file content, apply the "defect" patch
# and the "control" patch to separate copies, run the declared gate, and check
#   defect  -> exit 2 and the expected rule id in the output   (catch)
#   control -> exit 0 and zero bytes                            (no false block)
# Env: SD_GATE          gate to test (default: this repo's skills/software-design/scripts/gate)
#      REPLAY_TASKS_DIR extra directory whose *.yaml tasks run in addition to the bundled tasks/
# Summary: `replay: <catch>/<total> caught, <fb> false blocks, <skip> skipped`; exit 1 on a miss or false block.
# Task format: see README.md. Bash 3.2-compatible, POSIX tools only.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
SD_GATE="${SD_GATE:-$ROOT/skills/software-design/scripts/gate}"
case "$SD_GATE" in /*) ;; *) SD_GATE="$(pwd)/$SD_GATE" ;; esac
SD_SCRIPTS="$(dirname "$SD_GATE")"
export SD_SCRIPTS

if [ ! -f "$SD_GATE" ]; then echo "replay: gate not found: $SD_GATE" >&2; exit 1; fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/sd-replay.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT

CATCH=0 TOTAL=0 FB=0 SKIP=0

val() { # file key -> scalar value (top level or under expect:)
  sed -n "s/^ \{0,2\}$2:[ ]*//p" "$1" | head -n 1 | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'\$/\1/"
}

# split FILE DIR: write every `section: path: |` literal block to DIR/<section>/<path>.
split_task() {
  LC_ALL=C awk -v out="$2" '
    function close_cur() { if (cur != "") { close(cur); cur = "" } }
    /^(base|defect|control):[ ]*$/ { close_cur(); sec = substr($0, 1, length($0) - 1); sub(/[ ]+$/, "", sec); next }
    /^[^ #]/ { close_cur(); sec = ""; next }
    sec != "" && /^  [^ ].*:[ ]*\|[ ]*$/ {
      close_cur()
      p = substr($0, 3); sub(/:[ ]*\|[ ]*$/, "", p)
      cur = out "/" sec "/" p
      d = cur; sub(/\/[^\/]*$/, "", d)
      system("mkdir -p \"" d "\"")
      printf "" > cur
      next
    }
    cur != "" && /^    / { print substr($0, 5) > cur; next }
    cur != "" && /^[ ]*$/ { print "" > cur; next }
    END { close_cur() }' "$1"
}

apply() { # DIR: copy every file under DIR into the cwd, keeping relative paths
  [ -d "$1" ] || return 0
  (cd "$1" && find . -type f | sed 's|^\./||') | while IFS= read -r f; do
    mkdir -p "$(dirname "$f")"
    cp "$1/$f" "$f"
  done
}

gitq() { git -c user.name=replay -c user.email=replay@example.invalid -c commit.gpgsign=false "$@"; }

# build_fixture DIR SPLITDIR SETUP VARIANT: a fresh repo with base committed, then the variant patch applied.
build_fixture() {
  mkdir -p "$1" && cd "$1" || return 1
  gitq init -q . || return 1
  apply "$2/base"
  gitq add -A && gitq commit -q -m base --allow-empty || return 1
  if [ -n "$3" ]; then
    eval "$3" >/dev/null 2>&1 || { echo "setup failed: $3" >&2; return 1; }
    gitq add -A && gitq commit -q -m setup --allow-empty || return 1
  fi
  apply "$2/$4"
}

run_task() { # task.yaml
  local f="$1" id needs setup gate rule tool miss="" sd fx out rc ok=1 msg=""
  id="$(val "$f" id)"
  [ -n "$id" ] || id="$(basename "$f" .yaml)"
  needs="$(val "$f" needs)"
  setup="$(val "$f" setup)"
  gate="$(val "$f" gate)"
  rule="$(val "$f" rule)"
  gate="${gate#scripts/gate}"
  gate="${gate# }"
  for tool in git $needs; do
    command -v "$tool" >/dev/null 2>&1 || { miss="$tool"; break; }
  done
  if [ -n "$miss" ]; then
    echo "SKIP $id: $miss missing"
    SKIP=$((SKIP + 1))
    return 0
  fi
  if [ -z "$gate" ] || [ -z "$rule" ]; then
    echo "FAIL $id: task lacks expect.gate or expect.rule"
    TOTAL=$((TOTAL + 1)); return 0
  fi
  sd="$WORK/$id.split"
  mkdir -p "$sd"
  split_task "$f" "$sd"

  TOTAL=$((TOTAL + 1))
  # defect
  fx="$WORK/$id.defect"
  out="$WORK/$id.defect.out"
  (
    build_fixture "$fx" "$sd" "$setup" defect || exit 99
    # shellcheck disable=SC2086
    bash "$SD_GATE" $gate >"$out" 2>&1 </dev/null
  )
  rc=$?
  if [ "$rc" = 2 ] && grep -qF -- "$rule" "$out"; then
    CATCH=$((CATCH + 1))
  else
    ok=0; msg="$msg defect not caught (exit $rc, wanted 2 with '$rule')"
  fi
  # control
  fx="$WORK/$id.control"
  out="$WORK/$id.control.out"
  (
    build_fixture "$fx" "$sd" "$setup" control || exit 99
    # shellcheck disable=SC2086
    bash "$SD_GATE" $gate >"$out" 2>&1 </dev/null
  )
  rc=$?
  if [ "$rc" != 0 ] || [ -s "$out" ]; then
    ok=0; FB=$((FB + 1)); msg="$msg; false block on control (exit $rc, $(wc -c <"$out" | tr -d ' ') bytes)"
  fi
  if [ "$ok" = 1 ]; then echo "PASS $id"; else echo "FAIL $id:${msg#;}"; fi
}

TASKS=""
for f in "$HERE"/tasks/*.yaml; do [ -f "$f" ] && TASKS="$TASKS
$f"; done
if [ -n "${REPLAY_TASKS_DIR:-}" ]; then
  for f in "$REPLAY_TASKS_DIR"/*.yaml; do [ -f "$f" ] && TASKS="$TASKS
$f"; done
fi

while IFS= read -r t; do
  [ -n "$t" ] && run_task "$t"
done <<EOT
$TASKS
EOT

echo "replay: $CATCH/$TOTAL caught, $FB false blocks, $SKIP skipped"
[ "$CATCH" = "$TOTAL" ] && [ "$FB" = 0 ] && exit 0
exit 1
