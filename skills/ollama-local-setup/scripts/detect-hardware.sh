#!/usr/bin/env bash
# detect-hardware.sh — print what this machine has for local LLMs, as KEY=VALUE lines.
# Read-only: changes nothing. Linux (incl. WSL2); macOS and AMD are reported, not tuned.
#
# Usage: bash scripts/detect-hardware.sh [--human]
set -uo pipefail
. "$(dirname "$0")/lib.sh"

HUMAN=0; [ "${1:-}" = "--human" ] && HUMAN=1
out() { printf '%s=%s\n' "$1" "$2"; }

OS="$(uname -s)"
KERNEL="$(uname -r)"
WSL=0; grep -qi microsoft /proc/version 2>/dev/null && WSL=1
DISTRO=""; [ -r /etc/os-release ] && DISTRO="$(. /etc/os-release && echo "${PRETTY_NAME:-}")"

# ---- RAM (GiB, integer) ----
RAM_GIB=0
if [ -r /proc/meminfo ]; then
  RAM_GIB=$(( $(awk '/^MemTotal:/ {print $2}' /proc/meminfo) / 1048576 ))
elif have sysctl; then
  RAM_GIB=$(( $(sysctl -n hw.memsize 2>/dev/null || echo 0) / 1073741824 ))
fi
CPU_MODEL="$(awk -F: '/model name/ {gsub(/^ +/,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null)"
CPU_THREADS="$(nproc 2>/dev/null || echo 0)"

# ---- GPU ----
GPU_VENDOR="none"; GPU_NAME=""; VRAM_MIB=0; VRAM_USED_MIB=0; COMPUTE_CAP=""; DRIVER=""; CUDA_MAX=""; GPU_COUNT=0
if have nvidia-smi && nvidia-smi -L >/dev/null 2>&1; then
  GPU_VENDOR="nvidia"
  GPU_COUNT="$(nvidia-smi -L | grep -c '^GPU')"
  # Largest single GPU decides the tier (Ollama can split, but plan for one card).
  IFS=',' read -r GPU_NAME VRAM_MIB VRAM_USED_MIB COMPUTE_CAP DRIVER < <(
    nvidia-smi --query-gpu=name,memory.total,memory.used,compute_cap,driver_version \
      --format=csv,noheader,nounits 2>/dev/null | sort -t, -k2 -nr | head -1)
  GPU_NAME="$(echo "$GPU_NAME" | sed 's/^ *//;s/ *$//')"
  VRAM_MIB="${VRAM_MIB// /}"; VRAM_USED_MIB="${VRAM_USED_MIB// /}"
  COMPUTE_CAP="${COMPUTE_CAP// /}"; DRIVER="${DRIVER// /}"
  CUDA_MAX="$(nvidia-smi 2>/dev/null | grep -oE 'CUDA Version: [0-9.]+' | awk '{print $3}')"
elif have lspci && lspci 2>/dev/null | grep -Ei 'vga|3d|display' | grep -qi nvidia; then
  GPU_VENDOR="nvidia-no-driver"
  GPU_NAME="$(lspci | grep -Ei 'vga|3d|display' | grep -i nvidia | head -1 | sed 's/.*: //')"
elif have lspci && lspci 2>/dev/null | grep -Ei 'vga|3d|display' | grep -qiE 'amd|ati'; then
  GPU_VENDOR="amd"
  GPU_NAME="$(lspci | grep -Ei 'vga|3d|display' | grep -iE 'amd|ati' | head -1 | sed 's/.*: //')"
elif [ "$OS" = "Darwin" ]; then
  GPU_VENDOR="apple"; GPU_NAME="$(sysctl -n machdep.cpu.brand_string 2>/dev/null)"
fi
case "${VRAM_MIB:-}" in ''|*[!0-9]*) VRAM_MIB=0 ;; esac   # "[N/A]" on unified-memory GPUs
VRAM_GIB=$(( (VRAM_MIB + 512) / 1024 ))

HYBRID=0; PRIME=""
if have lspci && lspci 2>/dev/null | grep -Ei 'vga|display' | grep -qi intel && [ "$GPU_VENDOR" = nvidia ]; then HYBRID=1; fi
have prime-select && PRIME="$(prime-select query 2>/dev/null || true)"

