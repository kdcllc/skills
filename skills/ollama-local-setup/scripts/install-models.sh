#!/usr/bin/env bash
# install-models.sh — pull the planned models, safely and resumably.
# Reuses an already-installed equivalent tag (ollama cp, no download), retries flaky pulls,
# clears stale -partial files that cause instant "Error: EOF", and checks tool support.
#
# Usage: bash scripts/install-models.sh [plan options] [--dry-run] [--no-clean]
#   plan options are passed to plan-models.sh: --profile, --with-vision, --no-reasoning, --use ROLE=TAG
set -uo pipefail
. "$(dirname "$0")/lib.sh"

DRY=0; CLEAN=1; PLAN_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run)  DRY=1; shift ;;
    --no-clean) CLEAN=0; shift ;;
    --profile|--use|--vram|--ram) PLAN_ARGS+=("$1" "${2:?}"); shift 2 ;;
    --with-vision|--no-reasoning) PLAN_ARGS+=("$1"); shift ;;
    -h|--help)  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)          die "unknown option: $1" ;;
  esac
done

have ollama || die "ollama not installed (run configure-ollama.sh --install)"
ollama_up   || die "ollama server not reachable at $OLLAMA_URL (sudo systemctl start ollama)"
load_kv < <(bash "$(dirname "$0")/plan-models.sh" --kv "${PLAN_ARGS[@]}")
[ -n "${P_MODELS:-}" ] || die "plan produced no models"

if [ "${P_DISK_OK:-0}" != 1 ]; then
  warn "disk: ${P_DISK_FREE_GB} GB free, ${P_MISSING_GB} GB to download (+20 GB headroom wanted)"
  [ "$DRY" = 1 ] || die "free space first (see scripts/audit-models.sh), or pass fewer roles"
fi

# Stale -partial files (older than 10 min, no pull running) make the next pull fail instantly.
clean_stale_partials() {
  local blobs; blobs="$(models_dir)/blobs"
  [ -d "$blobs" ] || return 0
  if pgrep -f 'ollama (pull|run)' >/dev/null 2>&1; then warn "another pull is running; not cleaning"; return 0; fi
  local n  # dry-run must never use sudo; a real run uses as_owner so unreadable blobs are cleaned or reported
  if [ "$DRY" = 1 ]; then n="$(as_reader "$blobs" find "$blobs" -name '*-partial*' -mmin +10 2>/dev/null | wc -l)"
  elif [ -r "$blobs" ]; then n="$(find "$blobs" -name '*-partial*' -mmin +10 2>/dev/null | wc -l)"
  else n="$(as_owner "$blobs" find "$blobs" -name '*-partial*' -mmin +10 | wc -l)"; fi
  [ "$n" -gt 0 ] || return 0
  if [ "$DRY" = 1 ]; then echo "  [dry-run] would remove $n stale -partial file(s)"; return 0; fi
  as_owner "$blobs" find "$blobs" -name '*-partial*' -mmin +10 -delete && ok "removed $n stale -partial file(s)"
}

pull_one() {
  local m="$1" try out
  for try in 1 2 3; do
    out="$(ollama pull "$m" 2>&1 | tail -3)"
    if ollama show "$m" >/dev/null 2>&1; then return 0; fi
    warn "pull $m failed (attempt $try): $(echo "$out" | tail -1)"
    if echo "$out" | grep -q 'EOF' && [ "$CLEAN" = 1 ] && ! pgrep -f 'ollama (pull|run)' >/dev/null 2>&1; then
      # Instant EOF right after "pulling manifest" = broken leftovers; clear all non-active partials.
      local blobs; blobs="$(models_dir)/blobs"
      as_owner "$blobs" find "$blobs" -name '*-partial*' -mmin +1 -delete 2>/dev/null && warn "cleared leftover -partial files"
    fi
    sleep $((try * 5))
  done
  return 1
}

step "Models (tier $P_TIER): $P_MODELS"
[ "$CLEAN" = 1 ] && clean_stale_partials
INSTALLED="$(installed_models)"
FAILED=""
for m in $P_MODELS; do
  as="$(installed_as "$m" "$INSTALLED")"
  if [ "$as" = "$m" ]; then ok "present: $m"; continue; fi
  if [ -n "$as" ]; then
    if [ "$DRY" = 1 ]; then echo "  [dry-run] ollama cp $as $m"
    elif ollama cp "$as" "$m" >/dev/null; then ok "tagged $as as $m (no download)"
    else err "could not tag $as as $m"; FAILED="$FAILED $m"; fi
    continue
  fi
  if [ "$DRY" = 1 ]; then echo "  [dry-run] ollama pull $m"; continue; fi
  echo "  pulling $m …"
  if pull_one "$m"; then ok "pulled: $m"; else err "could not pull $m — run: bash scripts/doctor.sh"; FAILED="$FAILED $m"; fi
done
[ "$DRY" = 1 ] && exit 0

step "Capabilities"
for m in $P_MODELS; do
  ollama show "$m" >/dev/null 2>&1 || continue
  caps="$(ollama show "$m" 2>/dev/null | awk '/Capabilities/{f=1;next} f&&NF==0{exit} f{print $1}' | tr '\n' ' ')"
  case "$m" in
    "${P_MODEL_EMBED:-none}") ok "$m: ${caps:-embedding}" ;;
    *) if echo "$caps" | grep -qw tools; then ok "$m: $caps"; else warn "$m: no 'tools' capability ($caps) — not usable for agents"; fi ;;
  esac
done
[ -z "$FAILED" ] || die "failed:$FAILED"
