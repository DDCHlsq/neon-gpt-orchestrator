#!/usr/bin/env bash
set -euo pipefail

# One-click installer for neon-gpt-orchestrator Antigravity Skill.
# Default: symlink this repo into ~/.gemini/config/skills/<name> so `git pull` updates automatically.

SKILL_NAME="neon-gpt-orchestrator"
TARGET_ROOT="${HOME}/.gemini/config/skills"
MODE="symlink"
UNINSTALL=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install the neon-gpt-orchestrator Skill into Antigravity's global skills directory
so you can invoke it on demand in any project via `/<skill-name>`.

Options:
  --name <name>     Slash-command skill name (default: neon-gpt-orchestrator, e.g. --name codex)
  --target <dir>    Target skills root (default: ~/.gemini/config/skills)
  --copy            Copy files instead of creating a symlink
  --uninstall       Remove the installed skill from target root
  -h, --help        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name)
      SKILL_NAME="${2:?--name requires a value}"
      shift 2
      ;;
    --target)
      TARGET_ROOT="${2:?--target requires a value}"
      shift 2
      ;;
    --copy)
      MODE="copy"
      shift
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${TARGET_ROOT}/${SKILL_NAME}"

if [[ "${UNINSTALL}" -eq 1 ]]; then
  if [[ -L "${DEST}" || -d "${DEST}" ]]; then
    rm -rf "${DEST}"
    echo "Removed skill: ${DEST}"
  else
    echo "Nothing to remove at ${DEST}"
  fi
  exit 0
fi

# Prerequisites check
if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 is required." >&2
  exit 1
fi

if ! command -v codex >/dev/null 2>&1 && [[ ! -x "${HOME}/.nvs/default/bin/codex" ]]; then
  echo "Warning: 'codex' CLI not found in PATH (or ~/.nvs/default/bin/codex)." >&2
  echo "Install Codex CLI and sign in with 'codex login' before invoking codex-bridge." >&2
fi

chmod +x "${SCRIPT_DIR}/scripts/codex-bridge"
mkdir -p "${TARGET_ROOT}"

if [[ -L "${DEST}" || -e "${DEST}" ]]; then
  rm -rf "${DEST}"
fi

if [[ "${MODE}" == "symlink" ]]; then
  if [[ "${SKILL_NAME}" == "neon-gpt-orchestrator" ]]; then
    ln -s "${SCRIPT_DIR}" "${DEST}"
    echo "Linked skill -> ${DEST}"
  else
    # If using a custom slash name, copy SKILL.md with updated frontmatter name and symlink scripts/references
    mkdir -p "${DEST}"
    sed -e "s/^name: neon-gpt-orchestrator$/name: ${SKILL_NAME}/" -e "s|/neon-gpt-orchestrator|/${SKILL_NAME}|g" "${SCRIPT_DIR}/SKILL.md" > "${DEST}/SKILL.md"
    ln -s "${SCRIPT_DIR}/scripts" "${DEST}/scripts"
    ln -s "${SCRIPT_DIR}/references" "${DEST}/references"
    echo "Installed custom-named skill '/${SKILL_NAME}' -> ${DEST}"
  fi
else
  mkdir -p "${DEST}"
  sed -e "s/^name: neon-gpt-orchestrator$/name: ${SKILL_NAME}/" -e "s|/neon-gpt-orchestrator|/${SKILL_NAME}|g" "${SCRIPT_DIR}/SKILL.md" > "${DEST}/SKILL.md"
  cp -R "${SCRIPT_DIR}/scripts" "${DEST}/scripts"
  cp -R "${SCRIPT_DIR}/references" "${DEST}/references"
  chmod +x "${DEST}/scripts/codex-bridge"
  echo "Copied skill '/${SKILL_NAME}' -> ${DEST}"
fi

cat <<EOF

Done!
- Trigger on demand in any Antigravity chat with: /${SKILL_NAME}
- Example: "/${SKILL_NAME} 用 6.2 Sol Fast，先帮我梳理这个项目的模块结构"
- To update later (symlink mode): cd "${SCRIPT_DIR}" && git pull
- To uninstall: "${SCRIPT_DIR}/install.sh" --name "${SKILL_NAME}" --uninstall
EOF
