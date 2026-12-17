# Helpers for tests/software-design/run.sh. Sourced, never executed. Bash 3.2-compatible.
# Needs PASS FAIL SKIP S (scratch root) BASH_BIN set by the caller.

pass() { PASS=$((PASS + 1)); echo "PASS $1"; }
fail() { FAIL=$((FAIL + 1)); echo "FAIL $1${2:+: $2}"; }
skip() { SKIP=$((SKIP + 1)); echo "SKIP $1: $2"; }

eq() { # name expected actual
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "expected [$2] got [$3]"; fi
}
has() { # name haystack needle (fixed string)
  case "$2" in *"$3"*) pass "$1" ;; *) fail "$1" "missing [$3] in [$(printf '%s' "$2" | head -c 300)]" ;; esac
}
hasno() { # name haystack needle
  case "$2" in *"$3"*) fail "$1" "unexpected [$3] in [$(printf '%s' "$2" | head -c 300)]" ;; *) pass "$1" ;; esac
}
le() { # name actual max
  if [ "$2" -le "$3" ] 2>/dev/null; then pass "$1"; else fail "$1" "$2 > $3"; fi
}
ge() { # name actual min
  if [ "$2" -ge "$3" ] 2>/dev/null; then pass "$1"; else fail "$1" "$2 < $3"; fi
}

# run CMD...: capture RC OUT ERR OB (stdout bytes) EB (stderr bytes). stdin from RUN_STDIN.
RUN_STDIN=/dev/null
run() {
  RC=0
  "$@" >"$S/o" 2>"$S/e" <"$RUN_STDIN" || RC=$?
  OUT="$(cat "$S/o")"; ERR="$(cat "$S/e")"
  OB="$(wc -c <"$S/o" | tr -d ' ')"; EB="$(wc -c <"$S/e" | tr -d ' ')"
}
# runin DIR [VAR=val...] CMD...
runin() { local d="$1"; shift; run bash -c 'cd "$1" && shift && exec env "$@"' _ "$d" "$@"; }
errlines() { if [ "$EB" = 0 ]; then echo 0; else printf '%s\n' "$ERR" | wc -l | tr -d ' '; fi; }

# mkrepo NAME -> path of a fresh git repo with one commit (x.txt)
mkrepo() {
  local d="$S/$1"
  mkdir -p "$d" && (cd "$d" && git init -q . && echo base >x.txt && git add -A && git commit -q -m init)
  printf '%s' "$d"
}

# mkpath DIR: a PATH dir with symlinks to the core utilities only (no ruff, node, dotnet ...).
mkpath() {
  local d="$1" t p
  mkdir -p "$d"
  for t in bash sh awk sed tr sort cut cat grep find mktemp rm cksum dirname basename readlink cp mv mkdir \
    git head tail wc cmp comm uniq ls date env timeout gtimeout sleep touch chmod ln expr tee xargs uname id; do
    p="$(command -v "$t" 2>/dev/null)" && case "$p" in /*) ln -sf "$p" "$d/$t" ;; esac
  done
}

# mkstub SKILLCOPY NAME RC "lines" [sleep-seconds-after-output] [mutation-marker]
# Writes a stack adapter that prints the lines and returns RC from every check function.
mkstub() {
  local f="$1/scripts/stacks/$2.sh" n="$2"
  {
    echo "sd_${n}_applies() { return 0; }"
    echo "sd_${n}_run() {"
    if [ "$3" = 1 ]; then echo "  echo '$4' >&2"; elif [ -n "$4" ]; then printf '  printf "%%s\\n" "%s"\n' "$4"; fi
    [ -n "${5:-}" ] && echo "  sleep $5"
    echo "  return $3"
    echo "}"
    echo "sd_${n}_check_file() { sd_${n}_run; }"
    echo "sd_${n}_check_closure() { sd_${n}_run; }"
    echo "sd_${n}_check_full() { sd_${n}_run; }"
    echo "sd_${n}_fingerprints() { return 0; }"
    if [ -n "${6:-}" ]; then echo "sd_${n}_mutation() { echo ran >>'$6'; return 0; }"; fi
  } >"$f"
}

# Time limit helper (B37): GNU `timeout`, else Homebrew's `gtimeout`, else no limit. TIMEOUT_BIN is empty
# when neither exists; cases that depend on a limit guard on [ -n "$TIMEOUT_BIN" ].
TIMEOUT_BIN=""
for _t in timeout gtimeout; do
  if command -v "$_t" >/dev/null 2>&1; then TIMEOUT_BIN="$_t"; break; fi
done
run_timeout() { # SECONDS CMD...
  local secs="$1"
  shift
  if [ -n "$TIMEOUT_BIN" ]; then "$TIMEOUT_BIN" "$secs" "$@"; else "$@"; fi
}

# mkfiles DIR FILE...: create each FILE (empty, parents included) under DIR.
mkfiles() {
  local d="$1" f
  shift
  for f in "$@"; do
    mkdir -p "$d/$(dirname "$f")"
    : >"$d/$f"
  done
}
