#!/usr/bin/env bash
# audit-models.sh — compare installed Ollama models with the plan and suggest removals.
# Read-only unless --apply is given; --apply still asks before deleting unless --yes.
#
# Usage: bash scripts/audit-models.sh [plan options] [--keep TAG ...] [--apply [--yes]]
set -uo pipefail
. "$(dirname "$0")/lib.sh"

APPLY=0; YES=0; KEEP_EXTRA=""; PLAN_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --yes)   YES=1; shift ;;
    --keep)  KEEP_EXTRA="$KEEP_EXTRA ${2:?}"; shift 2 ;;
    --profile|--use|--vram|--ram) PLAN_ARGS+=("$1" "${2:?}"); shift 2 ;;
    --with-vision|--no-reasoning) PLAN_ARGS+=("$1"); shift ;;
    -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
done
ollama_up || die "ollama server not reachable"
load_kv < <(bash "$(dirname "$0")/plan-models.sh" --kv "${PLAN_ARGS[@]}")
[ -n "${P_TIER:-}" ] || die "could not plan (see the message above)"

LIST="$(ollama list 2>/dev/null | awk 'NR>1 {print $1"\t"$2"\t"$3" "$4}')"
[ -n "$LIST" ] || { ok "no models installed"; exit 0; }
NAMES="$(printf '%s\n' "$LIST" | cut -f1)"

# Names that satisfy the plan (exact tag or a published alias of it).
KEEP=""
for m in $P_MODELS $KEEP_EXTRA; do
  as="$(installed_as "$m" "$NAMES")"; [ -n "$as" ] && KEEP="$KEEP $as"
  printf '%s\n' "$NAMES" | grep -qxF "$m" && KEEP="$KEEP $m"
  case "$m" in *:*) ;; *) printf '%s\n' "$NAMES" | grep -qxF "$m:latest" && KEEP="$KEEP $m:latest" ;; esac
done
# Models the tier lists for roles not in this plan (e.g. vision without --with-vision).
OPTIONAL="$(awk -F'\t' -v t="$P_TIER" '$1==t {print $5}' "$TIERS_FILE" | tr '\n' ' ')"
# IDs of kept models: another tag with the same ID is a free duplicate.
KEEP_IDS=""
for k in $KEEP; do KEEP_IDS="$KEEP_IDS $(printf '%s\n' "$LIST" | awk -F'\t' -v n="$k" '$1==n{print $2}')"; done

step "Installed models vs plan (tier $P_TIER, keep: $P_MODELS${KEEP_EXTRA:+ +$KEEP_EXTRA})"
REMOVE=""; FREED=0
printf '  %-38s %-8s %-10s %s\n' NAME SIZE ACTION WHY
while IFS=$'\t' read -r name id size; do
  if printf ' %s ' "$KEEP" | grep -qF " $name "; then
    printf '  %-38s %-8s %-10s %s\n' "$name" "$size" keep "in plan"
  elif printf ' %s ' "$KEEP_IDS" | grep -qF " $id "; then
    printf '  %-38s %-8s %-10s %s\n' "$name" "$size" untag "same file as a kept tag (frees nothing)"
    REMOVE="$REMOVE $name"
  elif printf ' %s ' "$OPTIONAL" | grep -qF " $name "; then
    printf '  %-38s %-8s %-10s %s\n' "$name" "$size" optional "tier model for a role not planned (--with-vision etc.)"
  else
    printf '  %-38s %-8s %-10s %s\n' "$name" "$size" remove "not in plan"
    REMOVE="$REMOVE $name"
    gb="$(echo "$size" | awk '{v=$1; u=$2; if(u=="MB") v=v/1024; print v}')"
    FREED=$(awk -v a="$FREED" -v b="$gb" 'BEGIN{printf "%.1f", a+b}')
  fi
done <<< "$LIST"
REMOVE="${REMOVE# }"

echo
if [ -z "$REMOVE" ]; then ok "nothing to remove"; exit 0; fi
echo "  Would free about ${FREED} GB. Command:"
echo "    ollama rm $REMOVE"
echo "  Keep anything you still use (custom Modelfiles, autocomplete models) with --keep TAG."

if [ "$APPLY" = 1 ]; then
  if [ "$YES" != 1 ]; then
    read -r -p "  Remove these $(echo "$REMOVE" | wc -w) models? [y/N] " a
    case "$a" in y|Y|yes) ;; *) echo "  cancelled"; exit 0 ;; esac
  fi
  # shellcheck disable=SC2086
  ollama rm $REMOVE && ok "removed"
fi
