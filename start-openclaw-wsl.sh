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
WHISPER_HOST="host.docker.internal"
POWERSHELL_EXE="/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SESSION_MARKER="/tmp/.openclaw-session-marker"
CLEANUP_DONE=0
WHISPER_PID=""
GATEWAY_PID=""
WHISPER_MODE=""
WIN_WHISPER_PID=""

print_header() {
  echo "========================================"
  echo "  OpenClaw Startup Script (WSL)"
  echo "========================================"
  echo "  Backend: ${USE_BACKEND}"
  echo
}

sync_link() {
  # Keep the Windows-managed agent_sandbox_linked junction intact.
  # The desktop PowerShell launcher already refreshes it using sync-agent-sandbox-link.ps1.
  # Replacing it here with a Linux symlink breaks Windows Explorer visibility.
  local link_path="${SCRIPT_DIR}/agent_sandbox_linked"

  if [[ -e "${link_path}" || -L "${link_path}" ]]; then
    echo "[sync-link] Conservando agent_sandbox_linked gestionado desde Windows"
    return
  fi

  echo "[sync-link] Aviso: agent_sandbox_linked no existe aun; el launcher de Windows debe recrearlo"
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

  local repo_comfyui_skill="${SCRIPT_DIR}/agent_sandbox_linked/skills/comfyui-local"
  if [[ -d "${repo_comfyui_skill}" ]]; then
    mkdir -p "${win_ws_skills}/comfyui-local" "${wsl_ws_skills}/comfyui-local"
    cp -a "${repo_comfyui_skill}/." "${win_ws_skills}/comfyui-local/"
    cp -a "${repo_comfyui_skill}/." "${wsl_ws_skills}/comfyui-local/"
    echo "[skills] comfyui-local actualizado desde repo a Windows y WSL"
  fi
}

