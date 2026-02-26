#!/usr/bin/env bash
set -euo pipefail

# ========================================
# Backend selection: "lm-studio" or "llama-server"
# Override via env var or first argument:
#   USE_BACKEND=llama-server ./start-openclaw-wsl.sh
#   ./start-openclaw-wsl.sh llama-server
# ========================================
USE_BACKEND="${USE_BACKEND:-${1:-llama-server}}"

# llama-server settings
# NOTE: llama-server is launched from PowerShell (Windows), not from WSL.
# This script only checks that it is running before starting the gateway.
LLAMA_PORT=30000
LLAMA_HOST="host.docker.internal"  # Windows host from WSL

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WHISPER_PID=""
GATEWAY_PID=""

print_header() {
  echo "========================================"
  echo "  OpenClaw Startup Script (WSL)"
  echo "========================================"
  echo "  Backend: ${USE_BACKEND}"
  echo
}

sync_link() {
  # Link agent_sandbox_linked to the most recent main sandbox
  # Priority: WSL sandboxes first, then Windows sandboxes as fallback
  local link_path="${SCRIPT_DIR}/agent_sandbox_linked"
  local wsl_sandboxes="/root/.openclaw/sandboxes"
  local win_sandboxes="/mnt/c/Users/Raúl/.openclaw/sandboxes"
  local target=""

  # Find most recent agent-main-* sandbox (WSL first, then Windows)
  for sandboxes_dir in "${wsl_sandboxes}" "${win_sandboxes}"; do
    if [[ -d "${sandboxes_dir}" ]]; then
      target="$(find "${sandboxes_dir}" -maxdepth 1 -type d -name 'agent-main-*' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
      if [[ -n "${target}" ]]; then
        break
      fi
    fi
  done

  if [[ -z "${target}" ]]; then
    echo "[sync-link] No se encontro sandbox main para enlazar"
    return
  fi

  # Check if already pointing to the right target
  if [[ -L "${link_path}" ]]; then
    local current; current="$(readlink -f "${link_path}" 2>/dev/null)"
    local resolved; resolved="$(readlink -f "${target}" 2>/dev/null)"
    if [[ "${current}" == "${resolved}" ]]; then
      echo "[sync-link] agent_sandbox_linked ya apunta al sandbox actual"
      echo "[sync-link] -> ${target}"
      return
    fi
    rm -f "${link_path}"
  elif [[ -e "${link_path}" ]]; then
    local backup="${link_path}_backup_$(date +%Y%m%d-%H%M%S)"
    mv "${link_path}" "${backup}"
    echo "[sync-link] Carpeta existente movida a: ${backup}"
  fi

  ln -s "${target}" "${link_path}"
  echo "[sync-link] Symlink actualizado"
  echo "[sync-link] ${link_path} -> ${target}"
}

normalize_session_paths() {
  local sessions_json="/root/.openclaw/agents/main/sessions/sessions.json"
  if [[ ! -f "${sessions_json}" ]]; then
  return
  fi

  python3 - <<'PY'
import json, os
p='/root/.openclaw/agents/main/sessions/sessions.json'
base='/root/.openclaw/agents/main/sessions'
with open(p,'r',encoding='utf-8') as f:
  data=json.load(f)
changed=0
for _, value in data.items():
  if not isinstance(value, dict):
    continue
  session_file=value.get('sessionFile')
  session_id=value.get('sessionId')
  if not session_file:
    continue
  normalized=str(session_file).replace('\\','/')
  basename=os.path.basename(normalized)
  target=os.path.join(base, f"{session_id}.jsonl") if session_id else ""
  if not target or not os.path.exists(target):
    target=os.path.join(base, basename) if basename else ""
  if target and session_file != target:
    value['sessionFile']=target
    changed += 1
if changed:
  with open(p,'w',encoding='utf-8') as f:
    json.dump(data,f,ensure_ascii=False,indent=2)
print(f"[sessions] sessionFile paths normalizados: {changed}")
PY
}

sync_workspace_memory() {
  local win_memory="/mnt/c/Users/Raúl/.openclaw/workspace/memory"
  local wsl_memory="/root/.openclaw/workspace/memory"
  mkdir -p "${wsl_memory}"
  if [[ -d "${win_memory}" ]]; then
    cp -a "${win_memory}/." "${wsl_memory}/"
    echo "[memory] Sincronizada carpeta memory desde Windows"
  else
    echo "[memory] Aviso: no existe memory en Windows (${win_memory})"
  fi
}

