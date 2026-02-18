# OpenClaw Startup Script
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  OpenClaw Startup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# --- Helper functions for KV cache slot persistence ---

function Get-LlamaChildInfo {
    # Returns @{ Port = ...; Alias = ...; PID = ... } or $null
    $procs = Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue
    foreach ($proc in $procs) {
        if ($proc.CommandLine -match '--host\s+127\.0\.0\.1.*--port\s+(\d+)') {
            $port = [int]$Matches[1]
            $alias = $null
            if ($proc.CommandLine -match '--alias\s+(\S+)') { $alias = $Matches[1] }
            return @{ Port = $port; Alias = $alias; PID = $proc.ProcessId }
        }
    }
    return $null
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
        Write-Host "[cleanup] Modelo draft o sin alias, omitiendo save" -ForegroundColor Yellow
        return
    }
    Write-Host "[cleanup] Guardando KV cache de slots a disco ($alias)..." -ForegroundColor Yellow
    try {
        $slots = Invoke-RestMethod -Uri "http://localhost:$($child.Port)/slots" -Method Get -TimeoutSec 5
        $saved = 0
        foreach ($slot in $slots) {
            # Save slots that have decoded tokens (active KV data)
            $decoded = 0
            if ($slot.next_token) { $decoded = $slot.next_token[0].n_decoded }
            if ($decoded -gt 0) {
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
        Write-Host "  Modelo draft o sin alias, restauracion omitida" -ForegroundColor Yellow
        return
    }
    $slotFiles = Get-ChildItem -Path $CachePath -Filter "slot_${alias}_*" -ErrorAction SilentlyContinue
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

function Start-SlotAutoSaveJob {
    param([string]$CachePath, [int]$SaveIntervalSec = 120, [int]$WatchIntervalSec = 5)
    # Background watchdog job with two responsibilities:
    # 1. SAVE: Periodically saves active slot KV caches to disk (every SaveIntervalSec)
    # 2. WATCH: Detects model switches (child port change) and auto-restores saved slots
    #
    # When the router switches models (e.g., image → VL → back to coder), the old child
    # dies and a new one spawns. This job detects the new child and restores slots so
    # the user doesn't have to wait for full context reprocessing.
    $job = Start-Job -Name "SlotAutoSave" -ArgumentList $CachePath, $SaveIntervalSec, $WatchIntervalSec -ScriptBlock {
        param($CachePath, $SaveIntervalSec, $WatchIntervalSec)

        function Get-LlamaChildInfo {
            $procs = Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue
            foreach ($proc in $procs) {
                if ($proc.CommandLine -match '--host\s+127\.0\.0\.1.*--port\s+(\d+)') {
                    $port = [int]$Matches[1]
                    $alias = $null
                    if ($proc.CommandLine -match '--alias\s+(\S+)') { $alias = $Matches[1] }
                    return @{ Port = $port; Alias = $alias; PID = $proc.ProcessId }
                }
            }
            return $null
        }

        function Get-SlotFingerprint($childPort) {
            # Returns a hashtable of slot_id -> n_decoded for slots that have data
            $fp = @{}
            try {
                $slots = Invoke-RestMethod -Uri "http://localhost:${childPort}/slots" -Method Get -TimeoutSec 5
                foreach ($slot in $slots) {
                    $decoded = 0
                    if ($slot.next_token) { $decoded = $slot.next_token[0].n_decoded }
                    if ($decoded -gt 0) { $fp[$slot.id] = $decoded }
                }
            } catch {}
            return $fp
        }

        function Save-Slots($childPort, $alias, [hashtable]$onlySlotIds) {
            # If $onlySlotIds is provided, only save those specific slot IDs
            if (-not $alias) { return 0 }
            try {
                $slots = Invoke-RestMethod -Uri "http://localhost:${childPort}/slots" -Method Get -TimeoutSec 5
                $saved = 0
                foreach ($slot in $slots) {
                    $decoded = 0
                    if ($slot.next_token) { $decoded = $slot.next_token[0].n_decoded }
                    # Save slots that have decoded tokens (active KV data)
                    if ($decoded -gt 0) {
                        # If filter provided, only save changed slots
                        if ($onlySlotIds -and -not $onlySlotIds.ContainsKey($slot.id)) { continue }
                        try {
                            $fname = "slot_${alias}_$($slot.id)"
                            $body = @{ id_slot = $slot.id; filename = $fname } | ConvertTo-Json
                            $null = Invoke-RestMethod -Uri "http://localhost:${childPort}/slots/$($slot.id)?action=save" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 120
                            $saved++
                        } catch {}
                    }
                }
                return $saved
            } catch { return 0 }
        }

        function Restore-Slots($childPort, $CachePath, $alias) {
            if (-not $alias) { return 0 }
            $slotFiles = Get-ChildItem -Path $CachePath -Filter "slot_${alias}_*" -ErrorAction SilentlyContinue
            if (-not $slotFiles -or $slotFiles.Count -eq 0) { return 0 }
            for ($i = 0; $i -lt 15; $i++) {
                try { $null = Invoke-RestMethod -Uri "http://localhost:${childPort}/health" -Method Get -TimeoutSec 3 -ErrorAction Stop; break } catch { Start-Sleep -Seconds 2 }
            }
            $restored = 0
            foreach ($file in $slotFiles) {
                $slotId = [int]($file.Name -replace "slot_${alias}_", '')
                try {
                    $body = @{ id_slot = $slotId; filename = $file.Name } | ConvertTo-Json
                    $null = Invoke-RestMethod -Uri "http://localhost:${childPort}/slots/${slotId}?action=restore" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 120
                    $restored++
                } catch {}
            }
            return $restored
        }

        $lastChildPID = $null
        $lastSaveTime = [DateTime]::UtcNow
        $lastFingerprint = @{}  # slot_id -> n_decoded at last save

        while ($true) {
            Start-Sleep -Seconds $WatchIntervalSec
            $child = Get-LlamaChildInfo

            if (-not $child) {
                if ($lastChildPID) { $lastChildPID = $null; $lastFingerprint = @{} }
                continue
            }

            # --- Detect model switch (new child PID) ---
            if ($child.PID -ne $lastChildPID) {
                if ($lastChildPID -and $child.Alias -and $child.Alias -notmatch 'draft') {
                    Start-Sleep -Seconds 3
                    $restoredCount = Restore-Slots $child.Port $CachePath $child.Alias
                }
                $lastChildPID = $child.PID
                # Snapshot current state so we don't re-save what was just restored
                if ($child.Alias -and $child.Alias -notmatch 'draft') {
                    $lastFingerprint = Get-SlotFingerprint $child.Port
                } else {
                    $lastFingerprint = @{}
                }
                $lastSaveTime = [DateTime]::UtcNow
                continue
            }

            # --- Periodic save (only if slots changed) ---
            if ($child.Alias -and $child.Alias -notmatch 'draft') {
                $elapsed = ([DateTime]::UtcNow - $lastSaveTime).TotalSeconds
                if ($elapsed -ge $SaveIntervalSec) {
                    $currentFp = Get-SlotFingerprint $child.Port
                    # Find slots whose n_decoded changed since last save
                    $changedSlots = @{}
                    foreach ($sid in $currentFp.Keys) {
                        if (-not $lastFingerprint.ContainsKey($sid) -or $lastFingerprint[$sid] -ne $currentFp[$sid]) {
                            $changedSlots[$sid] = $true
                        }
                    }
                    if ($changedSlots.Count -gt 0) {
                        Save-Slots $child.Port $child.Alias $changedSlots | Out-Null
                        $lastFingerprint = $currentFp
                    }
                    $lastSaveTime = [DateTime]::UtcNow
                }
            }
        }
    }
    return $job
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

# 2. Comprobar y arrancar llama-server Router
Write-Host "[2/4] Comprobando llama-server Router..." -ForegroundColor Yellow

$llamaServerExe = Join-Path $PSScriptRoot "llama-cpp\llama-server.exe"
$modelsDir       = Join-Path $PSScriptRoot "models"
$modelsPreset    = Join-Path $PSScriptRoot "models.ini"
$llamaPort       = 8086

if (-not (Test-Path $llamaServerExe)) {
    Write-Host "[!] No se encuentra llama-server.exe" -ForegroundColor Red
    Write-Host "    Ruta: $llamaServerExe" -ForegroundColor Yellow
}
else {
    # Check if already running
    $llamaRunning = $false
    try { $null = Invoke-RestMethod -Uri "http://localhost:${llamaPort}/health" -Method Get -TimeoutSec 3 -ErrorAction Stop; $llamaRunning = $true } catch {}

    if ($llamaRunning) {
        Write-Host "[OK] llama-server Router ya esta corriendo en puerto $llamaPort" -ForegroundColor Green
        $slotCachePath = Join-Path $PSScriptRoot "slot-cache"
        if (-not (Test-Path $slotCachePath)) { New-Item -ItemType Directory -Path $slotCachePath -Force | Out-Null }
        # Start slot watchdog: auto-save every 2 min + auto-restore on model switch
        $slotAutoSaveJob = Start-SlotAutoSaveJob -CachePath $slotCachePath -SaveIntervalSec 120 -WatchIntervalSec 5
        Write-Host "[OK] Slot watchdog activado (save cada 2 min + auto-restore en model switch)" -ForegroundColor Green
    }
    else {
        Write-Host "[X] llama-server no esta corriendo. Iniciando Router..." -ForegroundColor Red
        $slotCachePath = Join-Path $PSScriptRoot "slot-cache"
        if (-not (Test-Path $slotCachePath)) { New-Item -ItemType Directory -Path $slotCachePath -Force | Out-Null }
        $llamaArgs = @(
            "--models-dir",     $modelsDir,
            "--models-preset",  $modelsPreset,
            "--models-max",     "1",
            "--models-autoload",
            "--jinja",
            "--port",           $llamaPort,
            "--parallel",       "4",
            "--repeat-penalty", "1.1",
            "--repeat-last-n",  "256",
            "--slot-save-path", $slotCachePath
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
            Write-Host "[OK] llama-server Router listo (puerto $llamaPort)" -ForegroundColor Green
            # Force model load into VRAM (otherwise it lazy-loads on first message)
            Invoke-LlamaWarmup -Port $llamaPort
            # Restore saved KV cache slots from previous session
            Restore-LlamaSlots -CachePath $slotCachePath
            # Start slot watchdog: auto-save every 2 min + auto-restore on model switch
            $slotAutoSaveJob = Start-SlotAutoSaveJob -CachePath $slotCachePath -SaveIntervalSec 120 -WatchIntervalSec 5
            Write-Host "[OK] Slot watchdog activado (save cada 2 min + auto-restore en model switch)" -ForegroundColor Green
        }
        else {
            Write-Host "[!] llama-server puede seguir cargando el modelo" -ForegroundColor Yellow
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

# 4. Arrancar OpenClaw Gateway
Write-Host "[4/4] Iniciando OpenClaw Gateway..." -ForegroundColor Yellow
Write-Host "  Modo: VERBOSE + TOOL LOGGING" -ForegroundColor Gray
Write-Host "  Presiona Ctrl+C para detener" -ForegroundColor Gray
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

Set-Location "C:\Users\Ra?l\AppData\Roaming\npm\node_modules\openclaw"
# Only enable openclaw-related debug namespaces (DEBUG=* floods with babel/express/etc noise)
$env:DEBUG = "openclaw:*"
$env:OPENCLAW_LOG_LEVEL = "verbose"
$env:OPENCLAW_TOOL_LOGGING = "true"
$env:NODE_ENV = "production"

try {
    npx openclaw gateway --verbose
}
finally {
    Write-Host ""
    # Stop periodic auto-save job
    if ($slotAutoSaveJob) {
        Stop-Job -Job $slotAutoSaveJob -ErrorAction SilentlyContinue
        Remove-Job -Job $slotAutoSaveJob -Force -ErrorAction SilentlyContinue
        Write-Host "[cleanup] Auto-guardado de slots detenido" -ForegroundColor Gray
    }
    # Save KV cache slots before stopping
    $slotCachePath = Join-Path $PSScriptRoot "slot-cache"
    Save-LlamaSlots -CachePath $slotCachePath
    # Cleanup: stop llama-server to free VRAM
    $llamaProcs = Get-Process -Name "llama-server" -ErrorAction SilentlyContinue
    if ($llamaProcs) {
        Write-Host "[cleanup] Deteniendo llama-server ($($llamaProcs.Count) proceso(s))..." -ForegroundColor Yellow
        $llamaProcs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        Write-Host "[OK] llama-server detenido. VRAM liberada." -ForegroundColor Green
    }
    # Cleanup: stop Whisper server
    if ($whisperProcess -and -not $whisperProcess.HasExited) {
        Write-Host "[cleanup] Deteniendo servidor Whisper (PID: $($whisperProcess.Id))..." -ForegroundColor Yellow
        Stop-Process -Id $whisperProcess.Id -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Servidor Whisper detenido. RAM liberada." -ForegroundColor Green
    }
    Write-Host "[OK] Todo limpio. Hasta luego!" -ForegroundColor Cyan
}

