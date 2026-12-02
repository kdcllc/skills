#!/usr/bin/env bash
# Fixture suite for skills/ollama-local-setup. Needs bash 4 and GNU tools (touch -d, sed -i); stubs
# nvidia-smi, ollama, systemctl, journalctl, curl, lspci, prime-select, pgrep and sudo, so it needs no GPU.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="${SCRIPTS_DIR:-$ROOT/skills/ollama-local-setup/scripts}"   # SCRIPTS_DIR: run the suite against another copy (regression proofs)
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
STUB="$WORK/bin"; mkdir -p "$STUB"; export HOME="$WORK/home"; mkdir -p "$HOME"
PASS=0; FAIL=0
t() { if eval "$2"; then PASS=$((PASS+1)); echo "ok   $1"; else FAIL=$((FAIL+1)); echo "FAIL $1"; fi; }

cat > "$STUB/nvidia-smi" <<'S'
#!/bin/sh
case "$*" in
  -L) echo "GPU 0: NVIDIA RTX 4000 Ada Generation Laptop GPU (UUID: GPU-x)";;
  *query-gpu*) echo "NVIDIA RTX 4000 Ada Generation Laptop GPU, 12282, 221, 8.9, 580.178.04";;
  *) echo "| Driver Version: 580.178.04   CUDA Version: 13.0 |";;
esac
S
printf '#!/bin/sh\necho "$*" >> %s\n' "$WORK/ollama.log" > "$STUB/ollama"   # every call is logged
cat >> "$STUB/ollama" <<'S'
case "$1" in
 -v) echo "ollama version is 0.40.19";;
 list) printf 'NAME ID SIZE MODIFIED\nqwen3.5:latest 56671c2ab938 6.6 GB x\ngpt-oss:latest 17052f91a42e 13 GB x\nnomic-embed-text:latest 0a109f422b47 274 MB x\nnomic-embed-text:137m-v1.5-fp16 0a109f422b47 274 MB x\nphi4:latest ac896e5b8b34 9.1 GB x\n';;
 show) printf '  Capabilities\n    completion\n    tools\n\n';;
 *) :;;
