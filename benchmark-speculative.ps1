# Benchmark: Speculative Decoding con Qwen3-Coder-Next + Qwen3-0.6B draft
# Compara rendimiento baseline vs draft model
param(
    [switch]$DraftOnly,
    [switch]$BaselineOnly
)

$llamaExe   = "E:\Workspace\Openclaw\llama-cpp\llama-server.exe"
$mainModel  = "E:\Workspace\Openclaw\models\qwen3-coder-next\Qwen3-Coder-Next-Q4_K_M.gguf"
$draftModel = "E:\Workspace\Openclaw\models\qwen3-0.6b-draft\Qwen3-0.6B-Q8_0.gguf"
$port       = 8087  # Puerto diferente al de produccion

# Override tensors para offloading de expertos MoE a CPU (capas 0-25)
$otParts = @()
for ($i = 0; $i -le 25; $i++) {
    $otParts += "blk.$i.ffn_gate_exps=CPU"
    $otParts += "blk.$i.ffn_down_exps=CPU"
    $otParts += "blk.$i.ffn_up_exps=CPU"
}
$otValue = $otParts -join ","

# Prompt de benchmark
$benchPrompt = "Write a detailed technical explanation of how speculative decoding works in large language models, including the mathematical formulation of the acceptance criterion, and provide a Python implementation example with comments."

function Stop-LlamaServer {
    $procs = Get-Process "llama-server" -ErrorAction SilentlyContinue
    if ($procs) {
        $procs | Stop-Process -Force
        Start-Sleep -Seconds 5
        Write-Host "  [OK] llama-server detenido" -ForegroundColor Green
    }
}

function Wait-ForServer {
    param([int]$MaxWait = 300)
    $waited = 0
    while ($waited -lt $MaxWait) {
        Start-Sleep -Seconds 5
        $waited += 5
        try {
            $health = Invoke-RestMethod -Uri "http://localhost:${port}/health" -Method Get -TimeoutSec 5 -ErrorAction Stop
            Write-Host "    Health: $($health | ConvertTo-Json -Compress)" -ForegroundColor DarkGray
            return $true
        } catch {}
        if ($waited % 15 -eq 0) { Write-Host "    Cargando modelo... ($waited s)" -ForegroundColor Gray }
    }
    return $false
}

function Run-Benchmark {
    param([string]$Label)
    
    Write-Host "`n  Ejecutando benchmark ($Label)..." -ForegroundColor Cyan
    
    # Averiguar qué modelo está cargado via /v1/models
    try {
        $models = Invoke-RestMethod -Uri "http://localhost:${port}/v1/models" -Method Get -TimeoutSec 10
        $modelId = $models.data[0].id
        Write-Host "    Modelo detectado: $modelId" -ForegroundColor DarkGray
    } catch {
        Write-Host "    WARN: No se pudo obtener model id, usando path" -ForegroundColor DarkYellow
        $modelId = $mainModel
    }

    $bodyObj = @{
        model = $modelId
        messages = @(
            @{ role = "user"; content = $benchPrompt }
        )
        max_tokens = 512
        temperature = 0.7
        stream = $false
    }
    $body = $bodyObj | ConvertTo-Json -Depth 5

    $results = @()
    
    for ($i = 1; $i -le 3; $i++) {
        Write-Host "    Run $i/3..." -ForegroundColor Gray -NoNewline
        
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            $resp = Invoke-RestMethod -Uri "http://localhost:${port}/v1/chat/completions" `
                -Method Post -ContentType "application/json" -Body $body -TimeoutSec 600
            $sw.Stop()
            
            $tokens = $resp.usage.completion_tokens
            $elapsed = $sw.Elapsed.TotalSeconds
            $tps = [math]::Round($tokens / $elapsed, 2)
            $promptTokens = $resp.usage.prompt_tokens
            
            Write-Host " $tokens tok en $([math]::Round($elapsed,1))s = $tps t/s (prompt: $promptTokens tok)" -ForegroundColor Yellow
            
            $results += [PSCustomObject]@{
                Run = $i
                Tokens = $tokens
                Seconds = [math]::Round($elapsed, 2)
                TPS = $tps
                PromptTokens = $promptTokens
            }
        } catch {
            Write-Host " ERROR: $($_.Exception.Message)" -ForegroundColor Red
            $sw.Stop()
        }
    }
    
    if ($results.Count -gt 0) {
        $avgTPS = [math]::Round(($results | Measure-Object -Property TPS -Average).Average, 2)
        $minTPS = [math]::Round(($results | Measure-Object -Property TPS -Minimum).Minimum, 2)
        $maxTPS = [math]::Round(($results | Measure-Object -Property TPS -Maximum).Maximum, 2)
        Write-Host "`n  === RESULTADO $Label ===" -ForegroundColor Green
        Write-Host "    Media: $avgTPS t/s  |  Min: $minTPS  |  Max: $maxTPS" -ForegroundColor Green
        return $avgTPS
    }
    return 0
}

