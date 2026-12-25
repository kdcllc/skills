#!/usr/bin/env bash
# configure-ollama.sh — install or update Ollama and write its systemd settings for this machine.
# Writes ONE drop-in, /etc/systemd/system/ollama.service.d/50-ollama-local-setup.conf,
# and never edits the user's own override.conf. Uses sudo.
#
# Usage: bash scripts/configure-ollama.sh [options]
#   --install          Install Ollama if missing, or reinstall when the runner is broken
#   --update           Re-run the official installer even if Ollama works
#   --page-assist      Allow browser-extension origins (chrome-extension://*, moz-extension://*)
#   --context N        Override the planned OLLAMA_CONTEXT_LENGTH
#   --dry-run          Print what would be written; change nothing
#   --force            Restart even if a model download seems to be running
set -uo pipefail
. "$(dirname "$0")/lib.sh"

DO_INSTALL=0; DO_UPDATE=0; PAGE_ASSIST=0; CONTEXT_OVERRIDE=""; DRY=0; FORCE=0; PLAN_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --install)     DO_INSTALL=1; shift ;;
    --update)      DO_UPDATE=1; shift ;;
    --page-assist) PAGE_ASSIST=1; shift ;;
    --context)     CONTEXT_OVERRIDE="${2:?}"; shift 2 ;;
    --dry-run)     DRY=1; shift ;;
    --force)       FORCE=1; shift ;;
    --profile|--use|--vram|--ram) PLAN_ARGS+=("$1" "${2:?}"); shift 2 ;;
    --with-vision|--no-reasoning) PLAN_ARGS+=("$1"); shift ;;
    -h|--help)     sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)             die "unknown option: $1" ;;
  esac
done

[ "$(uname -s)" = Linux ] || die "Linux only. On macOS set the same variables with launchctl setenv (see references/troubleshooting.md)."

# ---------- 1. install / repair ----------
step "Ollama install"
NEED_INSTALL=0
if ! have ollama; then
  [ "$DO_INSTALL" = 1 ] || die "Ollama is not installed. Re-run with --install."
  NEED_INSTALL=1
else
  V="$(ollama_version)"
  if [ -n "$V" ] && version_ge "$V" "$MIN_OLLAMA"; then ok "ollama $V"; else warn "ollama ${V:-?} is older than $MIN_OLLAMA"; NEED_INSTALL=$DO_INSTALL; fi
  if [ -d /usr/local/lib/ollama ] && ! find /usr/local/lib/ollama -maxdepth 2 -name 'llama-server*' | grep -q .; then
    warn "llama-server is missing from /usr/local/lib/ollama (incomplete update: GPU discovery fails, everything runs on CPU)"
    [ "$DO_INSTALL" = 1 ] && NEED_INSTALL=2 || warn "Re-run with --install to repair."
  fi
fi
[ "$DO_UPDATE" = 1 ] && NEED_INSTALL=1

if [ "$NEED_INSTALL" != 0 ]; then
  if [ "$DRY" = 1 ]; then
    echo "  [dry-run] would run the official installer$([ "$NEED_INSTALL" = 2 ] && echo ' after removing /usr/local/lib/ollama')"
  else
    if [ "$FORCE" != 1 ] && pull_in_progress; then die "a model download is running; wait for it (or pass --force)"; fi
    need_sudo
    if [ "$NEED_INSTALL" = 2 ]; then
      sudo systemctl stop ollama 2>/dev/null || true
      sudo rm -rf /usr/local/lib/ollama   # program libraries only; models live elsewhere
    fi
    curl -fsSL https://ollama.com/install.sh | sh || die "installer failed (see output above)"
    ok "installed $(ollama_version)"
  fi
fi

# ---------- 2. settings from the plan ----------
step "Settings"
load_kv < <(bash "$(dirname "$0")/plan-models.sh" --kv "${PLAN_ARGS[@]}")
[ -n "${P_TIER:-}" ] || die "could not plan settings (see the message above)"
CONTEXT="${CONTEXT_OVERRIDE:-$P_CONTEXT}"
ORIGINS=""; [ "$PAGE_ASSIST" = 1 ] && ORIGINS="chrome-extension://*,moz-extension://*"