sync_agent_sandbox() {
  # Targeted bidirectional sync between agent_sandbox_linked (developer view)
  # and the container workspace bind-mount (/root/.openclaw/workspace).
  # Syncs root files (text + media) and the skills/ & scripts/ directories.
  local sandbox="${SCRIPT_DIR}/agent_sandbox_linked"
  local wsl_ws="/root/.openclaw/workspace"

  if [[ ! -d "${sandbox}" ]]; then
    echo "[agent-sandbox] agent_sandbox_linked no existe, saltando sync"
    return
  fi

  mkdir -p "${wsl_ws}"
  local count=0

  # --- Root files: bidirectional, newest wins ---
  # Extensions: text (.md .py) + media (.png .mp3 .flac .mp4 .html .wav)
  local exts="md py png mp3 flac mp4 html wav"
  # 1. Container → sandbox (Cocobot's changes)
  for ext in $exts; do
    for f in "${wsl_ws}"/*.${ext}; do
      [[ -f "$f" ]] || continue
      local name; name="$(basename "$f")"
      local target="${sandbox}/${name}"
      if [[ ! -f "${target}" ]] || [[ "$f" -nt "${target}" ]]; then
        cp -f "$f" "${target}" 2>/dev/null && count=$((count + 1))
      fi
    done
  done
  # 2. Sandbox → container (developer's changes, wins on tie)
  for ext in $exts; do
    for f in "${sandbox}"/*.${ext}; do
      [[ -f "$f" ]] || continue
      local name; name="$(basename "$f")"
      local target="${wsl_ws}/${name}"
      if [[ ! -f "${target}" ]] || [[ "$f" -nt "${target}" ]]; then
        cp -f "$f" "${target}" 2>/dev/null && count=$((count + 1))
      fi
    done
  done

  # --- Skills directory: use cp -ru (only copy if newer) ---
  if [[ -d "${wsl_ws}/skills" ]]; then
    cp -ru "${wsl_ws}/skills/." "${sandbox}/skills/" 2>/dev/null || true
  fi
  if [[ -d "${sandbox}/skills" ]]; then
    cp -ru "${sandbox}/skills/." "${wsl_ws}/skills/" 2>/dev/null || true
  fi

  # --- Scripts directory ---
  if [[ -d "${wsl_ws}/scripts" ]]; then
    cp -ru "${wsl_ws}/scripts/." "${sandbox}/scripts/" 2>/dev/null || true
  fi
  if [[ -d "${sandbox}/scripts" ]]; then
    cp -ru "${sandbox}/scripts/." "${wsl_ws}/scripts/" 2>/dev/null || true
  fi

  echo "[agent-sandbox] Sincronizado (${count} archivos raíz + skills + scripts)"
}

sync_agent_sandbox_fast() {
  # Fast incremental sync: only files modified DURING this session.
  # Uses the session marker timestamp to avoid full-tree traversal over /mnt/c/.
  local sandbox="${SCRIPT_DIR}/agent_sandbox_linked"
  local wsl_ws="/root/.openclaw/workspace"

  if [[ ! -d "${sandbox}" ]]; then
    echo "[agent-sandbox] agent_sandbox_linked no existe, saltando sync"
    return
  fi

  if [[ ! -f "${SESSION_MARKER}" ]]; then
    # No marker — fall back to full sync
    sync_agent_sandbox
    return
  fi

  local count=0

  # --- Root files: only those newer than session start ---
  local exts="md py png mp3 flac mp4 html wav"
  for ext in $exts; do
    while IFS= read -r -d '' f; do
      local name; name="$(basename "$f")"
      cp -f "$f" "${sandbox}/${name}" 2>/dev/null && count=$((count + 1))
    done < <(find "${wsl_ws}" -maxdepth 1 -name "*.${ext}" -newer "${SESSION_MARKER}" -print0 2>/dev/null)
    while IFS= read -r -d '' f; do
      local name; name="$(basename "$f")"
      cp -f "$f" "${wsl_ws}/${name}" 2>/dev/null && count=$((count + 1))
    done < <(find "${sandbox}" -maxdepth 1 -name "*.${ext}" -newer "${SESSION_MARKER}" -print0 2>/dev/null)
  done

  # --- Skills: only changed files (find -newer avoids full stat traversal) ---
  if [[ -d "${wsl_ws}/skills" ]]; then
    while IFS= read -r -d '' f; do
      local rel="${f#${wsl_ws}/skills/}"
      mkdir -p "${sandbox}/skills/$(dirname "${rel}")" 2>/dev/null
      cp -f "$f" "${sandbox}/skills/${rel}" 2>/dev/null && count=$((count + 1))
    done < <(find "${wsl_ws}/skills" -type f -newer "${SESSION_MARKER}" -print0 2>/dev/null)
  fi
  if [[ -d "${sandbox}/skills" ]]; then
    while IFS= read -r -d '' f; do
      local rel="${f#${sandbox}/skills/}"
      mkdir -p "${wsl_ws}/skills/$(dirname "${rel}")" 2>/dev/null
      cp -f "$f" "${wsl_ws}/skills/${rel}" 2>/dev/null && count=$((count + 1))
    done < <(find "${sandbox}/skills" -type f -newer "${SESSION_MARKER}" -print0 2>/dev/null)
  fi

  # --- Scripts: same pattern ---
  if [[ -d "${wsl_ws}/scripts" ]]; then
    while IFS= read -r -d '' f; do
      local rel="${f#${wsl_ws}/scripts/}"
      mkdir -p "${sandbox}/scripts/$(dirname "${rel}")" 2>/dev/null
      cp -f "$f" "${sandbox}/scripts/${rel}" 2>/dev/null && count=$((count + 1))
    done < <(find "${wsl_ws}/scripts" -type f -newer "${SESSION_MARKER}" -print0 2>/dev/null)
  fi
  if [[ -d "${sandbox}/scripts" ]]; then
    while IFS= read -r -d '' f; do
      local rel="${f#${sandbox}/scripts/}"
      mkdir -p "${wsl_ws}/scripts/$(dirname "${rel}")" 2>/dev/null
      cp -f "$f" "${wsl_ws}/scripts/${rel}" 2>/dev/null && count=$((count + 1))
    done < <(find "${sandbox}/scripts" -type f -newer "${SESSION_MARKER}" -print0 2>/dev/null)
  fi

  echo "[agent-sandbox] Sync rápido: ${count} archivos modificados esta sesión"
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

  # 8) Cron jobs — WSL is the sole source of truth (gateway writes here).
  #    No sync from Windows; the gateway manages /root/.openclaw/cron/ directly.
  mkdir -p "${wsl_base}/cron"
  local job_count
  job_count="$(python3 -c "import json,sys;print(len(json.load(open('${wsl_base}/cron/jobs.json')).get('jobs',[])))" 2>/dev/null || echo 0)"
  echo "[cron] WSL store: ${job_count} jobs (no sync desde Windows)"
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

windows_whisper_runtime_ready() {
  /mnt/c/Windows/System32/cmd.exe /c py -3.12 -c "import faster_whisper" >/dev/null 2>&1
}

whisper_health_ready() {
  curl -fsS --max-time 2 "http://localhost:8787/health" >/dev/null 2>&1 || \
  curl -fsS --max-time 2 "http://${WHISPER_HOST}:8787/health" >/dev/null 2>&1
}

wsl_whisper_runtime_ready() {
  if python3 -c "import faster_whisper" >/dev/null 2>&1; then
    return 0
  fi

  return 1
}

ensure_whisper_python_deps() {
  if wsl_whisper_runtime_ready; then
    return 0
  fi

  echo "[whisper] Instalando dependencia faltante: faster-whisper..."
  python3 -m pip install --user --upgrade faster-whisper >/tmp/openclaw-whisper-install.log 2>&1 || {
    echo "[!] No se pudo instalar faster-whisper"
    echo "    Revisa: /tmp/openclaw-whisper-install.log"
    return 1
  }

  python3 -c "import faster_whisper" >/dev/null 2>&1 || {
    echo "[!] faster-whisper sigue sin estar disponible tras la instalación"
    echo "    Revisa: /tmp/openclaw-whisper-install.log"
    return 1
  }
}

start_whisper() {
  echo "[3/4] Iniciando servidor Whisper local..."
  local whisper_script="${SCRIPT_DIR}/whisper-server.py"
  local win_whisper_script=""
  if [[ ! -f "${whisper_script}" ]]; then
    echo "[!] whisper-server.py no encontrado en ${SCRIPT_DIR}"
    echo "    Transcripcion de voz no disponible"
    echo
    return
  fi

  if whisper_health_ready; then
    echo "[OK] Servidor Whisper ya esta corriendo"
    echo
    return
  fi

  if wsl_whisper_runtime_ready; then
    nohup python3 "${whisper_script}" --model medium >/tmp/openclaw-whisper.log 2>&1 &
    WHISPER_PID="$!"
    WHISPER_MODE="wsl"
  elif windows_whisper_runtime_ready; then
    win_whisper_script="$(wslpath -w "${whisper_script}")"
    WIN_WHISPER_PID="$("${POWERSHELL_EXE}" -NoProfile -Command "\$p = Start-Process py -ArgumentList @('-3.12','${win_whisper_script}','--model','medium') -WindowStyle Hidden -PassThru; \$p.Id" | tr -d '\r')"
    WHISPER_MODE="windows"
  elif ensure_whisper_python_deps; then
    nohup python3 "${whisper_script}" --model medium >/tmp/openclaw-whisper.log 2>&1 &
    WHISPER_PID="$!"
    WHISPER_MODE="wsl"
  else
    echo "    Transcripcion de voz no disponible"
    echo
    return
  fi

  sleep 2
  if whisper_health_ready; then
    if [[ "${WHISPER_MODE}" == "windows" ]]; then
      echo "[OK] Servidor Whisper iniciado con Python de Windows (PID: ${WIN_WHISPER_PID})"
    else
      echo "[OK] Servidor Whisper iniciado (PID: ${WHISPER_PID})"
    fi
  else
    if [[ "${WHISPER_MODE}" == "windows" ]]; then
      echo "[!] Whisper lanzado con Python de Windows pero sin health inmediata"
    else
      echo "[!] Whisper iniciado pero sin health inmediata (PID: ${WHISPER_PID})"
      echo "    Revisa: /tmp/openclaw-whisper.log"
    fi
  fi
  echo
}

cleanup() {
  # Guard against running twice (INT fires cleanup, then EXIT fires it again)
  if [[ "${CLEANUP_DONE}" -eq 1 ]]; then
    return
  fi
  CLEANUP_DONE=1

  if [[ -n "${GATEWAY_PID}" ]] && kill -0 "${GATEWAY_PID}" >/dev/null 2>&1; then
    echo "[cleanup] Deteniendo OpenClaw Gateway (PID: ${GATEWAY_PID})..."
    kill -INT "${GATEWAY_PID}" >/dev/null 2>&1 || true
    wait "${GATEWAY_PID}" 2>/dev/null || true
  fi
  if [[ -n "${WIN_WHISPER_PID}" ]]; then
    echo "[cleanup] Deteniendo servidor Whisper de Windows (PID: ${WIN_WHISPER_PID})..."
    "${POWERSHELL_EXE}" -NoProfile -Command "Stop-Process -Id ${WIN_WHISPER_PID} -Force -ErrorAction SilentlyContinue" >/dev/null 2>&1 || true
    echo "[OK] Servidor Whisper de Windows detenido"
  fi
  if [[ -n "${WHISPER_PID}" ]] && kill -0 "${WHISPER_PID}" >/dev/null 2>&1; then
    echo "[cleanup] Deteniendo servidor Whisper (PID: ${WHISPER_PID})..."
    kill "${WHISPER_PID}" >/dev/null 2>&1 || true
    echo "[OK] Servidor Whisper detenido"
  fi
  # Note: llama-server is managed by PowerShell on Windows, not stopped from WSL

  # Final sync: only files changed during this session (fast, avoids full /mnt/c/ traversal)
  echo "[cleanup] Sincronizando cambios de esta sesión..."
  sync_agent_sandbox_fast 2>/dev/null || true

  # Exit cleanly so Windows Terminal doesn't show "press Ctrl+D / Enter to restart"
  exit 0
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

patch_cron_no_catchup_on_start() {
  # Prevent cron from auto-running missed jobs on gateway startup.
  # Scheduled runs at their normal time are kept intact.
  python3 - <<'PY'
from pathlib import Path
import glob

old = 'await runMissedJobs(state, { skipJobIds: startupInterruptedJobIds });'
new = 'if (process.env.OPENCLAW_CRON_RUN_MISSED_ON_START == "1") await runMissedJobs(state, { skipJobIds: startupInterruptedJobIds });'

patched = 0
already = 0
for file_path in sorted(glob.glob('/usr/lib/node_modules/openclaw/dist/gateway-cli-*.js')):
    path = Path(file_path)
    text = path.read_text(encoding='utf-8')
    if new in text:
        already += 1
        continue
    if old in text:
        path.write_text(text.replace(old, new, 1), encoding='utf-8')
        patched += 1

print(f"[cron] catch-up startup patch: patched={patched} already={already}")
PY
}

ensure_pages_token_alias() {
  # Keep compatibility with tools/scripts expecting GH_PAGES_TOKEN
  local config="/root/.openclaw/openclaw.json"
  python3 - "${config}" <<'PY'
import json, sys
config_path = sys.argv[1]
with open(config_path, 'r', encoding='utf-8') as f:
  cfg = json.load(f)
env = cfg.setdefault('agents', {}).setdefault('defaults', {}).setdefault('sandbox', {}).setdefault('docker', {}).setdefault('env', {})
changed = False
if ('GH_PAGES_TOKEN' not in env) and ('GH_PAGES_TKN' in env):
  env['GH_PAGES_TOKEN'] = env['GH_PAGES_TKN']
  changed = True
if changed:
  with open(config_path, 'w', encoding='utf-8') as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
  print("[config] GH_PAGES_TOKEN alias creado desde GH_PAGES_TKN")
else:
  print("[config] GH_PAGES_TOKEN alias ya OK")
PY
}

ensure_standard_api_env_aliases() {
  # Keep compatibility with older scripts/skills that still expect *_KEY / *_TOKEN names.
  local config="/root/.openclaw/openclaw.json"
  python3 - "${config}" <<'PY'
import json, sys

config_path = sys.argv[1]
with open(config_path, 'r', encoding='utf-8') as f:
  cfg = json.load(f)

docker = cfg.setdefault('agents', {}).setdefault('defaults', {}).setdefault('sandbox', {}).setdefault('docker', {})
agent_defaults = cfg.setdefault('agents', {}).setdefault('defaults', {})
env = docker.setdefault('env', {})
skills = cfg.setdefault('skills', {}).setdefault('entries', {})
allow = cfg.setdefault('tools', {}).setdefault('sandbox', {}).setdefault('tools', {}).setdefault('allow', [])

changed = []

if agent_defaults.get('thinkingDefault') != 'high':
  agent_defaults['thinkingDefault'] = 'high'
  changed.append('agents.defaults.thinkingDefault=high')

def alias_from_env(target, source):
  if target not in env and source in env and env[source]:
    env[target] = env[source]
    changed.append(f"{target}<-{source}")

def alias_from_skill_env(skill_id, target):
  skill_entry = skills.get(skill_id) or {}
  skill_env = skill_entry.get('env') or {}
  value = skill_env.get(target) or skill_entry.get('apiKey')
  if target not in env and value:
    env[target] = value
    changed.append(f"{target}<-skills.{skill_id}")

alias_from_env('OPENCLAW_TOKEN', 'OPENCLAW_TKN')
alias_from_env('GH_TOKEN', 'GH_TKN')
alias_from_env('HA_TOKEN', 'HA_TKN')
alias_from_env('GEMINI_API_KEY', 'GEMINI_CRED')
alias_from_env('GOOGLE_PLACES_API_KEY', 'GOOGLE_PLACES_CRED')
alias_from_skill_env('nano-banana-pro', 'GEMINI_API_KEY')
alias_from_skill_env('goplaces', 'GOOGLE_PLACES_API_KEY')

if 'OPENCLAW_COMFYUI_LOCAL_BROKER_URL' not in env:
  env['OPENCLAW_COMFYUI_LOCAL_BROKER_URL'] = 'http://host.docker.internal:8791'
  changed.append('env.OPENCLAW_COMFYUI_LOCAL_BROKER_URL')

if 'OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS' not in env:
  env['OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS'] = '900'
  changed.append('env.OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS')

setup_command = docker.get('setupCommand', '')
if 'google-genai' not in setup_command:
  if 'Pillow fpdf2' in setup_command:
    docker['setupCommand'] = setup_command.replace('Pillow fpdf2', 'Pillow google-genai fpdf2', 1)
  elif 'Pillow static-ffmpeg' in setup_command:
    docker['setupCommand'] = setup_command.replace('Pillow static-ffmpeg', 'Pillow google-genai static-ffmpeg', 1)
  else:
    docker['setupCommand'] = setup_command + ' && pip install -q google-genai'
  changed.append('setupCommand:+google-genai')

skill_entry = skills.setdefault('nano-banana-pro', {})
skill_env = skill_entry.setdefault('env', {})
if 'GEMINI_API_KEY' not in skill_env and env.get('GEMINI_API_KEY'):
  skill_env['GEMINI_API_KEY'] = env['GEMINI_API_KEY']
  changed.append('skills.nano-banana-pro.env.GEMINI_API_KEY')
if 'apiKey' not in skill_entry and env.get('GEMINI_API_KEY'):
  skill_entry['apiKey'] = env['GEMINI_API_KEY']
  changed.append('skills.nano-banana-pro.apiKey')

local_skill = skills.setdefault('comfyui-local', {})
local_skill_env = local_skill.setdefault('env', {})
if 'OPENCLAW_COMFYUI_LOCAL_BROKER_URL' not in local_skill_env and env.get('OPENCLAW_COMFYUI_LOCAL_BROKER_URL'):
  local_skill_env['OPENCLAW_COMFYUI_LOCAL_BROKER_URL'] = env['OPENCLAW_COMFYUI_LOCAL_BROKER_URL']
  changed.append('skills.comfyui-local.env.OPENCLAW_COMFYUI_LOCAL_BROKER_URL')
if 'OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS' not in local_skill_env and env.get('OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS'):
  local_skill_env['OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS'] = env['OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS']
  changed.append('skills.comfyui-local.env.OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS')

if 'comfyui-local' not in allow:
  allow.append('comfyui-local')
  changed.append('tools.sandbox.tools.allow:+comfyui-local')

if 'comfyui-local' in allow and 'nano-banana-pro' in allow:
  comfy_index = allow.index('comfyui-local')
  nano_index = allow.index('nano-banana-pro')
  if comfy_index > nano_index:
    allow.insert(nano_index, allow.pop(comfy_index))
    changed.append('tools.sandbox.tools.allow:prefer-comfyui-local')

if changed:
  with open(config_path, 'w', encoding='utf-8') as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
  print('[config] aliases/skills/image deps reparados: ' + ', '.join(changed))
else:
  print('[config] aliases/skills/image deps ya OK')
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
  export OPENAI_API_KEY="local"  # Dummy key for local whisper-server (host.docker.internal:8787)
  export OPENAI_BASE_URL="http://${WHISPER_HOST}:8787/v1"  # Route OpenAI audio API to local whisper-server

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
sync_agent_sandbox
touch "${SESSION_MARKER}"  # Mark session start for fast cleanup sync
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
patch_cron_no_catchup_on_start
ensure_pages_token_alias
ensure_standard_api_env_aliases
ensure_browser_nosandbox
start_whisper
start_gateway