# ---- Ollama ----
OLLAMA_INSTALLED=0; OLLAMA_VER=""; OLLAMA_RUNNING=0; OLLAMA_SERVICE=0; LLAMA_SERVER=unknown; OLLAMA_COMPUTE=""
if have ollama; then
  OLLAMA_INSTALLED=1; OLLAMA_VER="$(ollama_version)"
  ollama_up && OLLAMA_RUNNING=1
  systemctl cat ollama >/dev/null 2>&1 && OLLAMA_SERVICE=1
  if [ -d /usr/local/lib/ollama ]; then
    if find /usr/local/lib/ollama -maxdepth 2 -name 'llama-server*' 2>/dev/null | grep -q .; then LLAMA_SERVER=present; else LLAMA_SERVER=missing; fi
  fi
  if [ "$OLLAMA_SERVICE" = 1 ]; then
    OLLAMA_COMPUTE="$(journalctl -u ollama -n 300 --no-pager 2>/dev/null | grep 'inference compute' | tail -1 | grep -oE 'library=[A-Za-z0-9_]+' | cut -d= -f2)"
  fi
fi
MODELS_DIR="$(models_dir)"
probe="$MODELS_DIR"; while [ ! -d "$probe" ] && [ "$probe" != "/" ]; do probe="$(dirname "$probe")"; done
DISK_FREE_GB="$(df -BG --output=avail "$probe" 2>/dev/null | tail -1 | tr -dc '0-9')"

if [ "$HUMAN" = 1 ]; then
  step "Hardware"
  echo "  OS:        ${DISTRO:-$OS} (kernel $KERNEL)$([ "$WSL" = 1 ] && echo ', WSL2')"
  echo "  CPU:       ${CPU_MODEL:-unknown} ($CPU_THREADS threads)"
  echo "  RAM:       ${RAM_GIB} GiB"
  echo "  GPU:       ${GPU_NAME:-none} [$GPU_VENDOR] ${VRAM_GIB} GiB VRAM, cc ${COMPUTE_CAP:-?}, driver ${DRIVER:-?}, CUDA ≤${CUDA_MAX:-?}"
  [ "$HYBRID" = 1 ] && echo "  Hybrid:    Intel iGPU + NVIDIA (prime-select: ${PRIME:-n/a})"
  step "Ollama"
  echo "  Installed: $OLLAMA_INSTALLED  version: ${OLLAMA_VER:-n/a}  running: $OLLAMA_RUNNING  systemd: $OLLAMA_SERVICE"
  echo "  Runner:    llama-server $LLAMA_SERVER; last inference library: ${OLLAMA_COMPUTE:-unknown}"
  echo "  Models:    $MODELS_DIR  (${DISK_FREE_GB:-?} GB free)"
  exit 0
fi

out OS "$OS"; out DISTRO "$DISTRO"; out KERNEL "$KERNEL"; out WSL "$WSL"
out CPU_MODEL "$CPU_MODEL"; out CPU_THREADS "$CPU_THREADS"; out RAM_GIB "$RAM_GIB"
out GPU_VENDOR "$GPU_VENDOR"; out GPU_COUNT "$GPU_COUNT"; out GPU_NAME "$GPU_NAME"
out VRAM_MIB "${VRAM_MIB:-0}"; out VRAM_GIB "$VRAM_GIB"; out VRAM_USED_MIB "${VRAM_USED_MIB:-0}"
out COMPUTE_CAP "$COMPUTE_CAP"; out DRIVER "$DRIVER"; out CUDA_MAX "$CUDA_MAX"
out HYBRID "$HYBRID"; out PRIME "$PRIME"
out OLLAMA_INSTALLED "$OLLAMA_INSTALLED"; out OLLAMA_VERSION "$OLLAMA_VER"; out OLLAMA_RUNNING "$OLLAMA_RUNNING"
out OLLAMA_SERVICE "$OLLAMA_SERVICE"; out LLAMA_SERVER "$LLAMA_SERVER"; out OLLAMA_COMPUTE "$OLLAMA_COMPUTE"
out MODELS_DIR "$MODELS_DIR"; out DISK_FREE_GB "${DISK_FREE_GB:-0}"