sync_workspace_scripts() {
  local wsl_scripts="/root/.openclaw/workspace/scripts"
  local win_scripts="/mnt/c/Users/Raúl/.openclaw/workspace/scripts"
  local repo_scripts="${SCRIPT_DIR}/scripts"
  local win_deploy="/mnt/c/Users/Raúl/.openclaw/workspace/deploy_pages.py"

  mkdir -p "${wsl_scripts}"

  if [[ -d "${win_scripts}" ]]; then
    cp -a "${win_scripts}/." "${wsl_scripts}/"
    echo "[scripts] Sincronizada carpeta scripts desde Windows"
  elif [[ -d "${repo_scripts}" ]]; then
    cp -a "${repo_scripts}/." "${wsl_scripts}/"
    echo "[scripts] Sincronizada carpeta scripts desde repo"
  else
    echo "[scripts] Aviso: no existe origen de scripts"
  fi

  if [[ -f "${win_deploy}" ]]; then
    cp -f "${win_deploy}" "/root/.openclaw/workspace/deploy_pages.py"
    echo "[scripts] Sincronizado deploy_pages.py desde Windows"
  fi

  if [[ -f "/root/.openclaw/workspace/scripts/gh_pages_deploy.py" ]]; then
    cp -f "/root/.openclaw/workspace/scripts/gh_pages_deploy.py" "/root/.openclaw/workspace/gh_pages_deploy.py"
    echo "[scripts] Alias compatible creado: /root/.openclaw/workspace/gh_pages_deploy.py"
  fi
}

sync_skills() {
  # Sync installed skills (e.g. self-improvement) from Windows to WSL
  local win_skills="/mnt/c/Users/Raúl/.openclaw/skills"
  local wsl_skills="/root/.openclaw/skills"
  if [[ -d "${win_skills}" ]]; then
    mkdir -p "${wsl_skills}"
    cp -a "${win_skills}/." "${wsl_skills}/"
    echo "[skills] Sincronizadas skills instaladas desde Windows ($(ls -1 "${wsl_skills}" | wc -l) skills)"
  fi

  # Sync workspace skills (e.g. nano-banana-pro) from Windows to WSL
  local win_ws_skills="/mnt/c/Users/Raúl/.openclaw/workspace/skills"
  local wsl_ws_skills="/root/.openclaw/workspace/skills"
  if [[ -d "${win_ws_skills}" ]]; then
    mkdir -p "${wsl_ws_skills}"
    cp -a "${win_ws_skills}/." "${wsl_ws_skills}/"
    echo "[skills] Sincronizadas workspace skills desde Windows ($(ls -1 "${wsl_ws_skills}" | wc -l) skills)"
  fi
}

sync_workspace_all() {
  # Sync ALL workspace files from Windows → WSL (personality, identity, memory, etc.)
  local win_base="/mnt/c/Users/Raúl/.openclaw"
  local wsl_base="/root/.openclaw"

  # 1) Workspace root files (SOUL.md, IDENTITY.md, HEARTBEAT.md, AGENTS.md, TOOLS.md, etc.)
  local count=0
  for f in "${win_base}/workspace/"*.md "${win_base}/workspace/"*.py "${win_base}/workspace/"*.png "${win_base}/workspace/"*.html; do
    [[ -f "$f" ]] || continue
    local name; name="$(basename "$f")"
    cp -f "$f" "${wsl_base}/workspace/${name}"
    count=$((count + 1))
  done
  echo "[workspace] Sincronizados ${count} archivos raíz del workspace"

  # 2) Identity (device keys - needed for auth)
  if [[ -d "${win_base}/identity" ]]; then
    mkdir -p "${wsl_base}/identity"
    cp -a "${win_base}/identity/." "${wsl_base}/identity/"
    echo "[identity] Sincronizada identidad del dispositivo"
  fi

  # 3) Memory SQLite (persistent memory)
  if [[ -f "${win_base}/memory/main.sqlite" ]]; then
    mkdir -p "${wsl_base}/memory"
    cp -f "${win_base}/memory/main.sqlite" "${wsl_base}/memory/"
    echo "[memory] Sincronizada base de datos de memoria ($(du -h "${wsl_base}/memory/main.sqlite" | cut -f1))"
  fi

  # 4) Skills-docs (SKILL.md copies for quick access)
  if [[ -d "${win_base}/workspace/skills-docs" ]]; then
    mkdir -p "${wsl_base}/workspace/skills-docs"
    cp -a "${win_base}/workspace/skills-docs/." "${wsl_base}/workspace/skills-docs/"
    echo "[skills-docs] Sincronizados docs de skills"
  fi

  # 5) Canvas
  if [[ -d "${win_base}/canvas" ]]; then
    mkdir -p "${wsl_base}/canvas"
    cp -a "${win_base}/canvas/." "${wsl_base}/canvas/"
    echo "[canvas] Sincronizado canvas"
  fi

  # 6) Devices
  if [[ -d "${win_base}/devices" ]]; then
    mkdir -p "${wsl_base}/devices"
    cp -a "${win_base}/devices/." "${wsl_base}/devices/"
    echo "[devices] Sincronizados dispositivos"
  fi

  # 7) Exec approvals
  if [[ -f "${win_base}/exec-approvals.json" ]]; then
    cp -f "${win_base}/exec-approvals.json" "${wsl_base}/"
    echo "[exec-approvals] Sincronizado"
  fi

  # 8) Cron jobs
  if [[ -f "${win_base}/cron/jobs.json" ]]; then
    mkdir -p "${wsl_base}/cron"
    cp -f "${win_base}/cron/jobs.json" "${wsl_base}/cron/"
    cp -f "${win_base}/cron/jobs.json.bak" "${wsl_base}/cron/" 2>/dev/null
    [[ -d "${win_base}/cron/runs" ]] && cp -rf "${win_base}/cron/runs" "${wsl_base}/cron/"
    echo "[cron] Sincronizados cron jobs"
  fi
}

