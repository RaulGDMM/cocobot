# OpenClaw Startup Script
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  OpenClaw Startup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 1. Comprobar y arrancar Docker Desktop
Write-Host "[1/3] Comprobando Docker Desktop..." -ForegroundColor Yellow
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

# 2. Comprobar y arrancar Ollama
Write-Host "[2/3] Comprobando Ollama..." -ForegroundColor Yellow

# Buscar el ejecutable de Ollama
$ollamaExe = $null
$possiblePaths = @(
    "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe",
    "$env:ProgramFiles\Ollama\ollama.exe",
    "$env:USERPROFILE\AppData\Local\Programs\Ollama\ollama.exe"
)

foreach ($path in $possiblePaths) {
    if (Test-Path $path) {
        $ollamaExe = $path
        break
    }
}

# Si no se encuentra en las rutas comunes, intentar con el comando 'ollama' del PATH
if (-not $ollamaExe) {
    try {
        $ollamaCmd = Get-Command ollama -ErrorAction Stop
        $ollamaExe = $ollamaCmd.Source
    } catch {
        Write-Host "[!] No se pudo encontrar Ollama instalado" -ForegroundColor Red
        Write-Host "    Por favor, instala Ollama desde https://ollama.ai" -ForegroundColor Yellow
    }
}

if ($ollamaExe) {
    Write-Host "  Ollama encontrado en: $ollamaExe" -ForegroundColor Gray
    
    $ollamaProcess = Get-Process | Where-Object { $_.ProcessName -like "*ollama*" } | Select-Object -First 1

    if ($ollamaProcess) {
        Write-Host "[OK] Ollama ya esta corriendo (PID: $($ollamaProcess.Id))" -ForegroundColor Green
    }
    else {
        Write-Host "[X] Ollama no esta corriendo. Iniciando..." -ForegroundColor Red
        $env:OLLAMA_KEEP_ALIVE = "1h"
        Start-Process $ollamaExe -ArgumentList "serve" -WindowStyle Hidden
        Start-Sleep -Seconds 3
        $ollamaOk = $false
        try { $null = Invoke-RestMethod -Uri "http://localhost:11434/api/tags" -Method Get -TimeoutSec 5 -ErrorAction Stop; $ollamaOk = $true } catch {}
        if ($ollamaOk) {
            Write-Host "[OK] Ollama esta listo (KEEP_ALIVE=1h)" -ForegroundColor Green
        }
        else {
            Write-Host "[!] Ollama puede no estar listo aun" -ForegroundColor Yellow
        }
    }
}

Write-Host ""

# 3. Arrancar OpenClaw Gateway
Write-Host "[3/3] Iniciando OpenClaw Gateway..." -ForegroundColor Yellow
Write-Host "  Modo: VERBOSE + TOOL LOGGING" -ForegroundColor Gray
Write-Host "  Presiona Ctrl+C para detener" -ForegroundColor Gray
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

Set-Location "C:\Users\Ra?l\AppData\Roaming\npm\node_modules\openclaw"
$env:DEBUG = "*"
$env:OPENCLAW_LOG_LEVEL = "verbose"
$env:OPENCLAW_TOOL_LOGGING = "true"
$env:NODE_ENV = "development"
npx openclaw gateway --verbose

