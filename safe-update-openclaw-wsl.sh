#!/usr/bin/env bash
set -euo pipefail

# Safe updater for OpenClaw on WSL
# - Creates full state backup first
# - Runs native `openclaw update` flow
# - Keeps rollback instructions and metadata

CHANNEL="${1:-stable}"
TAG="${2:-}"
REUSE_BACKUP_TAR="${OPENCLAW_REUSE_BACKUP_TAR:-}"
OPENCLAW_BIN=""
OPENCLAW_PACKAGE_ROOT=""
OPENCLAW_NODE_BIN=""
OPENCLAW_ENTRYPOINT=""

run_openclaw() {
  "${OPENCLAW_NODE_BIN}" "${OPENCLAW_ENTRYPOINT}" "$@"
}

if [[ "${CHANNEL}" != "stable" && "${CHANNEL}" != "beta" && "${CHANNEL}" != "dev" ]]; then
  echo "Uso: $0 [stable|beta|dev] [optional-tag-or-version]"
  exit 1
fi

resolve_openclaw_runtime() {
  local preferred_bin="/home/raul/.nvm/versions/node/v22.22.0/bin/openclaw"
  local candidate=""
  local real_bin=""
  local package_root=""

  if [[ -x "${preferred_bin}" ]]; then
    candidate="${preferred_bin}"
  else
    candidate="$(command -v openclaw 2>/dev/null || true)"
  fi

  if [[ -z "${candidate}" ]]; then
    echo "[!] No se encontró openclaw en WSL"
    exit 1
  fi

  real_bin="$(readlink -f "${candidate}" 2>/dev/null || printf '%s' "${candidate}")"
  package_root="$(cd "$(dirname "${real_bin}")" && pwd)"
  if [[ ! -f "${package_root}/package.json" ]]; then
    echo "[!] No se encontró package.json para openclaw en ${package_root}"
    exit 1
  fi

  OPENCLAW_BIN="${candidate}"
  OPENCLAW_PACKAGE_ROOT="${package_root}"
  OPENCLAW_NODE_BIN="$(cd "$(dirname "${candidate}")" && pwd)/node"
  OPENCLAW_ENTRYPOINT="${package_root}/openclaw.mjs"

  if [[ ! -x "${OPENCLAW_NODE_BIN}" ]]; then
    echo "[!] No se encontró el binario node esperado para openclaw en ${OPENCLAW_NODE_BIN}"
    exit 1
  fi
  if [[ ! -f "${OPENCLAW_ENTRYPOINT}" ]]; then
    echo "[!] No se encontró openclaw.mjs en ${OPENCLAW_ENTRYPOINT}"
    exit 1
  fi

  echo "[openclaw] bin: ${OPENCLAW_BIN}"
  echo "[openclaw] real: ${real_bin}"
  echo "[openclaw] node: ${OPENCLAW_NODE_BIN}"
  "${OPENCLAW_NODE_BIN}" --version
  if [[ -f "${OPENCLAW_PACKAGE_ROOT}/dist/build-info.json" ]]; then
    python3 - "${OPENCLAW_PACKAGE_ROOT}/dist/build-info.json" <<'PY'
import json, sys
with open(sys.argv[1], 'r', encoding='utf-8') as f:
  info = json.load(f)
print(f"[openclaw] build-info: {info.get('version')} ({str(info.get('commit', 'unknown'))[:7]})")
PY
  else
    run_openclaw --version || true
  fi
}

TS="$(date +%Y%m%d-%H%M%S)"
STATE_DIR="/root/.openclaw"
BACKUP_BASE="/root/openclaw-backups"
BACKUP_ROOT="${BACKUP_BASE}/update-${TS}"
BACKUP_TAR="${BACKUP_ROOT}/openclaw-state.tar.gz"
META_FILE="${BACKUP_ROOT}/meta.txt"

mkdir -p "${BACKUP_ROOT}"

resolve_openclaw_runtime

validate_backup_tar() {
  local backup_tar="$1"

  [[ -f "${backup_tar}" ]] || return 1
  gzip -t "${backup_tar}"
  tar -tzf "${backup_tar}" .openclaw/openclaw.json >/dev/null 2>&1
}

