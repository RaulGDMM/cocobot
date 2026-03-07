#!/usr/bin/env bash
set -euo pipefail

# Safe updater for OpenClaw on WSL
# - Creates full state backup first
# - Runs native `openclaw update` flow
# - Keeps rollback instructions and metadata

CHANNEL="${1:-stable}"
TAG="${2:-}"

if [[ "${CHANNEL}" != "stable" && "${CHANNEL}" != "beta" && "${CHANNEL}" != "dev" ]]; then
  echo "Uso: $0 [stable|beta|dev] [optional-tag-or-version]"
  exit 1
fi

TS="$(date +%Y%m%d-%H%M%S)"
STATE_DIR="/root/.openclaw"
BACKUP_ROOT="${STATE_DIR}/backups/update-${TS}"
BACKUP_TAR="${BACKUP_ROOT}/openclaw-state.tar.gz"
META_FILE="${BACKUP_ROOT}/meta.txt"

mkdir -p "${BACKUP_ROOT}"

echo "[1/6] Capturando estado previo..."
PREV_VERSION="$(openclaw --version 2>/dev/null || echo unknown)"
echo "pre_version=${PREV_VERSION}" > "${META_FILE}"
echo "channel=${CHANNEL}" >> "${META_FILE}"
echo "tag=${TAG}" >> "${META_FILE}"
echo "timestamp=${TS}" >> "${META_FILE}"

echo "[2/6] Backup completo de ${STATE_DIR}..."
tar -C /root -czf "${BACKUP_TAR}" .openclaw
cp -f /root/.openclaw/openclaw.json "${BACKUP_ROOT}/openclaw.json.pre" 2>/dev/null || true
cp -f /root/.openclaw/cron/jobs.json "${BACKUP_ROOT}/jobs.json.pre" 2>/dev/null || true

echo "[3/6] Estado de update (dry-run)..."
if [[ -n "${TAG}" ]]; then
  openclaw update --channel "${CHANNEL}" --tag "${TAG}" --dry-run --yes --no-restart || true
else
  openclaw update --channel "${CHANNEL}" --dry-run --yes --no-restart || true
fi

echo "[4/6] Aplicando update real..."
if [[ -n "${TAG}" ]]; then
  openclaw update --channel "${CHANNEL}" --tag "${TAG}" --yes --no-restart
else
  openclaw update --channel "${CHANNEL}" --yes --no-restart
fi

echo "[5/6] Verificaciones post-update..."
POST_VERSION="$(openclaw --version 2>/dev/null || echo unknown)"
echo "post_version=${POST_VERSION}" >> "${META_FILE}"
openclaw doctor || true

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
