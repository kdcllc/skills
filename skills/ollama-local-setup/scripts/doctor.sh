#!/usr/bin/env bash
# doctor.sh — diagnose a local Ollama setup and print the fix for each problem found.
# Read-only. Checks run in the order problems usually cascade.
#
# Usage: bash scripts/doctor.sh [--model TAG]   (TAG is used for the registry check; default qwen3.6:35b)
set -uo pipefail
. "$(dirname "$0")/lib.sh"

MODEL="qwen3.6:35b"; [ "${1:-}" = "--model" ] && MODEL="${2:?}"
PROBLEMS=0
bad()  { PROBLEMS=$((PROBLEMS+1)); err "$1"; [ -n "${2:-}" ] && printf '      fix: %s\n' "$2"; }

step "1. Install"
if ! have ollama; then bad "ollama not installed" "bash scripts/configure-ollama.sh --install"; exit 1; fi
V="$(ollama_version)"
if version_ge "${V:-0.0.0}" "$MIN_OLLAMA"; then ok "ollama $V"; else bad "ollama ${V:-?} < $MIN_OLLAMA" "bash scripts/configure-ollama.sh --update"; fi
if [ "$(which -a ollama 2>/dev/null | xargs -r -n1 readlink -f | sort -u | wc -l)" -gt 1 ]; then
  bad "several ollama binaries on PATH: $(which -a ollama | tr '\n' ' ')" "remove the one the service does not run (systemctl cat ollama | grep ExecStart)"
fi
if [ -d /usr/local/lib/ollama ]; then
  if find /usr/local/lib/ollama -maxdepth 2 -name 'llama-server*' | grep -q .; then ok "llama-server runner present"
  else bad "llama-server missing in /usr/local/lib/ollama (incomplete update → CPU only, pulls may fail)" "bash scripts/configure-ollama.sh --install   (stops ollama, removes the lib folder, reinstalls; models are kept)"; fi
fi

step "2. Service"
if systemctl cat ollama >/dev/null 2>&1; then
  st="$(systemctl is-active ollama 2>/dev/null)"
  [ "$st" = active ] && ok "service active" || bad "service is $st" "journalctl -u ollama -n 50 --no-pager"
  for f in "$DROPIN_DIR"/*.conf; do
    [ -e "$f" ] || continue
    if grep -q '^###' "$f" 2>/dev/null; then bad "$(basename "$f") has '###' lines pasted from the systemctl edit template" "rewrite it with sudo tee, or delete it and re-run configure-ollama.sh"; fi
    head -n 5 "$f" | grep -q '^\[Service\]' || bad "$(basename "$f") has no [Service] header" "add [Service] as the first line"
  done
  pgrep -a ollama 2>/dev/null | grep -c 'ollama serve' | grep -qx 1 || bad "not exactly one 'ollama serve' process ($(pgrep -a ollama | grep -c 'ollama serve'))" "stop manual 'ollama serve' runs; keep only the service"
fi
if ollama_up; then ok "API answers at $OLLAMA_URL"; else bad "API not answering" "sudo systemctl restart ollama"; fi

step "3. GPU"
load_kv < <(bash "$(dirname "$0")/detect-hardware.sh")
case "${P_GPU_VENDOR:-none}" in
  nvidia)
    ok "NVIDIA: ${P_GPU_NAME} ${P_VRAM_GIB} GiB, driver ${P_DRIVER}"
    case "${P_OLLAMA_COMPUTE:-}" in
      CUDA) ok "Ollama runs on CUDA" ;;
      "")   warn "no 'inference compute' line in the journal yet" ;;
      *)    bad "Ollama runs on ${P_OLLAMA_COMPUTE}, not CUDA" "check llama-server (step 1), then: journalctl -u ollama | grep -iE 'cuda|gpu' | tail" ;;
    esac
    case "${P_PRIME:-}" in intel) bad "prime-select is 'intel': the NVIDIA GPU is powered off" "sudo prime-select on-demand && reboot" ;; esac ;;
  nvidia-no-driver) bad "NVIDIA GPU without a working driver" "sudo ubuntu-drivers install && reboot" ;;
  *) warn "no NVIDIA GPU (${P_GPU_VENDOR}); CPU tiers apply" ;;
esac

step "4. Settings"
ctx="$(service_env OLLAMA_CONTEXT_LENGTH)"
if [ -n "$ctx" ] && [ "$ctx" -ge 32768 ] 2>/dev/null; then ok "OLLAMA_CONTEXT_LENGTH=$ctx"
else bad "context length is ${ctx:-default (4096 on GPUs < 24 GiB)} — too small for agents and long chats" "bash scripts/configure-ollama.sh"; fi
ng="$(grep -rs 'num_gpu' "$DROPIN_DIR" 2>/dev/null | head -1)"
[ -z "$ng" ] && ok "num_gpu not forced" || bad "num_gpu set ($ng): disables MoE expert offload" "remove it"

step "5. Downloads"
blobs="$(models_dir)/blobs"
if [ -d "$blobs" ]; then
  np="$(as_reader "$blobs" find "$blobs" -name '*-partial*' 2>/dev/null | wc -l)"
  nz="$(as_reader "$blobs" find "$blobs" -name '*-partial*' -size 0 2>/dev/null | wc -l)"
  if [ ! -r "$blobs" ] && ! sudo -n true 2>/dev/null; then warn "cannot read $blobs (needs sudo); -partial files not checked: sudo find $blobs -name '*-partial*'"
  elif [ "$np" -eq 0 ]; then ok "no leftover -partial files"
  elif pgrep -f 'ollama (pull|run)' >/dev/null; then warn "$np -partial files (a pull is running — leave them)"
  else bad "$np leftover -partial files ($nz empty): next pull can fail instantly with 'Error: EOF'" "bash scripts/install-models.sh (cleans them), or: sudo find $blobs -name '*-partial*' -delete"; fi
fi
code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 15 \
  -H 'Accept: application/vnd.docker.distribution.manifest.v2+json' \
  "https://registry.ollama.ai/v2/library/${MODEL%%:*}/manifests/$(case "$MODEL" in *:*) echo "${MODEL#*:}" ;; *) echo latest ;; esac)" 2>/dev/null)"
[ "$code" = 200 ] && ok "registry reachable ($MODEL manifest: 200)" || bad "registry check for $MODEL returned '${code:-none}'" "network/VPN/proxy/DNS between you and registry.ollama.ai; try another network"
free="${P_DISK_FREE_GB:-0}"; [ "$free" -ge 30 ] && ok "${free} GB free for models" || bad "only ${free} GB free" "bash scripts/audit-models.sh"

step "6. Browser extensions (Page Assist)"
if ollama_up; then
  pa="$(curl -s -o /dev/null -w '%{http_code}' -H 'Origin: chrome-extension://pageassist' "$OLLAMA_URL/api/tags")"
  [ "$pa" = 200 ] && ok "extension origin accepted" || warn "extension origin gets $pa — fine while Page Assist's CORS fix is on; otherwise: configure-ollama.sh --page-assist"
fi

echo
[ "$PROBLEMS" -eq 0 ] && ok "no problems found" || err "$PROBLEMS problem(s) found — fix from the top down; later ones often follow from earlier ones"
exit $(( PROBLEMS > 0 ))
