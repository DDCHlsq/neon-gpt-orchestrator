#!/usr/bin/env bash
set -euo pipefail

# One-click installer for neon-gpt-orchestrator Antigravity Skill.
# Safe ownership checks: never deletes unrelated skills or its own source repo.

SKILL_NAME="neon-gpt-orchestrator"
TARGET_ROOT="${HOME}/.gemini/config/skills"
TARGET_CUSTOM=0
MODE="symlink"
UNINSTALL=0
MARKER_FILE=".neon-gpt-orchestrator-managed"

usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install the neon-gpt-orchestrator Skill into Antigravity's skills directory
so you can invoke it strictly on demand via `/<skill-name>`.

Options:
  --name <name>     Slash-command skill name: lowercase kebab-case [a-z0-9-] (default: neon-gpt-orchestrator)
  --target <dir>    Target skills root (default: ~/.gemini/config/skills)
  --copy            Copy files instead of creating a symlink
  --uninstall       Remove an installed skill managed by this installer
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
      TARGET_CUSTOM=1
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

# 1. Strict kebab-case single-segment skill name validation (1..64 chars, no consecutive hyphens)
if [[ ${#SKILL_NAME} -gt 64 || ! "${SKILL_NAME}" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
  echo "Error: invalid --name '${SKILL_NAME}'. Use lowercase single-segment kebab-case (1-64 chars, e.g. 'codex', 'neon-gpt-orchestrator')." >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 is required." >&2
  exit 1
fi

SCRIPT_DIR="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$(dirname "${BASH_SOURCE[0]}")")"
mkdir -p "${TARGET_ROOT}"
TARGET_ROOT_REAL="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "${TARGET_ROOT}")"
DEST="${TARGET_ROOT_REAL}/${SKILL_NAME}"

# 2. Prevent installing onto or deleting the source repository itself (or its parent)
python3 -c '
import os, sys
src = os.path.realpath(sys.argv[1])
dest = os.path.abspath(sys.argv[2])
dest_real = os.path.realpath(dest) if os.path.exists(dest) and not os.path.islink(dest) else dest
if dest_real == src or src.startswith(dest_real + os.sep):
    sys.exit(f"Error: target path ({dest}) equals or contains source repo ({src}). Refusing to modify source repo in place.")
' "${SCRIPT_DIR}" "${DEST}"

# Helper: check whether an existing DEST is owned/managed by this repo (including legacy pre-marker installs)
is_managed_dest() {
  local target="$1"
  if [[ -L "${target}" ]]; then
    local link_real
    link_real="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "${target}")"
    [[ "${link_real}" == "${SCRIPT_DIR}" ]]
    return $?
  fi
  if [[ -d "${target}" && -f "${target}/${MARKER_FILE}" ]]; then
    return 0
  fi
  # Backward-compatibility check for earlier installs before marker file existed
  if [[ -d "${target}" && -f "${target}/SKILL.md" && -e "${target}/scripts/codex-bridge" ]]; then
    if [[ -L "${target}/scripts" ]]; then
      local s_real
      s_real="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "${target}/scripts")"
      if [[ "${s_real}" == "${SCRIPT_DIR}/scripts" ]]; then
        return 0
      fi
    fi
    if grep -q "# Neon + GPT 元协作框架" "${target}/SKILL.md" 2>/dev/null; then
      return 0
    fi
  fi
  return 1
}

if [[ "${UNINSTALL}" -eq 1 ]]; then
  if [[ ! -L "${DEST}" && ! -e "${DEST}" ]]; then
    echo "Nothing to remove at ${DEST}"
    exit 0
  fi
  if ! is_managed_dest "${DEST}"; then
    echo "Error: ${DEST} was not installed by neon-gpt-orchestrator (missing symlink or ${MARKER_FILE}). Refusing to remove." >&2
    exit 1
  fi
  rm -rf "${DEST}"
  echo "Removed managed skill: ${DEST}"
  exit 0
fi

# Prerequisites check
if ! command -v codex >/dev/null 2>&1 && [[ ! -x "${HOME}/.nvs/default/bin/codex" ]]; then
  echo "Warning: 'codex' CLI not found in PATH (or ~/.nvs/default/bin/codex)." >&2
  echo "Install Codex CLI and sign in with 'codex login' before invoking codex-bridge." >&2
fi

if [[ ! -x "${SCRIPT_DIR}/scripts/codex-bridge" ]]; then
  echo "Warning: ${SCRIPT_DIR}/scripts/codex-bridge is not executable." >&2
fi

# Ownership check before replacing an existing destination
if [[ -L "${DEST}" || -e "${DEST}" ]]; then
  if ! is_managed_dest "${DEST}"; then
    echo "Error: ${DEST} already exists and is not managed by neon-gpt-orchestrator. Choose another --name or remove it manually." >&2
    exit 1
  fi
fi

# Build safely in a sibling temp path and swap with rollback protection
STAGING="$(mktemp -d "${TARGET_ROOT_REAL}/.${SKILL_NAME}.staging.XXXXXX")"
BACKUP=""
cleanup_staging() {
  if [[ -n "${BACKUP}" && ( -L "${BACKUP}" || -e "${BACKUP}" ) && ! -L "${DEST}" && ! -e "${DEST}" ]]; then
    mv "${BACKUP}" "${DEST}" || true
  fi
  if [[ -L "${STAGING}" || -e "${STAGING}" ]]; then
    rm -rf "${STAGING}"
  fi
}
trap cleanup_staging EXIT

swap_into_dest() {
  if [[ -L "${DEST}" || -e "${DEST}" ]]; then
    BACKUP="${TARGET_ROOT_REAL}/.${SKILL_NAME}.backup.$$"
    mv "${DEST}" "${BACKUP}"
  fi
  mv "${STAGING}" "${DEST}"
  if [[ -n "${BACKUP}" && ( -L "${BACKUP}" || -e "${BACKUP}" ) ]]; then
    rm -rf "${BACKUP}"
    BACKUP=""
  fi
}

render_skill_md() {
  local src_md="$1"
  local dst_md="$2"
  local sname="$3"
  python3 -c '
import pathlib, sys
src, dst, name = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
lines = src.read_text(encoding="utf-8").splitlines(keepends=True)
out = []
in_fm = False
fm_count = 0
for idx, ln in enumerate(lines):
    if idx == 0 and ln.strip() == "---":
        in_fm = True
        fm_count = 1
        out.append(ln)
        continue
    if in_fm and ln.strip() == "---":
        in_fm = False
        fm_count = 2
        out.append(ln)
        continue
    if in_fm and ln.startswith("name: "):
        out.append(f"name: {name}\n")
    elif in_fm:
        out.append(ln.replace("/neon-gpt-orchestrator", f"/{name}"))
    else:
        out.append(ln)
dst.write_text("".join(out), encoding="utf-8")
' "${src_md}" "${dst_md}" "${sname}"
}

if [[ "${MODE}" == "symlink" && "${SKILL_NAME}" == "neon-gpt-orchestrator" ]]; then
  rm -rf "${STAGING}"
  ln -s "${SCRIPT_DIR}" "${STAGING}"
  swap_into_dest
  echo "Linked skill '/${SKILL_NAME}' -> ${DEST} (updates automatically on git pull)"
elif [[ "${MODE}" == "symlink" ]]; then
  render_skill_md "${SCRIPT_DIR}/SKILL.md" "${STAGING}/SKILL.md" "${SKILL_NAME}"
  ln -s "${SCRIPT_DIR}/scripts" "${STAGING}/scripts"
  ln -s "${SCRIPT_DIR}/references" "${STAGING}/references"
  printf 'managed_by=neon-gpt-orchestrator\nsource=%s\nmode=custom-symlink\n' "${SCRIPT_DIR}" > "${STAGING}/${MARKER_FILE}"
  swap_into_dest
  echo "Installed custom-named skill '/${SKILL_NAME}' -> ${DEST}"
  echo "Note: scripts/ and references/ update via git pull; re-run ./install.sh --name ${SKILL_NAME} after updating SKILL.md."
else
  render_skill_md "${SCRIPT_DIR}/SKILL.md" "${STAGING}/SKILL.md" "${SKILL_NAME}"
  cp -R "${SCRIPT_DIR}/scripts" "${STAGING}/scripts"
  cp -R "${SCRIPT_DIR}/references" "${STAGING}/references"
  chmod +x "${STAGING}/scripts/codex-bridge"
  printf 'managed_by=neon-gpt-orchestrator\nsource=%s\nmode=copy\n' "${SCRIPT_DIR}" > "${STAGING}/${MARKER_FILE}"
  swap_into_dest
  echo "Copied skill '/${SKILL_NAME}' -> ${DEST}"
fi

UNINSTALL_CMD="\"${SCRIPT_DIR}/install.sh\" --name \"${SKILL_NAME}\""
if [[ "${TARGET_CUSTOM}" -eq 1 ]]; then
  UNINSTALL_CMD="${UNINSTALL_CMD} --target \"${TARGET_ROOT_REAL}\""
fi
UNINSTALL_CMD="${UNINSTALL_CMD} --uninstall"

cat <<EOF

Done!
- Trigger strictly on demand in any Antigravity chat with: /${SKILL_NAME}
- Example: "/${SKILL_NAME} 用 6.2 Sol Fast，先帮我梳理这个项目的模块结构"
- To uninstall: ${UNINSTALL_CMD}
EOF