esac
S
cat > "$STUB/systemctl" <<'S'
#!/bin/sh
case "$1" in show) echo "Environment=OLLAMA_CONTEXT_LENGTH=65536 OLLAMA_MODELS=$HOME/.ollama/models";; cat) echo "[Service]";; is-active) echo active;; esac
S
printf '#!/bin/sh\necho "msg=\\"inference compute\\" library=CUDA"\n' > "$STUB/journalctl"
cat > "$STUB/curl" <<'S'
#!/bin/sh
case "$*" in *registry*) printf 200;; *api/tags*) printf 200;; *) echo '{"version":"0.40.19"}';; esac
S
printf '#!/bin/sh\necho "01:00.0 VGA compatible controller: NVIDIA Corporation AD104GLM"\n' > "$STUB/lspci"
printf '#!/bin/sh\necho on-demand\n' > "$STUB/prime-select"
printf '#!/bin/sh\ncase "$1" in -a) echo "1 /usr/local/bin/ollama serve";; *) exit 1;; esac\n' > "$STUB/pgrep"
printf '#!/bin/sh\necho "$*" >> %s\nexit 0\n' "$WORK/sudo.log" > "$STUB/sudo"   # logs, never executes
chmod +x "$STUB"/*; export PATH="$STUB:$PATH"

for f in "$S"/*.sh; do t "syntax $(basename "$f")" "bash -n '$f'"; done

d="$(bash "$S/detect-hardware.sh")"
t "detect: nvidia"           'grep -qx GPU_VENDOR=nvidia <<<"$d"'
t "detect: 12 GiB rounded"   'grep -qx VRAM_GIB=12 <<<"$d"'
t "detect: CUDA max"         'grep -qx CUDA_MAX=13.0 <<<"$d"'

plan() { local o; o="$(bash "$S/plan-models.sh" --kv "$@")"; printf '%s\n' "$o"; }
has() { local o; o="$(cat)"; grep -qx "$1" <<<"$o"; }
t "tier cpu (0/16)"          'plan --vram 0 --ram 16 | has TIER=cpu'
t "tier cpu-large (0/32)"    'plan --vram 0 --ram 32 | has TIER=cpu-large'
t "tier v8 (8/16)"           'plan --vram 8 --ram 16 | has TIER=v8'
t "tier v8-moe (8/32)"       'plan --vram 8 --ram 32 | has TIER=v8-moe'
t "tier v12 (12/62)"         'plan --vram 12 --ram 62 | has TIER=v12'
t "tier v24 (24/64)"         'plan --vram 24 --ram 64 | has TIER=v24'
t "tier v48 (48/128)"        'plan --vram 48 --ram 128 | has TIER=v48'
t "v12 code model"           'plan --vram 12 --ram 62 | has MODEL_CODE=qwen3.6:35b'
t "v12 context 64k"          'plan --vram 12 --ram 62 | has CONTEXT=65536'
t "cpu keep_alive 30m"       'plan --vram 0 --ram 16 | has KEEP_ALIVE=30m'
t "code profile: no embed"   'plan --vram 12 --ram 62 --profile code | has MODEL_EMBED='
t "vision is opt-in"         'plan --vram 12 --ram 62 | has MODEL_VISION='
t "with-vision adds gemma4"  'plan --vram 12 --ram 62 --with-vision | has MODEL_VISION=gemma4:26b'
t "override applies"         'plan --vram 12 --ram 62 --use chat=glm-4.7-flash | has MODEL_CHAT=glm-4.7-flash'
t "alias not missing"        '! plan --vram 12 --ram 62 | grep -q "^MISSING=.*qwen3.5:9b"'
t "untagged embed present"   '! plan --vram 12 --ram 62 | grep -q "^MISSING=.*nomic"'

a="$(bash "$S/audit-models.sh" --vram 12 --ram 62)"
t "audit keeps alias"        'grep -E "qwen3.5:latest +6.6 GB +keep" <<<"$a" >/dev/null'
t "audit untags duplicate"   'grep -E "137m-v1.5-fp16 .* untag" <<<"$a" >/dev/null'
t "audit removes extra"      'grep -E "phi4:latest .* remove" <<<"$a" >/dev/null'

mkdir -p "$HOME/.ollama/models/blobs"; touch -d "30 min ago" "$HOME/.ollama/models/blobs/sha256-x-partial-1"
t "doctor flags partials"    '! bash "$S/doctor.sh" >/dev/null 2>&1'
c="$(bash "$S/configure-ollama.sh" --dry-run --page-assist --vram 12 --ram 62 2>&1)"
t "configure dry-run only"   'grep -q "\[dry-run\] would write" <<<"$c"'
t "page-assist origins"      'grep -q "OLLAMA_ORIGINS=chrome-extension://\*,moz-extension://\*" <<<"$c"'

# ---------- hermetic suite, script review fixes, safety cases ----------
# mk DIR CMD BODY: per-case stub (POSIX sh) in $WORK/ov/DIR, PATH-prepend it for one command.
mk() { mkdir -p "$WORK/ov/$1"; printf '#!/bin/sh\n%s\n' "$3" > "$WORK/ov/$1/$2"; chmod +x "$WORK/ov/$1/$2"; }
ovp() { printf '%s' "$WORK/ov/$1:$PATH"; }
BL="$HOME/.ollama/models/blobs"; rm -f "$BL"/*-partial*
mk pull pgrep 'case "$1" in -a) echo "1 /usr/local/bin/ollama serve";; -f) exit 0;; *) exit 1;; esac'
mk df df 'printf "Avail\n500G\n"'

t "hermetic: models dir under WORK" '[[ "$(bash -c ". \"$S/lib.sh\"; models_dir")" == "$WORK"* ]]'

# --- detect-hardware: "[N/A]" memory on unified-memory GPUs aborted the script in arithmetic
mk na nvidia-smi 'case "$*" in -L) echo "GPU 0: GB10 (UUID: x)";; *query-gpu*) echo "GB10, [N/A], [N/A], 12.1, 580.1";; *) echo "CUDA Version: 13.0";; esac'
t "detect: [N/A] VRAM does not abort" 'o="$(PATH="$(ovp na)" bash "$S/detect-hardware.sh" 2>&1)"; grep -qx VRAM_GIB=0 <<<"$o"'

# --- plan-models: stopped server must be reported, bad --use rejected
mk down curl 'exit 22'
t "plan: warns when server is down" 'o="$(PATH="$(ovp down)" bash "$S/plan-models.sh" --kv --vram 12 --ram 62 2>&1 >/dev/null)"; grep -q "not reachable" <<<"$o"'
t "plan: --use needs ROLE=TAG" '! bash "$S/plan-models.sh" --kv --vram 12 --ram 62 --use chat >/dev/null 2>&1'

# --- failed plan must not crash configure/audit with 'unbound variable'
t "configure: failed plan is reported" 'o="$(bash "$S/configure-ollama.sh" --dry-run --profile bogus 2>&1)"; ! grep -q "unbound variable" <<<"$o" && grep -q "could not plan" <<<"$o"'
t "audit: failed plan is reported"     'o="$(bash "$S/audit-models.sh" --profile bogus 2>&1)"; ! grep -q "unbound variable" <<<"$o" && grep -q "could not plan" <<<"$o"'

# --- configure-ollama: dry-run never sudo; sudo password without a terminal stops before any write
t "configure --dry-run never calls sudo" ': > "$WORK/sudo.log"; bash "$S/configure-ollama.sh" --dry-run --vram 12 --ram 62 >/dev/null 2>&1; [ ! -s "$WORK/sudo.log" ]'
mk nosudo sudo 'echo "$*" >> '"$WORK"'/sudo2.log; exit 1'
t "configure: no terminal + sudo password stops" ': > "$WORK/sudo2.log"; o="$(PATH="$(ovp nosudo)" bash "$S/configure-ollama.sh" --vram 12 --ram 62 </dev/null 2>&1)"; rc=$?; [ $rc -ne 0 ] && grep -q "sudo needs a password" <<<"$o" && ! grep -q "tee" "$WORK/sudo2.log"'
t "configure: restarts when no pull runs (control)" ': > "$WORK/sudo.log"; bash "$S/configure-ollama.sh" --vram 12 --ram 62 </dev/null >/dev/null 2>&1; grep -q "systemctl restart ollama" "$WORK/sudo.log"'
t "configure: no restart while a pull runs" ': > "$WORK/sudo.log"; PATH="$(ovp pull)" bash "$S/configure-ollama.sh" --vram 12 --ram 62 </dev/null >/dev/null 2>&1; rc=$?; [ $rc -eq 0 ] && grep -q "tee" "$WORK/sudo.log" && ! grep -q "systemctl restart" "$WORK/sudo.log"'

# --- install-models: dry-run is inert; partials survive a running pull; failed ollama cp is reported
t "install --dry-run: no pull/cp/rm" ': > "$WORK/ollama.log"; PATH="$(ovp df)" bash "$S/install-models.sh" --dry-run --vram 12 --ram 62 >/dev/null 2>&1; rc=$?; [ $rc -eq 0 ] && grep -q "^list" "$WORK/ollama.log" && ! grep -qE "^(pull|cp|rm)( |$)" "$WORK/ollama.log"'
t "install: -partial kept while a pull runs" 'mkdir -p "$BL"; touch -d "30 min ago" "$BL/sha256-keep-partial-9"; PATH="$WORK/ov/pull:$WORK/ov/df:$PATH" bash "$S/install-models.sh" --vram 12 --ram 62 >/dev/null 2>&1; rc=$?; [ $rc -eq 0 ] && [ -e "$BL/sha256-keep-partial-9" ]'
rm -f "$BL"/*-partial*
mk eof ollama 'case "$1" in -v) echo "ollama version is 0.40.19";; list) echo "NAME ID SIZE MODIFIED";; pull) echo "Error: EOF"; exit 1;; show) exit 1;; esac'
mk eof sleep 'exit 0'
t "install: EOF cleanup spares partials of a running pull" 'touch -d "5 min ago" "$BL/sha256-live-partial-1"; PATH="$WORK/ov/eof:$WORK/ov/pull:$WORK/ov/df:$PATH" bash "$S/install-models.sh" --vram 12 --ram 62 >/dev/null 2>&1; [ -e "$BL/sha256-live-partial-1" ]'
rm -f "$BL"/*-partial*
mk cpfail ollama 'case "$1" in -v) echo "ollama version is 0.40.19";; list) printf "NAME ID SIZE MODIFIED\nqwen3.5:latest 56671c2ab938 6.6 GB x\n";; cp) exit 1;; show) printf "  Capabilities\n    tools\n\n";; esac'
t "install: failed ollama cp fails the run" 'o="$(PATH="$WORK/ov/cpfail:$WORK/ov/df:$PATH" bash "$S/install-models.sh" --no-clean --vram 12 --ram 62 2>&1)"; rc=$?; [ $rc -ne 0 ] && grep -q "could not tag" <<<"$o"'

# --- audit-models: nothing is removed without --apply and an explicit yes
rmcalls() { grep -cE '^rm( |$)' "$WORK/ollama.log"; }
t "audit: no --apply runs no ollama rm" ': > "$WORK/ollama.log"; o="$(bash "$S/audit-models.sh" --vram 12 --ram 62 2>&1)"; grep -q "ollama rm" <<<"$o" && [ "$(rmcalls)" = 0 ]'
t "audit: --apply answered n runs no ollama rm" ': > "$WORK/ollama.log"; echo n | bash "$S/audit-models.sh" --vram 12 --ram 62 --apply >/dev/null 2>&1; [ "$(rmcalls)" = 0 ]'
t "audit: --apply with EOF runs no ollama rm" ': > "$WORK/ollama.log"; bash "$S/audit-models.sh" --vram 12 --ram 62 --apply </dev/null >/dev/null 2>&1; [ "$(rmcalls)" = 0 ]'
t "audit: --apply --yes removes (control)" ': > "$WORK/ollama.log"; bash "$S/audit-models.sh" --vram 12 --ram 62 --apply --yes >/dev/null 2>&1; [ "$(rmcalls)" = 1 ]'

# --- doctor: read-only means no sudo prompt; registry tag; merged-usr duplicate binaries
if [ "$(id -u)" != 0 ]; then   # chmod cannot block root
  t "doctor: unreadable blobs reported, no sudo prompt" 'mkdir -p "$BL"; chmod 000 "$BL"; mk nosudo sudo "echo \"\$*\" >> $WORK/sudo2.log; exit 1"; : > "$WORK/sudo2.log"; o="$(PATH="$(ovp nosudo)" bash "$S/doctor.sh" 2>&1)"; chmod 755 "$BL"; grep -q "cannot read" <<<"$o" && ! grep -q "no leftover" <<<"$o" && ! grep -vq "^-n " "$WORK/sudo2.log"'
  t "doctor: readable blobs need no sudo" 'touch -d "30 min ago" "$BL/sha256-y-partial-1"; chmod 555 "$BL"; : > "$WORK/sudo.log"; o="$(bash "$S/doctor.sh" 2>&1)"; chmod 755 "$BL"; rm -f "$BL"/*-partial*; grep -q "leftover -partial" <<<"$o" && ! grep -q find "$WORK/sudo.log"'
else
  t "doctor: blobs cases need a non-root user (skipped)" 'true'
fi
mk url curl 'echo "$*" >> '"$WORK"'/curl.log; case "$*" in *registry*) printf 200;; *) echo "{}";; esac'
t "doctor: untagged --model checks :latest" ': > "$WORK/curl.log"; PATH="$(ovp url)" bash "$S/doctor.sh" --model nomic-embed-text >/dev/null 2>&1; grep -q "manifests/latest" "$WORK/curl.log" && ! grep -q "manifests/nomic-embed-text" "$WORK/curl.log"'
mkdir -p "$WORK/ov/dup/A"; cp "$STUB"/* "$WORK/ov/dup/A/"; ln -s A "$WORK/ov/dup/B"
dupath() { local d r=""; while IFS= read -r d; do [ -e "$d/ollama" ] || r="$r:$d"; done < <(printf '%s\n' "$PATH" | tr : '\n'); printf '%s' "$WORK/ov/dup/A:$WORK/ov/dup/B$r"; }   # PATH minus any dir with another ollama
t "doctor: symlinked ollama is one binary" 'o="$(PATH="$(dupath)" bash "$S/doctor.sh" 2>&1)"; ! grep -q "several ollama binaries" <<<"$o"'

# --- sudo/terminal guards (non-root only: chmod cannot block root)
mk nosudo sudo 'echo "$*" >> '"$WORK"'/sudo2.log; exit 1'
mk teefail sudo 'echo "$*" >> '"$WORK"'/sudo3.log; case "$1" in tee) exit 1;; esac; exit 0'
mk inst sudo 'echo "$*" >> '"$WORK"'/sudo2.log; exit 1'
mk inst curl 'echo "$*" >> '"$WORK"'/curl2.log; exit 0'
t "configure: failed tee is fatal, no restart" ': > "$WORK/sudo3.log"; o="$(PATH="$(ovp teefail)" bash "$S/configure-ollama.sh" --vram 12 --ram 62 </dev/null 2>&1)"; rc=$?; [ $rc -ne 0 ] && grep -q "could not write" <<<"$o" && ! grep -q wrote <<<"$o" && ! grep -q "systemctl restart" "$WORK/sudo3.log"'
t "configure --update: no sudo terminal stops before installer" ': > "$WORK/sudo2.log"; : > "$WORK/curl2.log"; o="$(PATH="$(ovp inst)" bash "$S/configure-ollama.sh" --update --vram 12 --ram 62 </dev/null 2>&1)"; rc=$?; [ $rc -ne 0 ] && grep -q "sudo needs a password" <<<"$o" && ! grep -q install.sh "$WORK/curl2.log"'
if [ "$(id -u)" != 0 ]; then
  t "install: unwritable blobs, no terminal: needs-sudo message, no sudo find" 'mkdir -p "$BL"; touch -d "30 min ago" "$BL/sha256-z-partial-1"; chmod 555 "$BL"; : > "$WORK/sudo2.log"; o="$(PATH="$WORK/ov/nosudo:$WORK/ov/df:$PATH" bash "$S/install-models.sh" --vram 12 --ram 62 </dev/null 2>&1)"; chmod 755 "$BL"; rm -f "$BL"/*-partial*; grep -q "needs sudo" <<<"$o" && ! grep -q find "$WORK/sudo2.log"'
  t "install --dry-run: unreadable blobs, no sudo" 'mkdir -p "$BL"; touch -d "30 min ago" "$BL/sha256-z-partial-1"; chmod 000 "$BL"; : > "$WORK/sudo.log"; PATH="$WORK/ov/df:$PATH" bash "$S/install-models.sh" --dry-run --vram 12 --ram 62 </dev/null >/dev/null 2>&1; rc=$?; chmod 755 "$BL"; rm -f "$BL"/*-partial*; [ $rc -eq 0 ] && [ ! -s "$WORK/sudo.log" ]'
  t "configure: readable blobs, pull check uses no sudo find" 'mkdir -p "$BL"; chmod 555 "$BL"; : > "$WORK/sudo.log"; bash "$S/configure-ollama.sh" --vram 12 --ram 62 </dev/null >/dev/null 2>&1; chmod 755 "$BL"; grep -q tee "$WORK/sudo.log" && ! grep -q find "$WORK/sudo.log"'
  t "install: unreadable blobs, no terminal: needs-sudo message" 'mkdir -p "$BL"; rm -f "$BL"/*-partial*; chmod 000 "$BL"; o="$(PATH="$WORK/ov/nosudo:$WORK/ov/df:$PATH" bash "$S/install-models.sh" --vram 12 --ram 62 </dev/null 2>&1)"; chmod 755 "$BL"; grep -q "needs sudo" <<<"$o"'
  t "install: readable unwritable blobs, nothing stale: no needs-sudo" 'mkdir -p "$BL"; rm -f "$BL"/*-partial*; chmod 555 "$BL"; o="$(PATH="$WORK/ov/nosudo:$WORK/ov/df:$PATH" bash "$S/install-models.sh" --vram 12 --ram 62 </dev/null 2>&1)"; rc=$?; chmod 755 "$BL"; [ $rc -eq 0 ] && ! grep -q "needs sudo" <<<"$o"'
fi

# --- lib: service_env must not abort a set -e caller when systemctl itself fails
mk sysfail systemctl 'exit 127'
t "lib: service_env survives failing systemctl under set -e" '[ "$(PATH="$(ovp sysfail)" bash -c "set -euo pipefail; . \"\$1/lib.sh\"; x=\"\$(service_env FOO)\"; echo reached" _ "$S")" = reached ]'

# --- content guard (scripts/checks/ollama-local-setup.sh): true negative on the real tree, true positive per check on $WORK copies
G="$ROOT/scripts/checks/ollama-local-setup.sh"
# gcopy NAME: fresh copy of the skill at $WORK/guard/NAME/skills/ollama-local-setup; the real tree is never touched
gcopy() { rm -rf "$WORK/guard/$1"; mkdir -p "$WORK/guard/$1/skills"; cp -R "$ROOT/skills/ollama-local-setup" "$WORK/guard/$1/skills/"; }
# gfails NAME PATTERN: guard on copy NAME exits non-zero and PATTERN is on stderr
gfails() { local e rc; e="$(bash "$G" "$WORK/guard/$1" 2>&1 >/dev/null)"; rc=$?; [ $rc -ne 0 ] && grep -q -- "$2" <<<"$e"; }
GT="$WORK/guard"
t "guard: true negative" 'bash "$G" "$ROOT" >/dev/null 2>&1'
t "guard: scripts" 'gcopy scripts; chmod -x "$GT/scripts/skills/ollama-local-setup/scripts/doctor.sh"; gfails scripts "is not executable"'
t "guard: tsv columns" 'gcopy tsv; printf "v12\t1\t1\tcode\tx:1b\t1\n" >> "$GT/tsv/skills/ollama-local-setup/assets/model-tiers.tsv"; gfails tsv "expected 7"'
t "guard: tier roles" 'gcopy roles; f="$GT/roles/skills/ollama-local-setup/assets/model-tiers.tsv"; awk -F"\t" "!(\$1==\"v12\" && \$4==\"embed\")" "$f" > "$f.new" && mv "$f.new" "$f"; gfails roles "tier v12 has no embed row"'
t "guard: placeholders" 'gcopy ph; echo "{{BOGUS}}" >> "$GT/ph/skills/ollama-local-setup/assets/project-template/README.md.tmpl"; gfails ph "placeholder {{BOGUS}}"'
t "guard: phrases" 'gcopy phr; sed -i "s/Never restart or reinstall Ollama while a pull is running/Restarting is fine/" "$GT/phr/skills/ollama-local-setup/SKILL.md"; gfails phr "is missing the phrase"'

# --- B29: sed replacement escaping in bootstrap render() (bootstrap-project.sh is never executed)
t "lib: sed_repl escapes backslash, & and | for a sed replacement" '[ "$(bash -c ". \"\$1/lib.sh\"; printf \"%s\\n\" \"{{X}}\" | sed \"s|{{X}}|\$(sed_repl \"a&b|c\\\\d\")|g\"" _ "$S")" = '"'"'a&b|c\d'"'"' ]'
t "bootstrap: render() passes all five values through sed_repl" '[ "$(grep -o "|\$(sed_repl " "$S/bootstrap-project.sh" | wc -l)" -eq 5 ]'

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" -eq 0 ]
