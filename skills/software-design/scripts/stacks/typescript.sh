#!/usr/bin/env bash
# TypeScript stack adapter (references/contract.md section 6). Sourced by scripts/gate.
# Layers: biome | eslint+prettier (format/lint), tsc (types), depcruise (architecture),
# knip (dead code, full only), affected tests (closure), StrykerJS (opt-in mutation).
# Tools resolve from the project's node_modules (never downloaded). Missing tool: one stderr
# line and return 1. Bash 3.2-compatible, POSIX tools only.

SD_TS_REASON=""

sd_ts_is_code() { # path -> 0 for a TS/JS source file
  case "$1" in
    *.d.ts) return 1 ;;
    *.ts | *.tsx | *.mts | *.cts | *.js | *.jsx | *.mjs | *.cjs) return 0 ;;
  esac
  return 1
}

sd_ts_pm() { # lockfile -> npm|pnpm|yarn|bun (SD_TS_PM: the repo root's, inside a package dir)
  if [ -n "${SD_TS_PM:-}" ]; then echo "$SD_TS_PM"
  elif [ -f pnpm-lock.yaml ]; then echo pnpm
  elif [ -f yarn.lock ]; then echo yarn
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then echo bun
  else echo npm; fi
}

sd_ts_have() { [ -x "node_modules/.bin/$1" ]; } # tool installed locally

sd_ts_run() { # TOOL ARGS... : run a local tool through the package manager, never installing
  local t="$1"
  shift
  case "$(sd_ts_pm)" in
    pnpm) pnpm exec "$t" "$@" ;;
    yarn) yarn run "$t" "$@" ;;
    bun) bunx --no-install "$t" "$@" ;;
    *) npx --no-install "$t" "$@" ;;
  esac
}

sd_ts_runner() { # the package-manager runner binary for this repo
  case "$(sd_ts_pm)" in pnpm) echo pnpm ;; yarn) echo yarn ;; bun) echo bunx ;; *) echo npx ;; esac
}

# Hook environments often lack the version manager's PATH entry: try nvm, fnm, volta in turn.
# Changes PATH of the current shell; every failure is silent.
sd_ts_node_probe() { # -> 0 when node is (now) on PATH
  command -v node >/dev/null 2>&1 && return 0
  local nvm="${NVM_DIR:-${HOME:-}/.nvm}" volta="${VOLTA_HOME:-${HOME:-}/.volta}" fnm="" c nounset=0
  case $- in *u*) nounset=1; set +u ;; esac
  if [ -s "$nvm/nvm.sh" ]; then
    # reason: the user's nvm install is resolved at run time
    # shellcheck disable=SC1091
    NVM_DIR="$nvm" . "$nvm/nvm.sh" >/dev/null 2>&1 </dev/null
    command -v node >/dev/null 2>&1 || nvm use --silent default >/dev/null 2>&1
  fi
  if ! command -v node >/dev/null 2>&1; then
    if command -v fnm >/dev/null 2>&1; then fnm=fnm
    else
      for c in "${HOME:-}/.local/share/fnm/fnm" "${HOME:-}/.fnm/fnm"; do [ -x "$c" ] && { fnm="$c"; break; }; done
    fi
    [ -n "$fnm" ] && eval "$("$fnm" env --shell bash 2>/dev/null </dev/null)" >/dev/null 2>&1
  fi
  if ! command -v node >/dev/null 2>&1 && [ -d "$volta/bin" ]; then PATH="$volta/bin:$PATH"; export PATH; fi
  [ "$nounset" = 1 ] && set -u
  command -v node >/dev/null 2>&1
}

sd_ts_runner_ok() { # node and the package-manager runner are on PATH
  sd_ts_node_probe || return 1
  command -v "$(sd_ts_runner)" >/dev/null 2>&1
}

sd_ts_need() { # TOOL -> 0 when installed; else records the reason and returns 1
  if ! sd_ts_runner_ok; then
    if [ -z "$SD_TS_REASON" ]; then
      if command -v node >/dev/null 2>&1; then
        SD_TS_REASON="$(sd_ts_runner) not found (install $(sd_ts_runner))"
      else
        SD_TS_REASON="node not found in the hook environment (PATH has no node; nvm/fnm/volta not found) — see references/hooks.md"
      fi
    fi
    return 1
  fi
  sd_ts_have "$1" && return 0
  [ -z "$SD_TS_REASON" ] && SD_TS_REASON="$1 not found (install it as a devDependency)"
  return 1
}

