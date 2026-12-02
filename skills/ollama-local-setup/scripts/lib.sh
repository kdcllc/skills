# shellcheck shell=bash
# Shared helpers for ollama-local-setup scripts. Source it; do not run it.

if [ -t 1 ]; then
  C_OK=$'\e[32m'; C_WARN=$'\e[33m'; C_ERR=$'\e[31m'; C_HEAD=$'\e[1;36m'; C_OFF=$'\e[0m'
else
  C_OK=""; C_WARN=""; C_ERR=""; C_HEAD=""; C_OFF=""
fi
step() { printf '\n%s==> %s%s\n' "$C_HEAD" "$*" "$C_OFF"; }
ok()   { printf '  %s✔%s %s\n' "$C_OK" "$C_OFF" "$*"; }
warn() { printf '  %s!%s %s\n' "$C_WARN" "$C_OFF" "$*"; }
err()  { printf '  %s✘%s %s\n' "$C_ERR" "$C_OFF" "$*" >&2; }
die()  { err "$*"; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# sed_repl STRING -> STRING escaped for the REPLACEMENT of sed "s|...|HERE|g": backslash, & and the | delimiter; newlines are dropped.
sed_repl() {
  local s="$1"
  s="${s//$'\n'/}"; s="${s//\\/\\\\}"; s="${s//&/\\&}"; s="${s//|/\\|}"
  printf '%s' "$s"
}

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TIERS_FILE="${TIERS_FILE:-$SKILL_DIR/assets/model-tiers.tsv}"
OLLAMA_URL="${OLLAMA_URL:-http://127.0.0.1:11434}"
MIN_OLLAMA="${MIN_OLLAMA:-0.30.0}"
DROPIN_DIR="/etc/systemd/system/ollama.service.d"
DROPIN_FILE="$DROPIN_DIR/50-ollama-local-setup.conf"

# version_ge A B  -> true when A >= B
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }

ollama_version() { ollama -v 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1; }

ollama_up() { curl -fsS --max-time 3 "$OLLAMA_URL/api/version" >/dev/null 2>&1; }

# Value of one env var as the systemd ollama service sees it (empty if unset).
service_env() {
  { systemctl show ollama --property=Environment 2>/dev/null | tr ' ' '\n' | sed -n "s/^\(Environment=\)\{0,1\}$1=//p" | tail -1; } || true
}

# Where the server keeps models: service env, then Linux service default, then per-user.
models_dir() {
  local d
  d="$(service_env OLLAMA_MODELS)"
  [ -n "$d" ] && { echo "$d"; return; }
  [ -d /usr/share/ollama/.ollama/models ] && { echo /usr/share/ollama/.ollama/models; return; }
  echo "${OLLAMA_MODELS:-$HOME/.ollama/models}"
}

# Stop with a clear message when sudo would need a password and there is no terminal to type it.
need_sudo() { sudo -n true 2>/dev/null || [ -t 0 ] || die "sudo needs a password but there is no terminal; run this from a terminal (or run 'sudo -v' first)"; }

# Run a command with sudo when not root and the path is not writable (never hangs without a terminal).
as_owner() {
  local p="$1"; shift
  if [ -w "$p" ]; then "$@"
  elif sudo -n true 2>/dev/null || [ -t 0 ]; then sudo "$@"
  else err "$p needs sudo, which asks for a password and there is no terminal"; return 1; fi
}

# Read-only variant: run directly when readable, else sudo without ever prompting; never sudo in --dry-run.
as_reader() {
  local p="$1"; shift
  if [ -r "$p" ]; then "$@"
  elif [ "${DRY:-0}" != 1 ] && sudo -n true 2>/dev/null; then sudo -n "$@"
  else return 1; fi
}

# True while a pull is running (CLI process, or a -partial blob touched in the last 2 minutes).
pull_in_progress() {
  pgrep -f 'ollama (pull|run)' >/dev/null 2>&1 && return 0
  local blobs; blobs="$(models_dir)/blobs"
  [ -d "$blobs" ] || return 1
  as_reader "$blobs" find "$blobs" -name '*-partial*' -mmin -2 2>/dev/null | grep -q .
}

# Read KEY=VALUE lines (no eval) into variables prefixed with P_ .
load_kv() {
  local line key val
  while IFS= read -r line; do
    case "$line" in ''|\#*) continue ;; esac
    key="${line%%=*}"; val="${line#*=}"
    case "$key" in *[!A-Za-z0-9_]*|'') continue ;; esac
    printf -v "P_$key" '%s' "$val"
  done
}

# Library tags that Ollama also publishes under another name (same blob).
# "wanted|already-installed-equivalent"
TAG_ALIASES="qwen3.5:9b|qwen3.5:latest
qwen3.6:35b|qwen3.6:latest
gpt-oss:20b|gpt-oss:latest
gemma4:e4b|gemma4:latest
nomic-embed-text|nomic-embed-text:latest"

# Installed model names, one per line (empty if server down).
installed_models() { ollama list 2>/dev/null | awk 'NR>1 {print $1}'; }

# Prints the installed name that satisfies a wanted tag, or nothing.
installed_as() {
  local want="$1" list="$2" a b
  printf '%s\n' "$list" | grep -qxF "$want" && { echo "$want"; return; }
  case "$want" in *:*) ;; *) printf '%s\n' "$list" | grep -qxF "$want:latest" && { echo "$want"; return; } ;; esac
  while IFS='|' read -r a b; do
    if [ "$a" = "$want" ] && printf '%s\n' "$list" | grep -qxF "$b"; then echo "$b"; return; fi
  done <<< "$TAG_ALIASES"
}
