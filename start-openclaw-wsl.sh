#!/usr/bin/env bash
set -euo pipefail

USE_BACKEND="lm-studio"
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
  local sync_script="${SCRIPT_DIR}/sync-agent-sandbox-link.ps1"
  local pwsh="/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe"
  if [[ -f "${sync_script}" && -x "${pwsh}" ]]; then
    "${pwsh}" -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "${sync_script}")" >/dev/null 2>&1 || \
      echo "[sync-link] Aviso: no se pudo sincronizar agent_sandbox_linked"
  fi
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
}

start_gateway() {
  echo "[4/4] Iniciando OpenClaw Gateway..."
  echo "  Canal: Telegram (bot Cocobot)"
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
sync_workspace_memory
sync_workspace_scripts
sync_skills
wait_for_docker
if [[ "${USE_BACKEND}" == "lm-studio" ]]; then
  check_lm_studio
fi
start_whisper
start_gateway