sd_ts_strip() { # drop ANSI escapes
  sed -e "s/$(printf '\033')\[[0-9;]*[A-Za-z]//g"
}

# --- configuration detection (prefer what the repo already uses) ---------------------------
sd_ts_has_cfg() { # glob... -> 0 when any exists
  local g
  for g in "$@"; do [ -e "$g" ] && return 0; done
  return 1
}
sd_ts_fmt_mode() { # biome | eslint | prettier | eslint+prettier
  if sd_ts_has_cfg biome.json biome.jsonc; then echo biome; return; fi
  local m=""
  sd_ts_has_cfg eslint.config.* .eslintrc .eslintrc.* && m="eslint"
  sd_ts_has_cfg .prettierrc .prettierrc.* prettier.config.* && m="${m:+$m+}prettier"
  echo "${m:-biome}"
}
sd_ts_depcruise_cfg() {
  local f
  for f in .dependency-cruiser.cjs .dependency-cruiser.js .dependency-cruiser.mjs .dependency-cruiser.json; do
    [ -f "$f" ] && { echo "$f"; return 0; }
  done
  return 1
}
sd_ts_src() { if [ -d src ]; then echo src; else echo .; fi; }

# --- package roots (monorepo) ---------------------------------------------------------------
sd_ts_root_directive() { # NAME -> the dirs of `NAME <dir>` lines in design/layout.txt
  [ -f design/layout.txt ] || return 0
  awk -v n="$1" '{ sub(/\r$/, ""); sub(/#.*/, "") }
    $1 == n && NF == 2 { d = $2; sub(/^\.\//, "", d); sub(/\/+$/, "", d); print (d == "" ? "." : d) }' design/layout.txt
}

# "." and/or repo-relative dirs holding package.json + tsconfig.json, adjusted by the `ts-root` and
# `ts-root-exclude` directives. With nothing found, "." (single-package behaviour).
sd_ts_roots() {
  local found ex
  found="$(
    [ -f tsconfig.json ] && echo .
    find . \( -name node_modules -o -name '.?*' \) -prune -o -type f -name tsconfig.json -print 2>/dev/null |
      sed -n 's|^\./\(.*\)/tsconfig\.json$|\1|p' | LC_ALL=C sort |
      while IFS= read -r d; do [ -f "$d/package.json" ] && printf '%s\n' "$d"; done
    sd_ts_root_directive ts-root
  )"
  [ -n "$found" ] || found=.
  ex="$(sd_ts_root_directive ts-root-exclude)"
  printf '%s\n' "$found" | EX="$ex" awk 'BEGIN { n = split(ENVIRON["EX"], e, "\n"); for (i = 1; i <= n; i++) x[e[i]] = 1 }
    NF && !($0 in x) && !seen[$0]++'
}

# stdin: lines from a run inside package dir $1; stdout: paths made repo-relative (never twice).
sd_ts_prefix() {
  awk -v pre="$1/" -v cwd="$PWD/" '
    { if (index($0, cwd) == 1) $0 = substr($0, length(cwd) + 1)
      else if (index($0, pre) != 1) $0 = pre $0
      while (match($0, /[^\/ :]+\/\.\.\//) && RSTART < index($0, ":")) $0 = substr($0, 1, RSTART - 1) substr($0, RSTART + RLENGTH)
      print }'
}

sd_ts_need_at() { # ROOT TOOL: like sd_ts_need, also accepting a tool installed only in ROOT
  [ "$1" != . ] && [ -x "$1/node_modules/.bin/$2" ] && sd_ts_runner_ok && return 0
  sd_ts_need "$2"
}

# --- per-tool runners: print `path:line rule message` lines, set SD_TS_REASON on infra ------
sd_ts_failed() { # TOOL RC PARSEDFILE -> 1 (and records the reason) when the tool failed without diagnostics
  if [ "$2" != 0 ] && [ ! -s "$3" ]; then
    [ -z "$SD_TS_REASON" ] && SD_TS_REASON="$1 failed to run (exit $2; check its config)"
    return 1
  fi
  return 0
}

sd_ts_fmt_lines() { # PATH... (empty = whole repo)
  local mode paths="$*" raw par rc bad=0
  [ $# -eq 0 ] && paths="."
  mode="$(sd_ts_fmt_mode)"
  raw="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  par="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  case "$mode" in
    *biome*)
      sd_ts_need biome || { rm -f "$raw" "$par"; return 1; }
      # reason: intentional word splitting of a trusted space-separated list
      # shellcheck disable=SC2086
      sd_ts_run biome check --reporter=github --max-diagnostics=none --colors=off --no-errors-on-unmatched $paths >"$raw" 2>/dev/null
      rc=$?
      awk -v cwd="$PWD/" '
          /^::(error|warning) / {
            s = $0; sub(/^::[a-z]+ /, "", s)
            msg = s; sub(/^[^:]*::/, "", msg)
            hdr = substr(s, 1, length(s) - length(msg) - 2)
            n = split(hdr, kv, ",")
            title = ""; file = ""; line = 1
            for (i = 1; i <= n; i++) {
              if (kv[i] ~ /^title=/) title = substr(kv[i], 7)
              else if (kv[i] ~ /^file=/) file = substr(kv[i], 6)
              else if (kv[i] ~ /^line=/) line = substr(kv[i], 6)
            }
            if (index(file, cwd) == 1) file = substr(file, length(cwd) + 1)
            print file ":" line " " title " " msg
          }' "$raw" >"$par"
      cat "$par"
      sd_ts_failed biome "$rc" "$par" || bad=1
      ;;
  esac
  case "$mode" in
    *eslint*)
      sd_ts_need eslint || { rm -f "$raw" "$par"; return 1; }
      # reason: intentional word splitting of a trusted space-separated list
      # shellcheck disable=SC2086
      sd_ts_run eslint --no-color -f stylish $paths >"$raw" 2>/dev/null
      rc=$?
      awk -v cwd="$PWD/" '/^[^ ].*[^ ]$/ && !/^✖/ { file = $0; if (index(file, cwd) == 1) file = substr(file, length(cwd) + 1); next }
             /^ +[0-9]+:[0-9]+ / { l = $1; sub(/:.*/, "", l); rule = $NF; $1 = ""; $NF = ""; sub(/^ +error +|^ +warning +/, "", $0)
               gsub(/^ +| +$/, ""); print file ":" l " " rule " " $0 }' "$raw" >"$par"
      cat "$par"
      sd_ts_failed eslint "$rc" "$par" || bad=1
      ;;
  esac
  case "$mode" in
    *prettier*)
      sd_ts_need prettier || { rm -f "$raw" "$par"; return 1; }
      # reason: intentional word splitting of a trusted space-separated list
      # shellcheck disable=SC2086
      sd_ts_run prettier --check $paths >"$raw" 2>&1
      rc=$?
      sed -n 's/^\[warn\] \(.*[^ ]\)$/\1/p' "$raw" |
        awk '/ / { next } { print $0 ":1 prettier file is not formatted" }' >"$par"
      cat "$par"
      sd_ts_failed prettier "$rc" "$par" || bad=1
      ;;
  esac
  rm -f "$raw" "$par"
  return $bad
}

sd_ts_tsc_root() { # ROOT: run tsc for one package root, print repo-relative lines
  local r="$1" cfg=tsconfig.json raw par rc inside=0
  [ "$r" = . ] || cfg="$r/tsconfig.json"
  sd_ts_need_at "$r" tsc || return 1
  [ "$r" != . ] && ! sd_ts_have tsc && inside=1
  raw="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  par="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  if [ "$inside" = 1 ]; then
    (SD_TS_PM="$(sd_ts_pm)"; cd "$r" && sd_ts_run tsc --noEmit -p tsconfig.json --pretty false) >"$raw" 2>/dev/null </dev/null
    rc=$?
  else
    sd_ts_run tsc --noEmit -p "$cfg" --pretty false >"$raw" 2>/dev/null </dev/null
    rc=$?
  fi
  awk -v cfg="$([ "$inside" = 1 ] && echo tsconfig.json || echo "$cfg")" '
      /^error TS[0-9]+: / { # no (line,col) location: attribute to the tsconfig the run used
        r = $0; sub(/^error /, "", r); sub(/:.*/, "", r)
        m = $0; sub(/^error TS[0-9]+: /, "", m)
        print cfg ":1 " r " " m
        next
      }
      match($0, /^[^(]+\([0-9]+,[0-9]+\): (error|warning) TS[0-9]+: /) {
        p = $0; sub(/\(.*/, "", p)
        ln = $0; sub(/^[^(]+\(/, "", ln); sub(/,.*/, "", ln)
        rule = $0; sub(/^[^(]+\([0-9]+,[0-9]+\): (error|warning) /, "", rule); sub(/:.*/, "", rule)
        msg = $0; sub(/^[^(]+\([0-9]+,[0-9]+\): (error|warning) TS[0-9]+: /, "", msg)
        print p ":" ln " " rule " " msg
      }' "$raw" >"$par"
  if ! sd_ts_failed tsc "$rc" "$par"; then rm -f "$raw" "$par"; return 1; fi
  if [ "$inside" = 1 ]; then sd_ts_prefix "$r" <"$par"; else cat "$par"; fi
  rm -f "$raw" "$par"
  return 0
}

sd_ts_tsc_applies() { # 0 when any package root has a tsconfig.json
  local r
  while IFS= read -r r; do [ -f "$r/tsconfig.json" ] && return 0; done <<EOF
$(sd_ts_roots)
EOF
  return 1
}

sd_ts_tsc_lines() { # [PATH...] filter output to these paths when given
  local filt="$*" all r f hit bad=0
  sd_ts_tsc_applies || return 0
  all="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  while IFS= read -r r; do
    [ -f "$r/tsconfig.json" ] || continue
    if [ "$r" != . ] && [ -n "$filt" ]; then # file scope: only the packages that hold a listed file
      hit=0
      for f in "$@"; do case "$f" in "$r"/*) hit=1 ;; esac; done
      [ "$hit" = 1 ] || continue
    fi
    sd_ts_tsc_root "$r" >>"$all" || bad=1
  done <<EOF
$(sd_ts_roots)
EOF
  awk -v filt="$filt" '
      BEGIN { n = split(filt, F, " ") }
      { p = $0; sub(/:[0-9]+ .*/, "", p)
        if (n > 0) { ok = (p ~ /(^|\/)tsconfig\.json$/); for (i = 1; i <= n; i++) if (F[i] == p) ok = 1; if (!ok) next }
        if (!seen[$0]++) print }' "$all"
  rm -f "$all"
  return $bad
}

sd_ts_depcruise_cfg_at() { # ROOT -> the config to use: the package's own, else the repo root's
  local c
  if [ "$1" != . ]; then
    c="$(cd "$1" 2>/dev/null && sd_ts_depcruise_cfg)" && { printf '%s\n' "$c"; return 0; }
    c="$(sd_ts_depcruise_cfg)" && { printf '%s\n' "$PWD/$c"; return 0; }
    return 1
  fi
  sd_ts_depcruise_cfg
}

sd_ts_depcruise_applies() {
  local r
  while IFS= read -r r; do
    [ -d "$r" ] && sd_ts_depcruise_cfg_at "$r" >/dev/null && return 0
  done <<EOF
$(sd_ts_roots)
EOF
  return 1
}

# ROOT CFG: runs depcruise for one package root (inside it, so `^src/...` rules apply).
sd_ts_depcruise_root() {
  local r="$1" cfg="$2" tmp par known=""
  sd_ts_need_at "$r" depcruise || return 1
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  par="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  [ -f "$r/.dependency-cruiser-known-violations.json" ] && known="--ignore-known .dependency-cruiser-known-violations.json"
  (
    [ "$r" = . ] || { SD_TS_PM="$(sd_ts_pm)"; cd "$r" || exit 1; }
    # reason: intentional word splitting of a trusted space-separated list
    # shellcheck disable=SC2086
    sd_ts_run depcruise "$(sd_ts_src)" -c "$cfg" -T err $known 2>/dev/null </dev/null
  ) | sd_ts_strip >"$tmp"
  awk -v pre="$([ "$r" = . ] || printf '%s/' "$r")" '
    /^ *(error|warn) [^ :]+: / {
      s = $0; sub(/^ *(error|warn) /, "", s)
      rule = s; sub(/: .*/, "", rule)
      rest = s; sub(/^[^:]*: /, "", rest)
      from = rest; sub(/ → .*/, "", from)
      if (pre != "") {
        tail = substr(rest, length(from) + 1)
        if (index(tail, " → ") == 1) {
          to = substr(tail, length(" → ") + 1)
          if ((getline x < (pre to)) >= 0) { close(pre to); tail = " → " pre to }
        }
        from = pre from; rest = from tail
      }
      print from ":1 " rule " " rest
    }' "$tmp" >"$par"
  cat "$par"
  if ! grep -q -e '^ *error ' -e '^ *warn ' -e 'no dependency violations' "$tmp"; then
    SD_TS_REASON="${SD_TS_REASON:-depcruise failed to run (check $cfg)}"
    rm -f "$tmp" "$par"
    return 1
  fi
  rm -f "$tmp" "$par"
  return 0
}

sd_ts_depcruise_lines() {
  local r cfg bad=0
  while IFS= read -r r; do
    [ -d "$r" ] || continue
    cfg="$(sd_ts_depcruise_cfg_at "$r")" || continue
    sd_ts_depcruise_root "$r" "$cfg" || bad=1
  done <<EOF
$(sd_ts_roots)
EOF
  return $bad
}

sd_ts_knip_lines() {
  sd_ts_need knip || return 1
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  sd_ts_run knip --no-progress --reporter compact --include files,exports,types,duplicates 2>/dev/null | sd_ts_strip >"$tmp"
  if [ ! -s "$tmp" ] && ! sd_ts_run knip --no-progress --include files >/dev/null 2>&1; then
    # empty output is clean only when a second, cheap run also exits 0
    SD_TS_REASON="${SD_TS_REASON:-knip failed to run (needs typescript < 7)}"
    rm -f "$tmp"
    return 1
  fi
  awk '
    /^Unused .* \([0-9]+\)$/ { r = tolower($0); sub(/ \([0-9]+\)$/, "", r); gsub(/ /, "-", r); next }
    /^[^ ].*/ && r != "" {
      p = $0; names = ""
      if (match($0, /: /)) { p = substr($0, 1, RSTART - 1); names = substr($0, RSTART + 2) }
      print p ":1 knip-" r " " (names == "" ? "unused" : names)
    }' "$tmp"
  rm -f "$tmp"
  return 0
}

# --- affected tests (closure) ----------------------------------------------------------------
sd_ts_skill_rel() { # the installed skill dir, repo-relative, when it is inside the repo
  local d root
  d="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)" || return 0
  root="$(pwd -P)"
  case "$d" in "$root"/*) printf '%s\n' "${d#"$root"/}" ;; esac
}

sd_ts_blamable() { # PATH SKILLREL -> 0 when inside the repo and not agent or skill files
  case "$1" in
    "" | /* | ../* | */../*) return 1 ;;
    .agents/* | */.agents/* | .claude/* | */.claude/* | .cursor/* | */.cursor/* | .github/skills/* | */.github/skills/*) return 1 ;;
  esac
  [ -n "$2" ] && case "$1" in "$2"/*) return 1 ;; esac
  return 0
}

sd_ts_fail_path() { # LINE -> the test file named after FAIL, repo-relative; nothing when none
  local rest w r p=""
  case "$1" in "FAIL "* | *[[:space:]]"FAIL "*) rest="${1#*FAIL }" ;; *) return 0 ;; esac
  set -f
  for w in $rest; do
    case "$w" in *.ts | *.tsx | *.mts | *.cts | *.js | *.jsx | *.mjs | *.cjs) p="${w#"$PWD"/}"; p="${p#./}"; break ;; esac
  done
  set +f
  [ -n "$p" ] || return 0
  if [ ! -e "$p" ]; then # runners started inside a package print package-relative paths
    while IFS= read -r r; do
      [ -e "$r/$p" ] && { p="$r/$p"; break; }
    done <<EOF
$(sd_ts_roots)
EOF
  fi
  printf '%s\n' "$p"
}

sd_ts_tests_lines() { # uses SD_CHANGED_FILES
  local files="" f first="" cmd="" skill line p
  skill="$(sd_ts_skill_rel)"
  while IFS= read -r f; do
    if [ -n "$f" ] && [ -e "$f" ] && sd_ts_is_code "$f"; then
      files="$files $f"
      [ -z "$first" ] && sd_ts_blamable "$f" "$skill" && first="$f"
    fi
  done <<EOF
${SD_CHANGED_FILES:-}
EOF
  [ -z "$files" ] && return 0
  [ -n "$first" ] || first=package.json
  if [ -f nx.json ] && sd_ts_have nx; then cmd="nx affected -t test"
  elif [ -f turbo.json ] && sd_ts_have turbo; then cmd="turbo run test --filter=...[origin/HEAD]"
  elif sd_ts_have vitest; then cmd="vitest related --run $files"
  elif sd_ts_have jest; then cmd="jest --findRelatedTests --passWithNoTests $files"
  else return 0; fi
  local tmp rc
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  # reason: intentional word splitting of a trusted space-separated list
  # shellcheck disable=SC2086
  sd_ts_run $cmd </dev/null >"$tmp" 2>&1
  rc=$?
  if [ "$rc" != 0 ]; then
    sd_ts_strip <"$tmp" | grep -e 'FAIL' -e 'Error' | head -5 |
      while IFS= read -r line; do
        line="${line#"${line%%[! ]*}"}"
        p="$(sd_ts_fail_path "$line")"
        sd_ts_blamable "$p" "$skill" || p="$first"
        printf '%s:1 tests %s\n' "$p" "$line"
      done
    [ -s "$tmp" ] && ! grep -q -e FAIL -e Error "$tmp" && echo "$first:1 tests affected tests failed (exit $rc)"
  fi
  rm -f "$tmp"
  return 0
}

# --- collectors -------------------------------------------------------------------------------
sd_ts_finish() { # LINESFILE -> prints lines, returns 2 | 1 | 0
  # a tool that failed without diagnostics must not vanish behind other tools' violations: report it as a skip
  if [ -s "$1" ]; then
    cat "$1"
    [ -n "$SD_TS_REASON" ] && echo "software-design: skipped $SD_TS_REASON" >&2
    return 2
  fi
  if [ -n "$SD_TS_REASON" ]; then echo "$SD_TS_REASON" >&2; return 1; fi
  return 0
}

sd_ts_files_in() { # PATH... -> code files only, one per line
  local f
  for f in "$@"; do sd_ts_is_code "$f" && printf '%s\n' "$f"; done
}

sd_typescript_applies() {
  [ -f package.json ] || [ -f tsconfig.json ] || sd_ts_roots | grep -qvx '\.' || return 1
  [ $# -eq 0 ] && return 0
  local f
  for f in "$@"; do sd_ts_is_code "$f" && return 0; done
  return 1
}

sd_typescript_fix() {
  SD_TS_REASON=""
  local fl="" f mode
  for f in "$@"; do sd_ts_is_code "$f" && [ -e "$f" ] && fl="$fl $f"; done
  if [ $# -gt 0 ] && [ -z "$fl" ]; then return 0; fi
  [ -z "$fl" ] && fl="."
  mode="$(sd_ts_fmt_mode)"
  case "$mode" in
    *biome*)
      sd_ts_need biome || { echo "$SD_TS_REASON" >&2; return 1; }
      # reason: intentional word splitting of a trusted space-separated list
      # shellcheck disable=SC2086
      sd_ts_run biome check --write --colors=off $fl >/dev/null 2>&1 ;;
  esac
  case "$mode" in
    *eslint*)
      sd_ts_need eslint || { echo "$SD_TS_REASON" >&2; return 1; }
      # reason: intentional word splitting of a trusted space-separated list
      # shellcheck disable=SC2086
      sd_ts_run eslint --fix $fl >/dev/null 2>&1 ;;
  esac
  case "$mode" in
    *prettier*)
      sd_ts_need prettier || { echo "$SD_TS_REASON" >&2; return 1; }
      # reason: intentional word splitting of a trusted space-separated list
      # shellcheck disable=SC2086
      sd_ts_run prettier --write $fl >/dev/null 2>&1 ;;
  esac
  return 0
}

sd_typescript_check_file() {
  SD_TS_REASON=""
  local tmp fl rc
  fl="$(sd_ts_files_in "$@" | tr '\n' ' ')"
  [ -z "$fl" ] && return 0
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  # reason: intentional word splitting of a trusted space-separated list
  # shellcheck disable=SC2086
  sd_ts_fmt_lines $fl >"$tmp"
  # reason: intentional word splitting of a trusted space-separated list
  # shellcheck disable=SC2086
  sd_ts_tsc_lines $fl >>"$tmp"
  sd_ts_finish "$tmp"
  rc=$?
  rm -f "$tmp"
  return $rc
}

sd_typescript_check_closure() {
  SD_TS_REASON=""
  local tmp fl="" f rc
  while IFS= read -r f; do
    [ -n "$f" ] && [ -e "$f" ] && sd_ts_is_code "$f" && fl="$fl $f"
  done <<EOF
${SD_CHANGED_FILES:-}
EOF
  [ -z "$fl" ] && return 0
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  # reason: intentional word splitting of a trusted space-separated list
  # shellcheck disable=SC2086
  sd_ts_fmt_lines $fl >"$tmp"
  sd_ts_tsc_lines >>"$tmp"
  sd_ts_depcruise_lines >>"$tmp"
  sd_ts_tests_lines >>"$tmp"
  sd_ts_finish "$tmp"
  rc=$?
  rm -f "$tmp"
  return $rc
}

sd_typescript_check_full() {
  SD_TS_REASON=""
  local tmp rc
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  { sd_ts_fmt_lines; sd_ts_tsc_lines; sd_ts_depcruise_lines; sd_ts_knip_lines; } >"$tmp"
  sd_ts_finish "$tmp"
  rc=$?
  rm -f "$tmp"
  return $rc
}

# TOOL FUNCTION: run one tool in this shell (so SD_TS_REASON survives), append its normalized
# fingerprints to $SD_TS_FP, and print the section 6 skip line when it could not run.
sd_ts_fp_tool() {
  SD_TS_REASON=""
  "$2" >"$SD_TS_FP.lines"
  sd_fingerprint_normalize "$1" <"$SD_TS_FP.lines" >>"$SD_TS_FP"
  if [ -n "$SD_TS_REASON" ]; then
    echo "software-design: skipped-tool $1: $SD_TS_REASON" >&2
  else
    SD_TS_RAN=1
  fi
}

sd_typescript_fingerprints() {
  # shellcheck source=../lib/common.sh
  . "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
  local fmt
  fmt="$(sd_ts_fmt_mode | sed 's/+.*//')"
  SD_TS_RAN=0
  SD_TS_FP="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  sd_ts_fp_tool "$fmt" sd_ts_fmt_lines
  sd_ts_tsc_applies && sd_ts_fp_tool tsc sd_ts_tsc_lines
  sd_ts_depcruise_applies && sd_ts_fp_tool depcruise sd_ts_depcruise_lines
  sd_ts_fp_tool knip sd_ts_knip_lines
  LC_ALL=C sort -u "$SD_TS_FP"
  rm -f "$SD_TS_FP" "$SD_TS_FP.lines"
  [ "$SD_TS_RAN" = 1 ] || return 1
  return 0
}

sd_typescript_mutation() {
  SD_TS_REASON=""
  sd_ts_need stryker || { echo "$SD_TS_REASON" >&2; return 1; }
  local fl="" f src tmp raw rc
  src="${SD_CHANGED_FILES:-}"
  [ -z "$src" ] && src="$(git -c core.quotepath=off diff --name-only HEAD 2>/dev/null)"
  while IFS= read -r f; do
    case "$f" in
      *.test.* | *.spec.* | */__tests__/* | */tests/* | *.config.* | .*rc.* | */.*rc.* | .dependency-cruiser.*) continue ;;
      src/*) ;;
      *.cjs | *.mjs) continue ;;
    esac
    [ -n "$f" ] && [ -e "$f" ] && sd_ts_is_code "$f" && fl="${fl:+$fl,}$f"
  done <<EOF
$src
EOF
  [ -z "$fl" ] && return 0
  tmp="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  raw="$(mktemp "${TMPDIR:-/tmp}/sd-ts.XXXXXX")" || return 1
  sd_ts_run stryker run --incremental --mutate "$fl" --reporters clear-text </dev/null >"$raw" 2>/dev/null
  rc=$?
  sd_ts_strip <"$raw" |
    awk '/^\[(Survived|NoCoverage)\]/ {
           st = tolower($1); gsub(/[][]/, "", st); m = $0; sub(/^\[[A-Za-z]+\] /, "", m)
           if ((getline nxt) > 0 && match(nxt, /^[^ ]+:[0-9]+:[0-9]+/)) {
             split(substr(nxt, 1, RLENGTH), a, ":"); print a[1] ":" a[2] " stryker-" st " " m } }' >"$tmp"
  rm -f "$raw"
  if [ ! -s "$tmp" ] && [ "$rc" != 0 ]; then
    echo "stryker failed to run (exit $rc; check stryker.config.*)" >&2
    rm -f "$tmp"
    return 1
  fi
  if [ -s "$tmp" ]; then cat "$tmp"; rm -f "$tmp"; return 2; fi
  rm -f "$tmp"
  return 0
}
