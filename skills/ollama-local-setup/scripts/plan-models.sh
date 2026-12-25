#!/usr/bin/env bash
# plan-models.sh — choose Ollama models and server settings for this machine.
# Read-only. Prints a human plan, or KEY=VALUE lines with --kv (consumed by the other scripts).
#
# Usage: bash scripts/plan-models.sh [options]
#   --profile all|code|chat   Which uses to cover (default: all)
#   --with-vision             Add a dedicated image model (chat models already accept images)
#   --no-reasoning            Skip the separate reasoning model
#   --use ROLE=TAG            Override one role, e.g. --use chat=glm-4.7-flash (repeatable)
#   --vram GIB --ram GIB      Plan for other hardware instead of detecting (what-if)
#   --kv                      Machine-readable output
set -uo pipefail
. "$(dirname "$0")/lib.sh"

PROFILE=all; WITH_VISION=0; NO_REASONING=0; KV=0; FORCE_VRAM=""; FORCE_RAM=""; OVERRIDES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --profile)      PROFILE="${2:?}"; shift 2 ;;
    --with-vision)  WITH_VISION=1; shift ;;
    --no-reasoning) NO_REASONING=1; shift ;;
    --use)          OVERRIDES="$OVERRIDES ${2:?}"; shift 2 ;;
    --vram)         FORCE_VRAM="${2:?}"; shift 2 ;;
    --ram)          FORCE_RAM="${2:?}"; shift 2 ;;
    --kv)           KV=1; shift ;;
    -h|--help)      sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)              die "unknown option: $1" ;;
  esac
done
case "$PROFILE" in all|code|chat) ;; *) die "--profile must be all, code or chat" ;; esac
[ -r "$TIERS_FILE" ] || die "tier table not found: $TIERS_FILE"

load_kv < <(bash "$(dirname "$0")/detect-hardware.sh")
VRAM="${FORCE_VRAM:-${P_VRAM_GIB:-0}}"
RAM="${FORCE_RAM:-${P_RAM_GIB:-0}}"
# A GPU only counts when Ollama can drive it with CUDA.
if [ -z "$FORCE_VRAM" ] && [ "${P_GPU_VENDOR:-none}" != nvidia ]; then VRAM=0; fi

# ---- pick tier: last tier in file order whose minimums are met ----
TIER=""
while IFS=$'\t' read -r t minv minr _rest; do
  case "$t" in ''|\#*) continue ;; esac
  if [ "$VRAM" -ge "$minv" ] && [ "$RAM" -ge "$minr" ]; then TIER="$t"; fi
done < "$TIERS_FILE"
[ -n "$TIER" ] || die "no tier matches VRAM=$VRAM RAM=$RAM"

roles="code fast chat reasoning vision embed"
case "$PROFILE" in
  code) roles="code fast" ;;
  chat) roles="chat reasoning vision embed" ;;
esac
[ "$NO_REASONING" = 1 ] && roles="${roles//reasoning/}"
[ "$WITH_VISION" = 1 ] || roles="${roles//vision/}"

declare -A MODEL SIZE NOTE
while IFS=$'\t' read -r t _v _r role model size note; do
  [ "$t" = "$TIER" ] || continue
  [ -n "${MODEL[$role]:-}" ] && continue
  MODEL[$role]="$model"; SIZE[$model]="$size"; NOTE[$role]="$note"
done < "$TIERS_FILE"
# sizes of every model in the table, for overrides that reuse known tags
while IFS=$'\t' read -r t _v _r _role model size _n; do
  case "$t" in ''|\#*) continue ;; esac; SIZE[$model]="${SIZE[$model]:-$size}"
done < "$TIERS_FILE"
for o in $OVERRIDES; do
  case "$o" in ?*=?*) ;; *) die "--use expects ROLE=TAG, got: $o" ;; esac
  r="${o%%=*}"; m="${o#*=}"; MODEL[$r]="$m"; NOTE[$r]="override"
  case " $roles " in *" $r "*) ;; *) roles="$roles $r" ;; esac
done