wait_for_docker() {
  echo "[1/4] Comprobando Docker Desktop..."
  if docker info >/dev/null 2>&1; then
    echo "[OK] Docker listo"
    echo
    return
  fi

  echo "[X] Docker no disponible. Intentando iniciar Docker Desktop..."
  /mnt/c/Windows/System32/cmd.exe /c start "" "C:\Program Files\Docker\Docker\Docker Desktop.exe" >/dev/null 2>&1 || true
  local waited=0
  local max_wait=60
  while (( waited < max_wait )); do
    sleep 2
    waited=$((waited + 2))
    if docker info >/dev/null 2>&1; then
      echo "[OK] Docker listo"
      echo
      return
    fi
    echo "  Esperando Docker... (${waited}/${max_wait}s)"
  done

  echo "[!] Docker no quedo listo a tiempo"
  echo
}

check_lm_studio() {
  echo "[2/4] Comprobando LM Studio (puerto 1234)..."
  local lm_url=""
  if curl -fsS --max-time 5 http://localhost:1234/v1/models >/tmp/openclaw-lmstudio.json 2>/dev/null; then
    lm_url="http://localhost:1234/v1"
  elif curl -fsS --max-time 5 http://host.docker.internal:1234/v1/models >/tmp/openclaw-lmstudio.json 2>/dev/null; then
    lm_url="http://host.docker.internal:1234/v1"
  fi

  if [[ -n "${lm_url}" ]]; then
    local model_count
    model_count="$(python3 - <<'PY'
import json
with open('/tmp/openclaw-lmstudio.json','r',encoding='utf-8') as f:
    data=json.load(f).get('data',[])
print(len(data))
PY
)"
    echo "[OK] LM Studio respondiendo (${model_count} modelo(s), endpoint: ${lm_url})"
  else
    echo "[!] LM Studio no responde desde WSL (probados localhost y host.docker.internal en puerto 1234)"
  fi
  echo
}

check_llama_server() {
  echo "[2/4] Verificando llama-server (debe estar corriendo en Windows)..."
  echo "  Endpoint: http://${LLAMA_HOST}:${LLAMA_PORT}"
  echo

  local waited=0
  local max_wait=30
  while (( waited < max_wait )); do
    if curl -fsS --max-time 3 "http://${LLAMA_HOST}:${LLAMA_PORT}/health" >/dev/null 2>&1; then
      echo "[OK] llama-server esta corriendo en ${LLAMA_HOST}:${LLAMA_PORT}"
      echo
      return 0
    fi
    sleep 2
    waited=$((waited + 2))
    printf "\r  Esperando llama-server... (%d/%ds)" "${waited}" "${max_wait}"
  done
  echo
  echo "[ERROR] llama-server no responde en ${LLAMA_HOST}:${LLAMA_PORT}"
  echo "  Asegurate de lanzar llama-server desde PowerShell antes de ejecutar este script."
  echo "  Usa: .\\start-openclaw.ps1 (desde Windows)"
  echo
  return 1
}

stop_llama_server() {
  # llama-server is managed by PowerShell, not WSL.
  # Nothing to stop here.
  true
}

start_whisper() {
  echo "[3/4] Iniciando servidor Whisper local..."
  local whisper_script="${SCRIPT_DIR}/whisper-server.py"
  if [[ ! -f "${whisper_script}" ]]; then
    echo "[!] whisper-server.py no encontrado en ${SCRIPT_DIR}"
    echo "    Transcripcion de voz no disponible"
    echo
    return
  fi

  if curl -fsS --max-time 2 http://localhost:8787/health >/dev/null 2>&1; then
    echo "[OK] Servidor Whisper ya esta corriendo"
    echo
    return
  fi

  nohup python3 "${whisper_script}" --model medium >/tmp/openclaw-whisper.log 2>&1 &
  WHISPER_PID="$!"
  sleep 2
  if curl -fsS --max-time 2 http://localhost:8787/health >/dev/null 2>&1; then
    echo "[OK] Servidor Whisper iniciado (PID: ${WHISPER_PID})"
  else
    echo "[!] Whisper iniciado pero sin health inmediata (PID: ${WHISPER_PID})"
    echo "    Revisa: /tmp/openclaw-whisper.log"
  fi
  echo
}

