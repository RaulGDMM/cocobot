# OpenClaw Startup Script
# ---- CONFIGURACION ----
# Backend de modelo: "lm-studio" o "llama-server"
$useBackend = "llama-server"
# -----------------------

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  OpenClaw Startup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Backend: $useBackend" -ForegroundColor Gray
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

# --- Helper functions for KV cache slot persistence ---

function Get-LlamaChildInfo {
    # Returns @{ Port = ...; Alias = ...; PID = ... } or $null
    # Prefer real model workers (alias present and not draft) over router/no-alias entries.
    $procs = Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue
    $fallback = $null
    foreach ($proc in $procs) {
        if ($proc.CommandLine -match '--host\s+\S+.*--port\s+(\d+)') {
            $port = [int]$Matches[1]
            $alias = $null
            if ($proc.CommandLine -match '--alias\s+(\S+)') { $alias = $Matches[1] }
            $candidate = @{ Port = $port; Alias = $alias; PID = $proc.ProcessId }
            if ($alias -and $alias -notmatch 'draft') {
                return $candidate
            }
            if (-not $fallback) { $fallback = $candidate }
        }
    }
    return $fallback
}

function Get-ActiveModelAliasFromApi {
    param([int]$Port)
    if (-not $Port) { return $null }
    try {
        $models = Invoke-RestMethod -Uri "http://localhost:${Port}/v1/models" -Method Get -TimeoutSec 5
        $modelId = ($models.data | Where-Object { $_.id -ne "default" -and $_.id -notmatch "draft" } | Select-Object -First 1).id
        if (-not $modelId) {
            $modelId = ($models.data | Where-Object { $_.id -ne "default" } | Select-Object -First 1).id
        }
        if (-not $modelId) { return $null }
        # sanitize for slot filename use
        return ($modelId -replace '[^A-Za-z0-9._-]', '_')
    } catch {
        return $null
    }
}

function Get-LlamaChildPort {
    $info = Get-LlamaChildInfo
    if ($info) { return $info.Port }
    return $null
}

