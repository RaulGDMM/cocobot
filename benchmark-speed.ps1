# =============================================================================
# benchmark-speed.ps1  —  Test de velocidad Qwen3-Coder-Next con llama-bench
# Mide Prompt Processing (PP) y Token Generation (TG) con config de produccion
# =============================================================================
param(
    # Numero de tokens de generacion a medir
    [int]$TgTokens = 128,
    # Batch sizes de PP a medir (separados por coma en llama-bench)
    # Quick:  "512"           (~5 min)
    # Normal: "128,512,2048"  (~15 min)
    [string]$PpSizes = "512",
    # Si se quiere contexto prefillado antes del benchmark (simula contexto largo)
    [int[]]$Depths = @(),
    # Repeticiones por test (mas = media mas estable, pero tarda mas)
    # 1 rep → rapido, 3 reps → mas preciso
    [int]$Reps = 1
)

$llamaBench = "E:\Workspace\Openclaw\llama-cpp\llama-bench.exe"
$model      = "E:\Workspace\Openclaw\models\qwen3-coder-next\Qwen3-Coder-Next-Q4_K_M.gguf"
$logDir     = "E:\Workspace\Openclaw"

# ---- Config de produccion identica a models.ini ----
# IMPORTANTE: llama-bench usa ; como separador en -ot (no comas, las comas
# significan "ejecutar varias veces con distintos valores")
$ot = (@(0..25 | ForEach-Object {
    "blk.$_.ffn_gate_exps=CPU",
    "blk.$_.ffn_down_exps=CPU",
    "blk.$_.ffn_up_exps=CPU"
}) | ForEach-Object { $_ }) -join ";"

# ---- Header ----
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$logFile   = Join-Path $logDir ("bench-speed-" + (Get-Date -Format "yyyyMMdd-HHmm") + ".log")

Write-Host ""
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "  BENCHMARK QWEN3-CODER-NEXT Q4_K_M" -ForegroundColor Cyan
Write-Host "  $timestamp" -ForegroundColor DarkGray
Write-Host "  Config: ngl=99, fa=1, ctk=q8_0, ctv=q8_0, b/ub=2048" -ForegroundColor DarkGray
Write-Host "  CPU offload: blk.0-25 ffn_*_exps" -ForegroundColor DarkGray
Write-Host "  PP: $PpSizes tokens  |  TG: $TgTokens tokens  |  Reps: $Reps" -ForegroundColor DarkGray
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host ""

# Verificar que el modelo existe
if (-not (Test-Path $model)) {
    Write-Host "ERROR: Modelo no encontrado en $model" -ForegroundColor Red
    exit 1
}

# Verificar version del binario
$versionOutput = & $llamaBench --help 2>&1 | Select-String "build:" | Select-Object -First 1
Write-Host "llama-bench: $versionOutput" -ForegroundColor DarkGray
Write-Host ""

# ---- Construir argumentos ----
$args = @(
    "-m",   $model,
    "-ngl", "99",
    "-fa",  "1",
    "-b",   "2048",
    "-ub",  "2048",
    "-mmp", "0",
    "-ctk", "q8_0",
    "-ctv", "q8_0",
    "-ot",  $ot,
    "-r",   $Reps,
    "-p",   $PpSizes,
    "-n",   $TgTokens,
    "-o",   "md"
)

# Si se pasan depths (contextos prefillados), añadirlos
if ($Depths.Count -gt 0) {
    $depthStr = $Depths -join ","
    $args += @("-d", $depthStr)
    Write-Host "Contextos prefillados: $depthStr tokens" -ForegroundColor Yellow
    Write-Host ""
}

Write-Host "Cargando modelo en VRAM/RAM (~46 GB)... esto tarda 1-2 min" -ForegroundColor Yellow
Write-Host ""

# ---- Ejecutar benchmark ----
$output = & $llamaBench @args 2>&1

# ---- Mostrar resultado ----
$output | ForEach-Object { Write-Host $_ }

# ---- Guardar log ----
$logContent = @"
================================================================
BENCHMARK QWEN3-CODER-NEXT Q4_K_M  —  $timestamp
llama.cpp build: $versionOutput
Config: ngl=99, fa=1, ctk=q8_0, ctv=q8_0, b/ub=2048, CPU offload blk.0-25
PP sizes: $PpSizes  |  TG tokens: $TgTokens  |  Reps: $Reps
================================================================

$($output -join "`n")
"@

$logContent | Out-File -FilePath $logFile -Encoding utf8
Write-Host ""
Write-Host "Log guardado en: $logFile" -ForegroundColor DarkGray

# ---- Parsear y resaltar resultados clave ----
Write-Host ""
Write-Host "=================================================================" -ForegroundColor Green
Write-Host "  RESUMEN" -ForegroundColor Green
Write-Host "=================================================================" -ForegroundColor Green

$tableLines = $output | Where-Object { $_ -match "qwen3next.*\|.*t/s" }
foreach ($line in $tableLines) {
    # Extraer test type y t/s
    if ($line -match "tg\d+") {
        Write-Host "  TG  $line" -ForegroundColor Green
    } elseif ($line -match "pp\d+") {
        Write-Host "  PP  $line" -ForegroundColor Cyan
    } else {
        Write-Host "      $line"
    }
}
Write-Host ""
