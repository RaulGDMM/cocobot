# OpenClaw Startup Script
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  OpenClaw Startup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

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
    }
    else {
        Write-Host "[X] llama-server no esta corriendo. Iniciando Router..." -ForegroundColor Red
        $llamaArgs = @(
            "--models-dir",     $modelsDir,
            "--models-preset",  $modelsPreset,
            "--models-max",     "1",
            "--models-autoload",
            "--jinja",
            "--port",           $llamaPort,
            "--parallel",       "4",
            "--repeat-penalty", "1.1",
            "--repeat-last-n",  "256"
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