cleanup() {
  if [[ -n "${GATEWAY_PID}" ]] && kill -0 "${GATEWAY_PID}" >/dev/null 2>&1; then
    echo "[cleanup] Deteniendo OpenClaw Gateway (PID: ${GATEWAY_PID})..."
    kill -INT "${GATEWAY_PID}" >/dev/null 2>&1 || true
    wait "${GATEWAY_PID}" 2>/dev/null || true
  fi
  if [[ -n "${WHISPER_PID}" ]] && kill -0 "${WHISPER_PID}" >/dev/null 2>&1; then
    echo "[cleanup] Deteniendo servidor Whisper (PID: ${WHISPER_PID})..."
    kill "${WHISPER_PID}" >/dev/null 2>&1 || true
    echo "[OK] Servidor Whisper detenido"
  fi
  # Note: llama-server is managed by PowerShell on Windows, not stopped from WSL
}

patch_openclaw_backend() {
  # Patch openclaw.json to set the active model primary based on USE_BACKEND
  local config="/root/.openclaw/openclaw.json"
  local target_primary

  case "${USE_BACKEND}" in
    lm-studio)
      target_primary="lm-studio/qwen3.5-35b-a3b"
      ;;
    llama-server)
      target_primary="llama-server/qwen3.5-27b"
      ;;
    *)
      echo "[!] Backend desconocido: ${USE_BACKEND}"
      return 1
      ;;
  esac

  python3 - "${config}" "${target_primary}" <<'PY'
import json, sys
config_path, target = sys.argv[1], sys.argv[2]
with open(config_path, 'r', encoding='utf-8') as f:
    cfg = json.load(f)
current = cfg.get('agents',{}).get('defaults',{}).get('model',{}).get('primary','')
if current == target:
    print(f"[config] primary ya es: {current}")
else:
    cfg['agents']['defaults']['model']['primary'] = target
    with open(config_path, 'w', encoding='utf-8') as f:
        json.dump(cfg, f, ensure_ascii=False, indent=2)
    print(f"[config] primary cambiado: {current} -> {target}")
PY
}

ensure_browser_nosandbox() {
  # Chrome running as root on WSL needs --no-sandbox for CDP to work
  local config="/root/.openclaw/openclaw.json"
  python3 - "${config}" <<'PY'
import json, sys
config_path = sys.argv[1]
with open(config_path, 'r', encoding='utf-8') as f:
    cfg = json.load(f)
browser = cfg.setdefault('browser', {})
changed = False
if not browser.get('noSandbox'):
    browser['noSandbox'] = True
    changed = True
if changed:
    with open(config_path, 'w', encoding='utf-8') as f:
        json.dump(cfg, f, ensure_ascii=False, indent=2)
    print("[browser] noSandbox=true aplicado (requerido para Chrome en WSL root)")
else:
    print("[browser] noSandbox ya configurado")
PY
}

start_gateway() {
  echo "[4/4] Iniciando OpenClaw Gateway..."
  echo "  Canal: Telegram (bot Cocobot)"
  echo "  Backend: ${USE_BACKEND}"
  echo "  Modo: VERBOSE + TOOL LOGGING"
  echo "  Presiona Ctrl+C para detener"
  echo
  echo "========================================"
  echo

  export DEBUG="openclaw:*"
  export OPENCLAW_LOG_LEVEL="debug"
  export OPENCLAW_TOOL_LOGGING="true"
  export TZ="Europe/Madrid"
  export NODE_ENV="production"

  if [[ "${OPENCLAW_SKIP_GATEWAY:-0}" == "1" ]]; then
    echo "[dry-run] OPENCLAW_SKIP_GATEWAY=1, no se arranca gateway"
    return
  fi

  set +e
  openclaw gateway --verbose &
  GATEWAY_PID="$!"
  wait "${GATEWAY_PID}"
  local gateway_rc=$?
  GATEWAY_PID=""
  set -e
  return "${gateway_rc}"
}

trap cleanup EXIT INT TERM

print_header
sync_link
normalize_session_paths
sync_workspace_all
sync_workspace_memory
sync_workspace_scripts
sync_skills
wait_for_docker

case "${USE_BACKEND}" in
  lm-studio)
    check_lm_studio
    ;;
  llama-server)
    check_llama_server
    ;;
  *)
    echo "[!] Backend desconocido: ${USE_BACKEND}. Usa 'lm-studio' o 'llama-server'"
    exit 1
    ;;
esac

patch_openclaw_backend
ensure_browser_nosandbox
start_whisper
start_gateway