function Save-LlamaSlots {
    param([string]$CachePath)
    $child = Get-LlamaChildInfo
    if (-not $child -or -not $child.Port) {
        Write-Host "[cleanup] No se encontro el servidor hijo, no se pueden guardar slots" -ForegroundColor Yellow
        return
    }
    $alias = $child.Alias
    if (-not $alias -or $alias -match 'draft') {
        $aliasFromApi = Get-ActiveModelAliasFromApi -Port $child.Port
        if ($aliasFromApi) {
            $alias = $aliasFromApi
            Write-Host "[cleanup] Alias de proceso no util; usando alias desde API: $alias" -ForegroundColor Gray
        } else {
            Write-Host "[cleanup] Modelo draft o sin alias, omitiendo save" -ForegroundColor Yellow
            return
        }
    }
    Write-Host "[cleanup] Guardando KV cache de slots a disco ($alias)..." -ForegroundColor Yellow
    try {
        $slots = Invoke-RestMethod -Uri "http://localhost:$($child.Port)/slots" -Method Get -TimeoutSec 5
        $saved = 0
        foreach ($slot in $slots) {
            # Determine processed token count from slot state
            $decoded = 0
            if ($slot.n_decoded) { $decoded = [int]$slot.n_decoded }
            elseif ($slot.next_token) { $decoded = [int]$slot.next_token[0].n_decoded }
            $prompted = 0
            if ($slot.n_prompt_tokens_processed) { $prompted = [int]$slot.n_prompt_tokens_processed }
            $total = [math]::Max($decoded, $prompted)
            Write-Host "  Slot $($slot.id): decoded=$decoded prompted=$prompted" -ForegroundColor Gray
            # Save slots with real conversation data (>200 tokens covers system prompt + at least 1 message)
            # Skip warmup slot which only has ~10 tokens
            if ($total -gt 200) {
                try {
                    $fname = "slot_${alias}_$($slot.id)"
                    $body = @{ id_slot = $slot.id; filename = $fname } | ConvertTo-Json
                    $resp = Invoke-RestMethod -Uri "http://localhost:$($child.Port)/slots/$($slot.id)?action=save" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 120
                    $sizeMB = [math]::Round($resp.n_read / 1MB, 1)
                    $saved++
                    Write-Host "  Slot $($slot.id) guardado ($sizeMB MB, $fname)" -ForegroundColor Gray
                } catch {
                    Write-Host "  Slot $($slot.id) fallo: $($_.Exception.Message)" -ForegroundColor Yellow
                }
            }
        }
        Write-Host "[OK] $saved slot(s) guardados en $CachePath" -ForegroundColor Green
    } catch {
        Write-Host "[!] Error guardando slots: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

function Restore-LlamaSlots {
    param([string]$CachePath)
    # Detect current model alias to only restore matching slot files
    $child = $null
    for ($i = 0; $i -lt 20; $i++) {
        $child = Get-LlamaChildInfo
        if ($child) { break }
        if ($i % 3 -eq 0 -and $i -gt 0) { Write-Host "  Esperando proceso hijo... ($($i * 3)s)" -ForegroundColor Gray }
        Start-Sleep -Seconds 3
    }
    if (-not $child -or -not $child.Port) {
        Write-Host "  No se encontro el servidor hijo, restauracion omitida" -ForegroundColor Yellow
        return
    }
    $alias = $child.Alias
    if (-not $alias -or $alias -match 'draft') {
        $aliasFromApi = Get-ActiveModelAliasFromApi -Port $child.Port
        if ($aliasFromApi) {
            $alias = $aliasFromApi
            Write-Host "  Alias de proceso no util; usando alias desde API: $alias" -ForegroundColor Gray
        } else {
            Write-Host "  Modelo draft o sin alias, restauracion omitida" -ForegroundColor Yellow
            return
        }
    }
    $slotFiles = Get-ChildItem -Path $CachePath -Filter "slot_${alias}_*" -ErrorAction SilentlyContinue |
                 Where-Object { $_.Length -gt 0 }
    if (-not $slotFiles -or $slotFiles.Count -eq 0) {
        Write-Host "  No hay slots guardados para $alias" -ForegroundColor Gray
        return
    }
    Write-Host "  Restaurando $($slotFiles.Count) slot(s) para $alias..." -ForegroundColor Gray
    Write-Host "  Servidor hijo detectado (puerto $($child.Port))" -ForegroundColor Gray
    # Wait for child to be responding
    for ($i = 0; $i -lt 10; $i++) {
        try { $null = Invoke-RestMethod -Uri "http://localhost:$($child.Port)/health" -Method Get -TimeoutSec 3 -ErrorAction Stop; break } catch { Start-Sleep -Seconds 2 }
    }
    $restored = 0
    foreach ($file in $slotFiles) {
        # Filename format: slot_{alias}_{id} — extract ID after last underscore
        $slotId = [int]($file.Name -replace "slot_${alias}_", '')
        try {
            $body = @{ id_slot = $slotId; filename = $file.Name } | ConvertTo-Json
            $resp = Invoke-RestMethod -Uri "http://localhost:$($child.Port)/slots/${slotId}?action=restore" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 120
            $ms = [math]::Round($resp.timings.restore_ms, 0)
            $restored++
            Write-Host "  Slot $slotId restaurado ($($resp.n_restored) tokens en ${ms}ms)" -ForegroundColor Gray
        } catch {
            Write-Host "  Slot $slotId fallo: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    Write-Host "[OK] $restored/$($slotFiles.Count) slot(s) restaurados desde disco ($alias)" -ForegroundColor Green
}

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
    $modelFile       = Join-Path $PSScriptRoot "models\qwen35-27b\Qwen3.5-27B-Q4_K_M.gguf"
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
            Write-Host "  Modelo: Qwen3.5-27B-Q4_K_M (16 GB, vision)" -ForegroundColor Gray
            Write-Host "  Contexto: 138240 tokens (unified KV f16, 4 slots)" -ForegroundColor Gray
            Write-Host "  Flash attention: on, KV cache: f16" -ForegroundColor Gray
            $slotCachePath = Join-Path $PSScriptRoot "slot-cache"
            if (-not (Test-Path $slotCachePath)) { New-Item -ItemType Directory -Path $slotCachePath -Force | Out-Null }
            $chatTemplateFile = Join-Path $PSScriptRoot "models\qwen35-27b\chat-template.jinja"
            $llamaArgs = @(
                "--model",               $modelFile,
                "--mmproj",              $mmProjFile,
                "--chat-template-file",  $chatTemplateFile,
                "--ctx-size",            "138240",
                "--parallel",            "4",
                "--n-gpu-layers",        "99",
                "--flash-attn",          "on",
                "--host",                "0.0.0.0",
                "--port",                $llamaPort,
                "--kv-unified",
                "--cont-batching",
                "--slot-save-path",      $slotCachePath
            )
            Start-Process $llamaServerExe -ArgumentList $llamaArgs -WindowStyle Minimized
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
                Invoke-LlamaWarmup -Port $llamaPort
                Restore-LlamaSlots -CachePath $slotCachePath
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
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  llama-server + Whisper listos" -ForegroundColor Green
Write-Host "  El gateway se lanzara desde WSL" -ForegroundColor Gray
Write-Host "  Presiona Ctrl+C para detener todo" -ForegroundColor Gray
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Mantener la ventana abierta esperando Ctrl+C para cleanup
try {
    while ($true) { Start-Sleep -Seconds 60 }
}
finally {
    Write-Host ""
    # Cleanup: save slots + stop llama-server (solo si usamos llama-server)
    if ($useBackend -eq "llama-server") {
        $slotCachePath = Join-Path $PSScriptRoot "slot-cache"
        Save-LlamaSlots -CachePath $slotCachePath
        $llamaProcs = Get-Process -Name "llama-server" -ErrorAction SilentlyContinue
        if ($llamaProcs) {
            Write-Host "[cleanup] Deteniendo llama-server ($($llamaProcs.Count) proceso(s))..." -ForegroundColor Yellow
            $llamaProcs | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Write-Host "[OK] llama-server detenido. VRAM liberada." -ForegroundColor Green
        }
    }
    # Cleanup: stop Whisper server
    if ($whisperProcess -and -not $whisperProcess.HasExited) {
        Write-Host "[cleanup] Deteniendo servidor Whisper (PID: $($whisperProcess.Id))..." -ForegroundColor Yellow
        Stop-Process -Id $whisperProcess.Id -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Servidor Whisper detenido. RAM liberada." -ForegroundColor Green
    }
    Write-Host "[OK] Todo limpio. Hasta luego!" -ForegroundColor Cyan
}

