#!/usr/bin/env bash
# bootstrap-project.sh — create (or prepare) a project for the Claude Code VS Code extension
# running on local Ollama models, with agent-kit staged in .claude/skills/agent-kit.
# Files are rendered from assets/project-template/*.tmpl. Models default to the plan.
#
# Usage: bash scripts/bootstrap-project.sh <project-dir> [options]
#   --model TAG      Main / frontier / light model (default: plan's code model)
#   --fast TAG       Fast tier / Haiku slot (default: plan's fast model)
#   --no-agent-kit   Do not copy agent-kit into .claude/skills
#   --no-open        Do not open VS Code at the end
#   --force          Overwrite generated files (backups kept as *.bak.<timestamp>)
set -euo pipefail
. "$(dirname "$0")/lib.sh"

MODEL=""; FAST=""; DO_AGENT_KIT=1; DO_OPEN=1; FORCE=0; PROJECT=""
AGENT_KIT_REPO="https://github.com/kdcllc/skills.git"; AGENT_KIT_PATH="skills/agent-kit"
TPL="$SKILL_DIR/assets/project-template"
while [ $# -gt 0 ]; do
  case "$1" in
    --model) MODEL="${2:?}"; shift 2 ;;
    --fast)  FAST="${2:?}"; shift 2 ;;
    --no-agent-kit) DO_AGENT_KIT=0; shift ;;
    --no-open) DO_OPEN=0; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) die "unknown option: $1" ;;
    *) [ -z "$PROJECT" ] || die "only one project dir"; PROJECT="$1"; shift ;;
  esac
done
[ -n "$PROJECT" ] || die "usage: bootstrap-project.sh <project-dir> [options]"

step "Preflight"
have git || die "git not found"
ollama_up || die "Ollama not answering at $OLLAMA_URL — run configure-ollama.sh first"
P_MODEL_CODE=""; P_MODEL_FAST=""; P_CONTEXT=65536
load_kv < <(bash "$(dirname "$0")/plan-models.sh" --kv --profile code)
MODEL="${MODEL:-$P_MODEL_CODE}"; FAST="${FAST:-${P_MODEL_FAST:-$MODEL}}"
CONTEXT="$(service_env OLLAMA_CONTEXT_LENGTH)"; CONTEXT="${CONTEXT:-$P_CONTEXT}"
for m in $MODEL $FAST; do
  ollama show "$m" >/dev/null 2>&1 || die "model $m not installed — run install-models.sh --profile code"
done
ok "models: main $MODEL, fast $FAST; context $CONTEXT"
[ "$CONTEXT" -ge 65536 ] 2>/dev/null || warn "context $CONTEXT < 65536: Claude Code works best with 64k+"
if have code; then
  code --list-extensions 2>/dev/null | grep -qi '^anthropic\.claude-code$' && ok "Claude Code extension installed" \
    || { code --install-extension anthropic.claude-code >/dev/null 2>&1 && ok "installed Claude Code extension" || warn "install 'Claude Code' (anthropic.claude-code) from the Extensions view"; }
else
  warn "'code' not on PATH — open the folder in VS Code yourself"; DO_OPEN=0
fi

# Tool-call smoke test through the Anthropic-compatible endpoint Claude Code uses.
RESP="$(curl -sS --max-time 600 "$OLLAMA_URL/v1/messages" -H 'content-type: application/json' \
  -H 'x-api-key: ollama' -H 'anthropic-version: 2023-06-01' \
  -d "{\"model\":\"$MODEL\",\"max_tokens\":512,\"tools\":[{\"name\":\"get_time\",\"description\":\"Returns the current time\",\"input_schema\":{\"type\":\"object\",\"properties\":{}}}],\"messages\":[{\"role\":\"user\",\"content\":\"What time is it? You must use the tool.\"}]}" || true)"
printf '%s' "$RESP" | grep -q '"tool_use"' && ok "tool call via /v1/messages works" || warn "no tool_use block from $MODEL (first call loads the model; retry, or run doctor.sh)"

# render TEMPLATE DEST [mode]
render() {
  local src="$TPL/$1" dest="$2" mode="${3:-644}" tmp
  tmp="$(mktemp)"
  sed -e "s|{{PROJECT_NAME}}|$(sed_repl "$NAME")|g" -e "s|{{MODEL}}|$(sed_repl "$MODEL")|g" -e "s|{{FAST}}|$(sed_repl "$FAST")|g" \
      -e "s|{{CONTEXT}}|$(sed_repl "$CONTEXT")|g" -e "s|{{OLLAMA_URL}}|$(sed_repl "$OLLAMA_URL")|g" "$src" > "$tmp"
  mkdir -p "$(dirname "$dest")"
  if [ -e "$dest" ] && [ "$FORCE" -ne 1 ]; then
    cmp -s "$tmp" "$dest" && ok "unchanged: $dest" || warn "exists, kept (use --force): $dest"
    rm -f "$tmp"; return 0
  fi
  [ -e "$dest" ] && cp -p "$dest" "$dest.bak.$(date +%Y%m%d%H%M%S)"
  mv "$tmp" "$dest"; chmod "$mode" "$dest"; ok "wrote: $dest"
}

step "Project: $PROJECT"
mkdir -p "$PROJECT"; cd "$PROJECT"
PROJECT_ABS="$(pwd)"; NAME="$(basename "$PROJECT_ABS")"
[ -d .git ] || { git init -q; ok "git init"; }
render gitignore.tmpl              .gitignore
render README.md.tmpl              README.md
render CLAUDE.md.tmpl              CLAUDE.md
render settings.local.json.tmpl    .claude/settings.local.json
render vscode-settings.json.tmpl   .vscode/settings.json
render vscode-extensions.json.tmpl .vscode/extensions.json
render claude-local.tmpl           scripts/claude-local 755

if [ "$DO_AGENT_KIT" -eq 1 ]; then
  step "agent-kit → .claude/skills/agent-kit"
  if [ -d .claude/skills/agent-kit ] && [ "$FORCE" -ne 1 ]; then ok "already present (use --force to refresh)"
  else
    TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
    git clone -q --depth 1 --filter=blob:none --sparse "$AGENT_KIT_REPO" "$TMP/skills" \
      && git -C "$TMP/skills" sparse-checkout set "$AGENT_KIT_PATH" || die "could not fetch $AGENT_KIT_REPO"
    [ -f "$TMP/skills/$AGENT_KIT_PATH/SKILL.md" ] || die "SKILL.md not found in $AGENT_KIT_PATH"
    rm -rf .claude/skills/agent-kit; mkdir -p .claude/skills
    cp -r "$TMP/skills/$AGENT_KIT_PATH" .claude/skills/agent-kit
    ok "agent-kit $(git -C "$TMP/skills" rev-parse --short HEAD)"
  fi
fi

if [ -z "$(git log --oneline -1 2>/dev/null || true)" ]; then
  git add -A
  git -c user.name="$(git config user.name || echo dev)" -c user.email="$(git config user.email || echo dev@localhost)" \
    commit -qm "chore: bootstrap Claude Code + Ollama + agent-kit" && ok "initial commit"
fi

step "Next"
cat <<EOF
  1. code "$PROJECT_ABS"    (fallback: $PROJECT_ABS/scripts/claude-local code)
  2. Claude panel → /status   (base URL must be $OLLAMA_URL)
  3. /agent-kit → answer the model questions with the tags in CLAUDE.md
  4. /feature on a tiny change; watch 'ollama ps' and 'nvidia-smi'
EOF
if [ "$DO_OPEN" -eq 1 ]; then code "$PROJECT_ABS" >/dev/null 2>&1 || true; fi