# ============================================================================
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  Benchmark: Speculative Decoding" -ForegroundColor Cyan
Write-Host "  Target: Qwen3-Coder-Next (80B MoE Q4_K_M)" -ForegroundColor Cyan
Write-Host "  Draft:  Qwen3-0.6B (Q8_0)" -ForegroundColor Cyan
Write-Host "  Puerto: $port" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan

Stop-LlamaServer

$baselineTPS = 0
$draftTPS = 0

# ============================================================================
# BASELINE (sin draft)
# ============================================================================
if (-not $DraftOnly) {
    Write-Host "`n[1/2] BASELINE (sin speculative decoding)" -ForegroundColor Yellow
    Write-Host "  Arrancando llama-server sin draft..." -ForegroundColor Gray

    # Usar cmd /c con string para evitar problemas de parsing de PowerShell con -ot
    $baseCmd = "`"$llamaExe`" -m `"$mainModel`" --port $port -ngl 99 -fa on --no-mmap -c 8192 -b 2048 -ub 2048 -ctk q8_0 -ctv q8_0 --jinja -ot `"$otValue`""
    
    Write-Host "  Lanzando via cmd /c ..." -ForegroundColor DarkGray
    Start-Process cmd -ArgumentList "/c", $baseCmd -WindowStyle Minimized
    Write-Host "  Esperando a que cargue el modelo (45 GB)..." -ForegroundColor Gray
    
    if (Wait-ForServer -MaxWait 300) {
        Write-Host "  [OK] Servidor listo" -ForegroundColor Green
        $baselineTPS = Run-Benchmark -Label "BASELINE"
    } else {
        Write-Host "  [!] Servidor no arrancó en 300s" -ForegroundColor Red
    }
    
    Write-Host "`n  Parando servidor..." -ForegroundColor Gray
    Stop-LlamaServer
    Start-Sleep -Seconds 5
}

# ============================================================================
# CON DRAFT MODEL (speculative decoding)
# ============================================================================
if (-not $BaselineOnly) {
    Write-Host "`n[2/2] SPECULATIVE DECODING (con draft Qwen3-0.6B Q8_0)" -ForegroundColor Yellow
    Write-Host "  Arrancando llama-server con -md..." -ForegroundColor Gray

    $draftCmd = "`"$llamaExe`" -m `"$mainModel`" -md `"$draftModel`" --port $port -ngl 99 -ngld 99 -fa on --no-mmap -c 8192 -b 2048 -ub 2048 -ctk q8_0 -ctv q8_0 --jinja --draft-max 8 --draft-min 1 -ot `"$otValue`""
    
    Write-Host "  Lanzando via cmd /c ..." -ForegroundColor DarkGray
    Start-Process cmd -ArgumentList "/c", $draftCmd -WindowStyle Minimized
    Write-Host "  Esperando a que cargue ambos modelos..." -ForegroundColor Gray
    
    if (Wait-ForServer -MaxWait 360) {
        Write-Host "  [OK] Servidor listo (con draft)" -ForegroundColor Green
        $draftTPS = Run-Benchmark -Label "SPECULATIVE DECODING"
    } else {
        Write-Host "  [!] Servidor no arrancó en 360s" -ForegroundColor Red
    }
    
    Write-Host "`n  Parando servidor..." -ForegroundColor Gray
    Stop-LlamaServer
}

# ============================================================================
# RESULTADO FINAL
# ============================================================================
Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "  RESULTADO FINAL" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
if ($baselineTPS -gt 0) { Write-Host "  Baseline:    $baselineTPS t/s" -ForegroundColor White }
if ($draftTPS -gt 0)    { Write-Host "  Speculative: $draftTPS t/s" -ForegroundColor White }
if ($baselineTPS -gt 0 -and $draftTPS -gt 0) {
    $improvement = [math]::Round((($draftTPS - $baselineTPS) / $baselineTPS) * 100, 1)
    $color = if ($improvement -gt 0) { "Green" } else { "Red" }
    Write-Host "  Mejora:      $improvement%" -ForegroundColor $color
}
Write-Host "============================================" -ForegroundColor Cyan