INSTALLED="$(installed_models)"
if have ollama && ! ollama_up; then warn "ollama is installed but the server is not reachable at $OLLAMA_URL: every model below shows as missing (start it: sudo systemctl start ollama)" >&2; fi
UNIQUE=""; TOTAL=0; MISSING=""; MISSING_GB=0
for r in $roles; do
  m="${MODEL[$r]:-}"; [ -n "$m" ] || continue
  case " $UNIQUE " in *" $m "*) continue ;; esac
  UNIQUE="$UNIQUE $m"
  s="${SIZE[$m]:-0}"; TOTAL=$(awk -v a="$TOTAL" -v b="$s" 'BEGIN{print a+b}')
  if [ -z "$(installed_as "$m" "$INSTALLED")" ]; then
    MISSING="$MISSING $m"; MISSING_GB=$(awk -v a="$MISSING_GB" -v b="$s" 'BEGIN{print a+b}')
  fi
done
UNIQUE="${UNIQUE# }"; MISSING="${MISSING# }"

# ---- server settings ----
case "$TIER" in
  cpu|cpu-large|v8) CONTEXT=32768 ;;
  v48)              CONTEXT=131072 ;;
  *)                CONTEXT=65536 ;;
esac
KEEP_ALIVE=-1; case "$TIER" in cpu*) KEEP_ALIVE=30m ;; esac
MAX_LOADED=1
if [ -n "${MODEL[fast]:-}" ] && [ -n "${MODEL[code]:-}" ] && [ "${MODEL[fast]}" != "${MODEL[code]}" ] && [ "$VRAM" -ge 10 ]; then MAX_LOADED=2; fi
FREE="${P_DISK_FREE_GB:-0}"
DISK_OK=1; awk -v f="$FREE" -v n="$MISSING_GB" 'BEGIN{exit !(f >= n + 20)}' || DISK_OK=0

if [ "$KV" = 1 ]; then
  echo "TIER=$TIER"; echo "PROFILE=$PROFILE"; echo "VRAM_GIB=$VRAM"; echo "RAM_GIB=$RAM"
  for r in code fast chat reasoning vision embed; do
    up="$(echo "$r" | tr a-z A-Z)"
    case " $roles " in *" $r "*) echo "MODEL_$up=${MODEL[$r]:-}" ;; *) echo "MODEL_$up=" ;; esac
  done
  echo "MODELS=$UNIQUE"; echo "TOTAL_GB=$TOTAL"; echo "MISSING=$MISSING"; echo "MISSING_GB=$MISSING_GB"
  echo "DISK_FREE_GB=$FREE"; echo "DISK_OK=$DISK_OK"
  echo "CONTEXT=$CONTEXT"; echo "KEEP_ALIVE=$KEEP_ALIVE"; echo "MAX_LOADED=$MAX_LOADED"
  exit 0
fi

step "Plan: tier $TIER  (GPU ${P_GPU_NAME:-none}, ${VRAM} GiB VRAM, ${RAM} GiB RAM, profile $PROFILE)"
printf '  %-10s %-22s %7s  %-10s %s\n' ROLE MODEL SIZE STATUS NOTE
for r in $roles; do
  m="${MODEL[$r]:-}"; [ -n "$m" ] || continue
  have_as="$(installed_as "$m" "$INSTALLED")"
  st="pull"; [ -n "$have_as" ] && st="installed"; [ -n "$have_as" ] && [ "$have_as" != "$m" ] && st="as $have_as"
  printf '  %-10s %-22s %5sGB  %-10s %s\n' "$r" "$m" "${SIZE[$m]:-?}" "$st" "${NOTE[$r]:-}"
done
echo
echo "  Unique models: $UNIQUE  (${TOTAL} GB total, ${MISSING_GB} GB to download)"
echo "  Disk free at ${P_MODELS_DIR:-?}: ${FREE} GB $([ "$DISK_OK" = 1 ] && echo '(ok, keeps 20 GB headroom)' || echo '(NOT ENOUGH: need download + 20 GB)')"
echo "  Server: OLLAMA_CONTEXT_LENGTH=$CONTEXT OLLAMA_KEEP_ALIVE=$KEEP_ALIVE OLLAMA_MAX_LOADED_MODELS=$MAX_LOADED"
case "${P_GPU_VENDOR:-none}" in
  nvidia-no-driver) warn "NVIDIA GPU found but no working driver: install the proprietary driver (ubuntu-drivers install), reboot, re-plan." ;;
  amd)   warn "AMD GPU: planned as CPU. Ollama's ROCm path is not covered by this skill." ;;
  apple) warn "Apple Silicon: planned from RAM only; on macOS use the Ollama app, the configure step is Linux-only." ;;
esac