CONF="[Service]
Environment=\"OLLAMA_CONTEXT_LENGTH=$CONTEXT\"
Environment=\"OLLAMA_FLASH_ATTENTION=1\"
Environment=\"OLLAMA_KV_CACHE_TYPE=q8_0\"
Environment=\"OLLAMA_NUM_PARALLEL=1\"
Environment=\"OLLAMA_MAX_LOADED_MODELS=$P_MAX_LOADED\"
Environment=\"OLLAMA_KEEP_ALIVE=$P_KEEP_ALIVE\""
[ -n "$ORIGINS" ] && CONF="$CONF
Environment=\"OLLAMA_ORIGINS=$ORIGINS\""

echo "$CONF" | sed 's/^/    /'
if ! systemctl cat ollama >/dev/null 2>&1; then
  warn "no systemd ollama service (WSL without systemd, or a manual install)."
  echo "  Export these before 'ollama serve' instead:"
  echo "$CONF" | sed -n 's/^Environment="\(.*\)"$/    export \1/p'
  exit 0
fi

# Warn about the user's own drop-ins that set the same keys (override.conf sorts after ours and wins).
for f in "$DROPIN_DIR"/*.conf; do
  [ -e "$f" ] && [ "$f" != "$DROPIN_FILE" ] || continue
  clash="$(grep -oE 'OLLAMA_(CONTEXT_LENGTH|FLASH_ATTENTION|KV_CACHE_TYPE|NUM_PARALLEL|MAX_LOADED_MODELS|KEEP_ALIVE|ORIGINS)=' "$f" 2>/dev/null | tr -d = | tr '\n' ' ')"
  [ -n "$clash" ] && warn "$(basename "$f") also sets: $clash— it loads after ours and wins; remove those lines or the file."
  grep -q '^###' "$f" 2>/dev/null && warn "$(basename "$f") contains '###' template lines from systemctl edit — rewrite it."
done
[ "$DRY" = 1 ] && { echo "  [dry-run] would write $DROPIN_FILE and restart ollama"; exit 0; }

need_sudo
if [ -f "$DROPIN_FILE" ] && [ "$(sudo cat "$DROPIN_FILE")" = "$CONF" ]; then
  ok "drop-in already up to date"
  CHANGED=0
else
  sudo mkdir -p "$DROPIN_DIR" || die "could not create $DROPIN_DIR"
  printf '%s\n' "$CONF" | sudo tee "$DROPIN_FILE" >/dev/null || die "could not write $DROPIN_FILE"
  ok "wrote $DROPIN_FILE"
  CHANGED=1
fi

# ---------- 3. restart safely ----------
if [ "$CHANGED" = 1 ] || [ "$NEED_INSTALL" != 0 ]; then
  if [ "$FORCE" != 1 ] && pull_in_progress; then
    warn "a model download is running: NOT restarting (a restart mid-pull leaves broken -partial files)."
    warn "When it finishes: sudo systemctl daemon-reload && sudo systemctl restart ollama"
    exit 0
  fi
  sudo systemctl daemon-reload || die "systemctl daemon-reload failed"
  sudo systemctl restart ollama || die "systemctl restart ollama failed"
fi
for _ in $(seq 1 30); do ollama_up && break; sleep 1; done
ollama_up || die "server did not come back. Check: journalctl -u ollama -n 50 --no-pager"
ok "server up ($(ollama_version))"

# ---------- 4. verify ----------
step "Verify"
for k in OLLAMA_CONTEXT_LENGTH OLLAMA_KV_CACHE_TYPE OLLAMA_KEEP_ALIVE OLLAMA_MAX_LOADED_MODELS; do
  v="$(service_env "$k")"; [ -n "$v" ] && ok "$k=$v" || warn "$k not visible in the service environment"
done
sleep 2
LIB="$(journalctl -u ollama -n 200 --no-pager 2>/dev/null | grep 'inference compute' | tail -1 | grep -oE 'library=[A-Za-z0-9_]+' | cut -d= -f2)"
if [ "${P_VRAM_GIB:-0}" -gt 0 ]; then
  case "$LIB" in
    CUDA) ok "Ollama sees the GPU (library=CUDA)" ;;
    "")   warn "could not read the GPU line from the journal (run doctor.sh)" ;;
    *)    warn "Ollama is using library=$LIB, not CUDA. Run: bash scripts/doctor.sh" ;;
  esac
fi
