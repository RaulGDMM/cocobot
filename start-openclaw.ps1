# OpenClaw Startup Script
# ---- CONFIGURACION ----
# Backend de modelo: "lm-studio" o "llama-server"
$useBackend = "llama-server"
# -----------------------

# Auto-relaunch inside Windows Terminal so all services open as tabs
if (-not $env:WT_SESSION) {
    $wtExe = Get-Command wt.exe -ErrorAction SilentlyContinue
    if ($wtExe) {
        $scriptPath = $MyInvocation.MyCommand.Path
        wt.exe new-tab --title "OpenClaw Startup" -- powershell.exe -ExecutionPolicy Bypass -NoExit -File $scriptPath
        exit
    }
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  OpenClaw Startup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Backend: $useBackend" -ForegroundColor Gray
Write-Host ""

$brokerPort = 8791
$brokerProcess = $null

# Windows Terminal detected (guaranteed after auto-relaunch above)
$useWTTabs = $null -ne $env:WT_SESSION
if ($useWTTabs) {
    Write-Host "  Windows Terminal: los servicios se abriran en pestanas" -ForegroundColor DarkCyan
} else {
    Write-Host "  Terminal clasica: los servicios se abriran en ventanas separadas" -ForegroundColor DarkCyan
}
Write-Host ""

# Keep linked workspace synced with the latest main sandbox
try {
    $syncScript = Join-Path $PSScriptRoot "sync-agent-sandbox-link.ps1"
    if (Test-Path $syncScript) {
        & $syncScript | Out-Null
    }
} catch {
    Write-Host "[sync-link] Aviso: no se pudo sincronizar agent_sandbox_linked ($($_.Exception.Message))" -ForegroundColor Yellow
}

# --- Helper: warm-up ---

function Invoke-LlamaWarmup {
    param([int]$Port = 8086)
    # Send a minimal completion request to force the router to load the model into VRAM.
    # Without this, the model only loads on first real user message (lazy loading).
    Write-Host "  Forzando carga del modelo en VRAM (warm-up)..." -ForegroundColor Gray
    try {
        $models = Invoke-RestMethod -Uri "http://localhost:${Port}/v1/models" -Method Get -TimeoutSec 10
        # Skip "default" alias and draft/small models — pick the main model
        $modelId = ($models.data | Where-Object { $_.id -ne "default" -and $_.id -notmatch "draft" } | Select-Object -First 1).id
        if (-not $modelId) { $modelId = ($models.data | Where-Object { $_.id -ne "default" } | Select-Object -First 1).id }
        if (-not $modelId) { $modelId = $models.data[0].id }
    } catch {
        $modelId = "qwen3-coder-next"
    }
    Write-Host "  Modelo: $modelId" -ForegroundColor Gray
    $warmupBody = @{
        model = $modelId
        messages = @(@{ role = "user"; content = "hi" })
        max_tokens = 1
        temperature = 0
        stream = $false
    } | ConvertTo-Json -Depth 3
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $null = Invoke-RestMethod -Uri "http://localhost:${Port}/v1/chat/completions" -Method POST -Body $warmupBody -ContentType "application/json" -TimeoutSec 300
        $sw.Stop()
        Write-Host "  Modelo cargado en VRAM ($([math]::Round($sw.Elapsed.TotalSeconds, 1))s)" -ForegroundColor Gray
    } catch {
        $sw.Stop()
        Write-Host "  Warm-up fallo: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

# 1. Comprobar y arrancar Docker Desktop
Write-Host "[1/4] Comprobando Docker Desktop..." -ForegroundColor Yellow
$dockerProcess = Get-Process "Docker Desktop" -ErrorAction SilentlyContinue

if ($dockerProcess) {
    Write-Host "[OK] Docker Desktop ya esta corriendo (PID: $($dockerProcess.Id))" -ForegroundColor Green
}
else {
    Write-Host "[X] Docker Desktop no esta corriendo. Iniciando..." -ForegroundColor Red
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe" -WindowStyle Normal
    Write-Host "  Esperando a que Docker Desktop inicie..." -ForegroundColor Yellow
    $maxWait = 60
    $waited = 0
    $dockerReady = $false
    while ($waited -lt $maxWait) {
        Start-Sleep -Seconds 2
        $waited += 2
        $null = docker info 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "[OK] Docker Desktop esta listo" -ForegroundColor Green
            $dockerReady = $true
            break
        }
        Write-Host "  Esperando... ($waited/$maxWait segundos)" -ForegroundColor Gray
    }
    if (-not $dockerReady) {
        Write-Host "[!] Docker Desktop tardo demasiado en iniciar" -ForegroundColor Red
    }
}

Write-Host ""

# 2. Comprobar backend de modelo
if ($useBackend -eq "lm-studio") {
    Write-Host "[2/4] Comprobando LM Studio (puerto 1234)..." -ForegroundColor Yellow
    $lmStudioPort = 1234
    $lmStudioReady = $false
    try {
        $models = Invoke-RestMethod -Uri "http://localhost:${lmStudioPort}/v1/models" -Method Get -TimeoutSec 5 -ErrorAction Stop
        $modelCount = $models.data.Count
        $primaryModel = ($models.data | Where-Object { $_.id -match 'qwen3\.5' } | Select-Object -First 1).id
        if (-not $primaryModel) { $primaryModel = $models.data[0].id }
        Write-Host "[OK] LM Studio respondiendo ($modelCount modelo(s) cargados, principal: $primaryModel)" -ForegroundColor Green
        $lmStudioReady = $true
    } catch {
        Write-Host "[!] LM Studio no responde en puerto $lmStudioPort" -ForegroundColor Red
        Write-Host "    Asegurate de que LM Studio esta corriendo con el modelo cargado" -ForegroundColor Yellow
        Write-Host "    Modelo esperado: qwen3.5-27b (Qwen 3.5 27B - vision + reasoning)" -ForegroundColor Yellow
    }
}
else {
    # --- Backend: llama-server (Qwen 3.5 27B Q4_K_M) ---
    Write-Host "[2/4] Comprobando llama-server (Qwen 3.5 27B)..." -ForegroundColor Yellow
    $llamaServerExe  = Join-Path $PSScriptRoot "llama-cpp\llama-server.exe"
    $modelFile       = Join-Path $PSScriptRoot "models\qwen35-27b\Qwen3.5-27B-UD-Q4_K_XL.gguf"
    $mmProjFile      = Join-Path $PSScriptRoot "models\qwen35-27b\mmproj-BF16.gguf"
    $llamaPort       = 30000

    if (-not (Test-Path $llamaServerExe)) {
        Write-Host "[!] No se encuentra llama-server.exe" -ForegroundColor Red
        Write-Host "    Ruta: $llamaServerExe" -ForegroundColor Yellow
    }
    elseif (-not (Test-Path $modelFile)) {
        Write-Host "[!] No se encuentra el modelo GGUF" -ForegroundColor Red
        Write-Host "    Ruta: $modelFile" -ForegroundColor Yellow
    }
    else {
        $llamaRunning = $false
        try { $null = Invoke-RestMethod -Uri "http://localhost:${llamaPort}/health" -Method Get -TimeoutSec 3 -ErrorAction Stop; $llamaRunning = $true } catch {}

        if ($llamaRunning) {
            Write-Host "[OK] llama-server ya esta corriendo en puerto $llamaPort" -ForegroundColor Green
        }
        else {
            Write-Host "[X] llama-server no esta corriendo. Iniciando..." -ForegroundColor Red
            Write-Host "  Modelo: Qwen3.5-27B-UD-Q4_K_XL (17.6 GB, vision, Unsloth Dynamic 2.0)" -ForegroundColor Gray
            Write-Host "  llama.cpp: b8213 (CUDA 13.1)" -ForegroundColor Gray
            Write-Host "  Contexto: 131072 tokens (unified KV f16, 1 slot)" -ForegroundColor Gray
            Write-Host "  Flash attention: on, KV cache: f16, ctx-checkpoints: 32, no-mmap" -ForegroundColor Gray
            $chatTemplateFile = Join-Path $PSScriptRoot "models\qwen35-27b\chat-template.jinja"
            $llamaLogFile = Join-Path $PSScriptRoot "llama-server.log"
            $slotCachePath = Join-Path $PSScriptRoot "slot-cache"
            if (-not (Test-Path $slotCachePath)) { New-Item -ItemType Directory -Path $slotCachePath -Force | Out-Null }
            $llamaArgs = @(
                "--model",               $modelFile,
                "--mmproj",              $mmProjFile,
                "--chat-template-file",  $chatTemplateFile,
                "--ctx-size",            "131072",
                "--slot-save-path",      $slotCachePath,
                "--parallel",            "1",
                "--n-gpu-layers",        "99",
                "--flash-attn",          "on",
                "--batch-size",          "2048",
                "--ubatch-size",         "2048",
                "--no-mmap",
                "--host",                "0.0.0.0",
                "--port",                $llamaPort,
                "--kv-unified",
                "--cont-batching",
                "--ctx-checkpoints",     "32",
                "--log-file",            $llamaLogFile
            )
            if ($useWTTabs) {
                # Wrap with "cmd /c ... & exit 0" so the tab auto-closes when killed
                $llamaCmd = ((@($llamaServerExe) + $llamaArgs) | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join ' '
                wt.exe -w 0 new-tab --title "llama-server :$llamaPort" -- cmd /c "$llamaCmd & exit 0"
            } else {
                Start-Process $llamaServerExe -ArgumentList $llamaArgs -WindowStyle Minimized
            }
            Write-Host "  Esperando a que llama-server inicie..." -ForegroundColor Yellow
            $maxWait = 120
            $waited = 0
            $llamaReady = $false
            while ($waited -lt $maxWait) {
                Start-Sleep -Seconds 3
                $waited += 3
                try {
                    $null = Invoke-RestMethod -Uri "http://localhost:${llamaPort}/health" -Method Get -TimeoutSec 3 -ErrorAction Stop
                    $llamaReady = $true
                    break
                } catch {}
                Write-Host "  Cargando modelo... ($waited/$maxWait segundos)" -ForegroundColor Gray
            }
            if ($llamaReady) {
                Write-Host "[OK] llama-server listo (puerto $llamaPort)" -ForegroundColor Green
                Write-Host "  Log: $llamaLogFile" -ForegroundColor Gray
                Invoke-LlamaWarmup -Port $llamaPort
            }
            else {
                Write-Host "[!] llama-server puede seguir cargando el modelo" -ForegroundColor Yellow
            }
        }
    }
}

Write-Host ""

# 3. Arrancar servidor Whisper (transcripción de voz local)
Write-Host "[3/4] Iniciando servidor Whisper local..." -ForegroundColor Yellow
$whisperScript = Join-Path $PSScriptRoot "whisper-server.py"
$whisperProcess = $null

if (Test-Path $whisperScript) {
    # Check if already running
    $whisperRunning = $false
    try { $null = Invoke-RestMethod -Uri "http://localhost:8787/health" -Method Get -TimeoutSec 2 -ErrorAction Stop; $whisperRunning = $true } catch {}

    if ($whisperRunning) {
        Write-Host "[OK] Servidor Whisper ya esta corriendo" -ForegroundColor Green
    }
    else {
        $whisperProcess = Start-Process py -ArgumentList "-3.12", $whisperScript, "--model", "medium" -WindowStyle Hidden -PassThru
        Write-Host "  Esperando a que Whisper inicie (PID: $($whisperProcess.Id))..." -ForegroundColor Gray
        Start-Sleep -Seconds 2
        Write-Host "[OK] Servidor Whisper iniciado (modelo se carga con primer audio)" -ForegroundColor Green
    }
}
else {
    Write-Host "[!] whisper-server.py no encontrado en $PSScriptRoot" -ForegroundColor Yellow
    Write-Host "    Transcripcion de voz no disponible" -ForegroundColor Yellow
}

Write-Host ""

# 4. Arrancar broker local para ComfyUI (batch + swap de GPU)
Write-Host "[4/4] Iniciando broker local de ComfyUI..." -ForegroundColor Yellow
$brokerScript = Join-Path $PSScriptRoot "comfyui-broker.py"
$brokerWindowScript = Join-Path $PSScriptRoot "start-comfyui-broker-window.ps1"
$brokerPython = "C:\ComfyUI\.venv\Scripts\python.exe"
$brokerLogFile = Join-Path $PSScriptRoot "comfyui-broker.log"
$brokerModelPathsConfig = Join-Path $PSScriptRoot "comfyui-extra-model-paths.yaml"

if (Test-Path $brokerScript) {
    $brokerRunning = $false
    try {
        $null = Invoke-RestMethod -Uri "http://localhost:${brokerPort}/health" -Method Get -TimeoutSec 2 -ErrorAction Stop
        $brokerRunning = $true
    } catch {}

    if ($brokerRunning) {
        Write-Host "[OK] Broker de ComfyUI ya esta corriendo (puerto $brokerPort)" -ForegroundColor Green
    }
    else {
        # Kill any stale processes on the broker port before starting a new one
        $stalePids = netstat -ano | Select-String ":$brokerPort\s+.*LISTENING" | ForEach-Object {
            if ($_ -match '\s+(\d+)\s*$') { [int]$Matches[1] }
        } | Sort-Object -Unique
        foreach ($spid in $stalePids) {
            if ($spid -ne 0) {
                Write-Host "  Matando proceso stale PID $spid en puerto $brokerPort" -ForegroundColor Yellow
                try { Stop-Process -Id $spid -Force -ErrorAction SilentlyContinue } catch {}
            }
        }
        if ($stalePids.Count -gt 0) { Start-Sleep -Milliseconds 500 }

        if (-not (Test-Path $brokerPython)) {
            Write-Host "[!] No se encuentra el Python de ComfyUI" -ForegroundColor Red
            Write-Host "    Ruta: $brokerPython" -ForegroundColor Yellow
            Write-Host "    El broker no se iniciara automaticamente" -ForegroundColor Yellow
        }
        elseif (-not (Test-Path $brokerWindowScript)) {
            Write-Host "[!] No se encuentra el lanzador visual del broker" -ForegroundColor Red
            Write-Host "    Ruta: $brokerWindowScript" -ForegroundColor Yellow
            Write-Host "    El broker no se iniciara automaticamente" -ForegroundColor Yellow
        }
        else {
        $env:OPENCLAW_BROKER_PORT = [string]$brokerPort
        $env:OPENCLAW_BROKER_HOST = "0.0.0.0"
        $env:OPENCLAW_BATCH_WAIT_SECONDS = "5"
        $env:OPENCLAW_BATCH_MAX = "20"
        $env:OPENCLAW_DEFAULT_GENERATION_TIMEOUT = "900"
        $env:OPENCLAW_KEEP_COMFY_RUNNING = "0"
        $env:OPENCLAW_COMFYUI_ROOT = "C:\ComfyUI"
        $env:OPENCLAW_COMFYUI_USER_DIR = "C:\ComfyUI\user"
        $env:OPENCLAW_COMFYUI_INPUT_DIR = "C:\ComfyUI\input"
        $env:OPENCLAW_COMFYUI_OUTPUT_DIR = "C:\ComfyUI\output"
        $env:OPENCLAW_COMFYUI_PYTHON = "C:\ComfyUI\.venv\Scripts\python.exe"
        $env:OPENCLAW_COMFYUI_APP_DIR = "E:\Programs\ComfyUI\resources\ComfyUI"
        if (Test-Path $brokerModelPathsConfig) { $env:OPENCLAW_COMFYUI_EXTRA_MODEL_PATHS_CONFIG = $brokerModelPathsConfig }
        $env:OPENCLAW_COMFYUI_HOST = "127.0.0.1"
        $env:OPENCLAW_COMFYUI_PORT = "8000"
        $env:OPENCLAW_USE_BACKEND = $useBackend

        if ($useBackend -eq "llama-server") {
            if ($llamaServerExe) { $env:OPENCLAW_LLAMA_SERVER_EXE = $llamaServerExe }
            if ($modelFile) { $env:OPENCLAW_LLAMA_MODEL = $modelFile }
            if ($mmProjFile) { $env:OPENCLAW_LLAMA_MMPROJ = $mmProjFile }
            if ($chatTemplateFile) { $env:OPENCLAW_LLAMA_CHAT_TEMPLATE = $chatTemplateFile }
            if ($llamaLogFile) { $env:OPENCLAW_LLAMA_LOG_FILE = $llamaLogFile }
            $env:OPENCLAW_LLAMA_PORT = [string]$llamaPort
            $env:OPENCLAW_LLAMA_CTX_SIZE = "131072"
            $env:OPENCLAW_LLAMA_PARALLEL = "1"
            $env:OPENCLAW_LLAMA_N_GPU_LAYERS = "99"
            $env:OPENCLAW_LLAMA_BATCH_SIZE = "2048"
            $env:OPENCLAW_LLAMA_UBATCH_SIZE = "2048"
            $env:OPENCLAW_LLAMA_CTX_CHECKPOINTS = "32"
        }

        $brokerLauncher = Join-Path $PSHOME "powershell.exe"
        if (-not (Test-Path $brokerLauncher)) {
            $brokerLauncher = "powershell.exe"
        }

        $brokerArgs = @(
            "-NoLogo",
            "-ExecutionPolicy", "Bypass",
            "-File", $brokerWindowScript,
            "-PythonExe", $brokerPython,
            "-BrokerScript", $brokerScript,
            "-Port", "$brokerPort",
            "-LogFile", $brokerLogFile
        )
        if ($useWTTabs) {
            wt.exe -w 0 new-tab --title "ComfyUI Broker :$brokerPort" -- $brokerLauncher $brokerArgs
            $brokerProcess = $null  # WT tabs don't return a Process object
            Write-Host "  Broker lanzado en pestana de Windows Terminal..." -ForegroundColor Gray
        } else {
            $brokerProcess = Start-Process $brokerLauncher -ArgumentList $brokerArgs -WindowStyle Normal -PassThru
            Write-Host "  Broker lanzado en ventana separada (PID: $($brokerProcess.Id))..." -ForegroundColor Gray
        }
        $maxWait = 30
        $waited = 0
        $brokerReady = $false
        while ($waited -lt $maxWait) {
            Start-Sleep -Seconds 1
            $waited += 1
            try {
                $null = Invoke-RestMethod -Uri "http://localhost:${brokerPort}/health" -Method Get -TimeoutSec 10 -ErrorAction Stop
                $brokerReady = $true
                break
            } catch {}
        }

        if ($brokerReady) {
            Write-Host "[OK] Broker de ComfyUI listo (puerto $brokerPort)" -ForegroundColor Green
            Write-Host "  API: POST http://localhost:$brokerPort/v1/generate" -ForegroundColor Gray
            Write-Host "  Descarga: GET  http://localhost:$brokerPort/v1/file?type=output&filename=..." -ForegroundColor Gray
            if ($useWTTabs) {
                Write-Host "  Consola: pestana 'ComfyUI Broker :$brokerPort'" -ForegroundColor Gray
            } else {
                Write-Host "  Consola: ventana separada 'OpenClaw ComfyUI Broker :$brokerPort'" -ForegroundColor Gray
            }
            Write-Host "  Log: $brokerLogFile" -ForegroundColor Gray
        }
        else {
            Write-Host "[!] El broker no respondio a tiempo; revisa comfyui-broker.py" -ForegroundColor Yellow
            if ($useWTTabs) {
                Write-Host "    Consola: pestana del broker en Windows Terminal" -ForegroundColor Yellow
            } else {
                Write-Host "    Consola: ventana separada del broker" -ForegroundColor Yellow
            }
            Write-Host "    Log: $brokerLogFile" -ForegroundColor Yellow
        }
        }
    }
}
else {
    Write-Host "[!] comfyui-broker.py no encontrado en $PSScriptRoot" -ForegroundColor Yellow
    Write-Host "    La generacion local por ComfyUI no estara automatizada" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  llama-server + Whisper + broker listos" -ForegroundColor Green

# Launch the WSL gateway as a tab in the same WT window
if ($useWTTabs) {
    $driveLetter = $PSScriptRoot.Substring(0,1).ToLower()
    $wslDir = "/mnt/$driveLetter" + ($PSScriptRoot.Substring(2) -replace '\\','/')
    Write-Host "  Lanzando gateway en pestana WSL..." -ForegroundColor DarkCyan
    wt.exe -w 0 new-tab --title "OpenClaw Gateway (WSL)" -- wsl.exe -d Ubuntu -- bash -lc "cd '$wslDir' && ./start-openclaw-wsl.sh"
    Write-Host "[OK] Gateway lanzado en pestana WSL" -ForegroundColor Green
} else {
    Write-Host "  El gateway se lanzara desde WSL manualmente" -ForegroundColor Gray
}

Write-Host "  Presiona Ctrl+C para detener todo" -ForegroundColor Gray
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Mantener la ventana abierta esperando Ctrl+C para cleanup
try {
    while ($true) { Start-Sleep -Seconds 60 }
}
finally {
    Write-Host ""
    # NOTE: llama-server se deja corriendo intencionalmente para no perder la VRAM entre reinicios.
    # Para detenerlo manualmente: Stop-Process -Name llama-server -Force
    Write-Host "[cleanup] llama-server sigue corriendo (puerto $llamaPort). Para detenerlo: Stop-Process -Name llama-server -Force" -ForegroundColor Gray
    if ($brokerProcess -and -not $brokerProcess.HasExited) {
        Write-Host "[cleanup] Deteniendo broker ComfyUI (PID: $($brokerProcess.Id))..." -ForegroundColor Yellow
        Stop-Process -Id $brokerProcess.Id -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Broker ComfyUI detenido." -ForegroundColor Green
    }
    # Cleanup: stop Whisper server
    if ($whisperProcess -and -not $whisperProcess.HasExited) {
        Write-Host "[cleanup] Deteniendo servidor Whisper (PID: $($whisperProcess.Id))..." -ForegroundColor Yellow
        Stop-Process -Id $whisperProcess.Id -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Servidor Whisper detenido. RAM liberada." -ForegroundColor Green
    }
    Write-Host "[OK] Todo limpio. Hasta luego!" -ForegroundColor Cyan
}