update_dry_run_json() {
  if [[ -n "${TAG}" ]]; then
    run_openclaw update --channel "${CHANNEL}" --tag "${TAG}" --dry-run --yes --no-restart --json
  else
    run_openclaw update --channel "${CHANNEL}" --dry-run --yes --no-restart --json
  fi
}

echo "[1/6] Capturando estado previo..."
PREV_VERSION="$(run_openclaw --version 2>/dev/null || echo unknown)"
echo "pre_version=${PREV_VERSION}" > "${META_FILE}"
echo "channel=${CHANNEL}" >> "${META_FILE}"
echo "tag=${TAG}" >> "${META_FILE}"
echo "timestamp=${TS}" >> "${META_FILE}"

echo "[2/6] Backup completo de ${STATE_DIR}..."
if [[ -n "${REUSE_BACKUP_TAR}" ]]; then
  echo "  Reutilizando backup existente: ${REUSE_BACKUP_TAR}"
  if ! validate_backup_tar "${REUSE_BACKUP_TAR}"; then
    echo "  ERROR: el backup indicado no es valido: ${REUSE_BACKUP_TAR}"
    exit 1
  fi

  BACKUP_TAR="${REUSE_BACKUP_TAR}"
  echo "reused_backup_tar=${REUSE_BACKUP_TAR}" >> "${META_FILE}"
else
  tar -C /root -czf "${BACKUP_TAR}" .openclaw
  cp -f /root/.openclaw/openclaw.json "${BACKUP_ROOT}/openclaw.json.pre" 2>/dev/null || true
  cp -f /root/.openclaw/cron/jobs.json "${BACKUP_ROOT}/jobs.json.pre" 2>/dev/null || true
fi

echo "[3/6] Estado de update (dry-run)..."
UPDATE_DRY_RUN_JSON="$(update_dry_run_json || true)"
if [[ -n "${UPDATE_DRY_RUN_JSON}" ]]; then
  python3 - "${UPDATE_DRY_RUN_JSON}" <<'PY'
import json, sys
data = json.loads(sys.argv[1])
print(json.dumps(data, ensure_ascii=False, indent=2))
PY
fi

SKIP_REAL_UPDATE="$(python3 - "${UPDATE_DRY_RUN_JSON}" <<'PY'
import json, sys
raw = sys.argv[1]
if not raw.strip():
  print("0")
  raise SystemExit
data = json.loads(raw)
current = data.get("currentVersion")
target = data.get("targetVersion")
print("1" if current and target and current == target else "0")
PY
)"

echo "[4/6] Aplicando update real..."
if [[ "${SKIP_REAL_UPDATE}" == "1" ]]; then
  echo "  No hay update disponible para ${CHANNEL}; se mantiene ${PREV_VERSION}."
elif [[ -n "${TAG}" ]]; then
  run_openclaw update --channel "${CHANNEL}" --tag "${TAG}" --yes --no-restart
else
  run_openclaw update --channel "${CHANNEL}" --yes --no-restart
fi

echo "[5/6] Verificaciones post-update..."
run_openclaw doctor || true
POST_VERSION="$(run_openclaw --version 2>/dev/null || echo unknown)"
echo "post_version=${POST_VERSION}" >> "${META_FILE}"

echo "[6/6] Reinicio recomendado del gateway"
echo "  pkill -f openclaw-gateway || true"
echo "  pkill -f \"openclaw gateway\" || true"
echo "  (o reinicia con tu start-openclaw.bat / start-openclaw-wsl.sh)"

cat <<EOF

✅ Update completado
  Versión previa: ${PREV_VERSION}
  Versión nueva : ${POST_VERSION}
  Backup        : ${BACKUP_TAR}

Rollback manual (si hiciera falta):
  pkill -f openclaw-gateway || true
  rm -rf /root/.openclaw
  tar -C /root -xzf "${BACKUP_TAR}"
  # reinstala versión previa de npm si fuese necesario

EOF
