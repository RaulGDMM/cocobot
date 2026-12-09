@echo off
cd /d "%~dp0"
rem ---    Perfil Strata (Cocobot 2026-10-25): normal | uncensored. Lo leen start-hermes.ps1 Y el broker
rem --- (ambos lanzan este .cmd) -> config\cocobot-<perfil>.json se copia a config\cocobot.json.
set "STRATA_PROFILE=normal"
if exist "config\strata-profile.txt" set /p STRATA_PROFILE=<"config\strata-profile.txt"
rem --- 2026-11-08 (Cocobot): perfil "basalt" = motor A/B alternativo, sin cocobot-*.json propio ---
rem --- 2026-12-08 (Cocobot): perfil "basalt-uncensored" = mismo Basalt con cvec-vectors uncensored ---
if /i "%STRATA_PROFILE%"=="basalt-uncensored" (
  set "BASALT_CFG=basalt_config-uncensored.json"
  goto basalt
)
rem --- 2026-12-09 (Cocobot): perfil "basalt-mxfp8-uncensored" = modo calidad MXFP8 + cvec uncensored ---
if /i "%STRATA_PROFILE%"=="basalt-mxfp8-uncensored" (
  set "BASALT_CFG=basalt_config-mxfp8-uncensored.json"
  goto basalt
)
rem --- 2026-12-09 (Cocobot): perfil "basalt-mxfp8" = modo calidad MXFP8 CENSURADO (kv int8, ctx 512K) ---
if /i "%STRATA_PROFILE%"=="basalt-mxfp8" (
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
if /i "%STRATA_PROFILE%"=="basalt" goto basalt
rem --- 2026-12-04 (Cocobot): perfil "qwen4" = llama.cpp Qwen4-35B-A3B (A/B test, fallback normal) ---
if /i "%STRATA_PROFILE%"=="qwen4" goto qwen4
if not exist "config\cocobot-%STRATA_PROFILE%.json" (
  echo [start-cocobot] perfil desconocido "%STRATA_PROFILE%", uso normal
  set "STRATA_PROFILE=normal"
)
copy /y "config\cocobot-%STRATA_PROFILE%.json" "config\cocobot.json" >nul
echo [start-cocobot] perfil Strata: %STRATA_PROFILE%
set "STRATA_API_KEY=PONER_API_KEY_AQUI"
rem --- Monitor UI en 8891 (Cocobot 2026-11-02): serve/app_ui.py lee STRATA_APP_UI_PORT SOLO del
rem --- entorno del proceso; el bloque "env" del config NUNCA llega ahi (config_environ copia
rem --- os.environ). Sin este set el Monitor se come el 8791 del broker ComfyUI -> WinError 10048.
set "STRATA_APP_UI_PORT=8891"
:strata
".venv-serve\Scripts\python.exe" -m serve.server --engine strata --config config\cocobot.json --host 0.0.0.0 --port 8097 %*
goto :eof

:basalt
if not defined BASALT_CFG set "BASALT_CFG=basalt_config.json"
rem --- 2026-12-09 (Cocobot): el modo calidad necesita el pack MXFP8; si falta, cae al censurado NVFP4 ---
if /i "%BASALT_CFG%"=="basalt_config-mxfp8.json" if not exist "E:\Workspace\Openclaw\basalt\models\qwen4-mxfp8\Qwen4-35B-A3B-MXFP8.basalt" (
  echo [start-cocobot] falta el pack MXFP8, uso el censurado
  set "BASALT_CFG=basalt_config.json"
)
if /i "%BASALT_CFG%"=="basalt_config-mxfp8-uncensored.json" if not exist "E:\Workspace\Openclaw\basalt\models\qwen4-mxfp8\Qwen4-35B-A3B-MXFP8.basalt" (
  echo [start-cocobot] falta el pack MXFP8, uso el censurado
  set "BASALT_CFG=basalt_config.json"
)
if /i "%BASALT_CFG%"=="basalt_config-mxfp8-uncensored.json" if not exist "E:\Workspace\Openclaw\basalt\vectors\qwen4-35b-a3b-refusal-direction.gguf" (
  echo [start-cocobot] falta el cvec, uso el censurado
  set "BASALT_CFG=basalt_config.json"
)
if /i "%BASALT_CFG%"=="basalt_config-uncensored.json" if not exist "E:\Workspace\Openclaw\basalt\vectors\qwen4-35b-a3b-refusal-direction.gguf" (
  echo [start-cocobot] falta el cvec uncensored, uso el censurado
  set "BASALT_CFG=basalt_config.json"
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:\Workspace\Openclaw\basalt\set-budget.ps1" -ConfigFile "E:\Workspace\Openclaw\basalt\%BASALT_CFG%"             
set "STRATA_API_KEY=PONER_API_KEY_AQUI"
set "STRATA_APP_UI_PORT=8891"
if not exist "E:\Workspace\Openclaw\basalt\bin\basalt.exe" (
  echo [start-cocobot] basalt.exe no existe, vuelvo a normal
  call :set_profile_normal
  copy /y "config\cocobot-normal.json" "config\cocobot.json" >nul
  goto strata
)
echo [start-cocobot] perfil: basalt ^(engine A/B, config %BASALT_CFG%^)
set "PATH=E:\Workspace\Openclaw\basalt\win-tools\ninja;%PATH%"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; & 'E:\Workspace\Openclaw\basalt\bin\basalt.exe' serve --config 'E:\Workspace\Openclaw\basalt\%BASALT_CFG%' --api-key '%STRATA_API_KEY%' --python '%USERPROFILE%\AppData\Local\Programs\Python\Python312\python.exe' *>&1 | ForEach-Object { $_; Out-File -InputObject $_ -Append -Encoding utf8 'E:\Workspace\Openclaw\basalt\serve.log' }; exit $LASTEXITCODE"
echo [start-cocobot] basalt termino ^(codigo %ERRORLEVEL%%^)
if errorlevel 1 (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:\Workspace\Openclaw\basalt\fallback-check.ps1"     
  exit /b 1
)
exit /b 0

:qwen4
set "Q4DIR=E:\Workspace\Openclaw\models\qwen4-35b-a3b"
set "Q4LLAMA=E:\Workspace\Openclaw\llama-cpp"
if not exist "%Q4DIR%\UD-Q4_K_XL\Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf" (
  echo [start-cocobot] falta el GGUF de qwen4, vuelvo a normal
  call :set_profile_normal
  copy /y "config\cocobot-normal.json" "config\cocobot.json" >nul
  goto strata
)
powershell.exe -NoProfile -Command "$c=0; if (Test-Path '%Q4DIR%\llama-server.log') { $c=(Get-Content '%Q4DIR%\llama-server.log' | Measure-Object -Line).Lines }; Set-Content -Path '%Q4DIR%\.q4-load-offset' -Value $c"
echo [start-cocobot] perfil: qwen4 ^(llama.cpp Qwen4-35B-A3B UD-Q4_K_XL en :8097^)
"%Q4LLAMA%\llama-server.exe" --model "%Q4DIR%\UD-Q4_K_XL\Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf" --mmproj "%Q4DIR%\mmproj-F16.gguf" --alias qwen4-35b --host 0.0.0.0 --port 8097 --jinja --flash-attn on -ngl 99 --no-mmproj-offload --no-host -fit off -ot "per_layer_token_embd=CPU" --load-mode mmap --lazy-mode off --poll 100 --prio 2 -t 16 -tb 16 -c 262144 --parallel 1 -b 2048 -ub 512 -ctk q8_0 -ctv q5_1 --spec-type draft-mtp --spec-draft-n-max 2 --spec-draft-n-ubatch 128 -ctkd q8_0 -ctvd q8_0 --checkpoint-min-step 2048 --no-prefill-assistant --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0 --timeout 3600 --seed 42 --log-file "%Q4DIR%\llama-server.log"
echo [start-cocobot] llama-server qwen4 termino ^(codigo %ERRORLEVEL%^)
if errorlevel 1 (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%Q4DIR%\qwen4-fallback-check.ps1"
  exit /b 1
)
exit /b 0
:set_profile_normal
rem --- Reescribe solo la linea 1 de strata-profile.txt, conservando los comentarios '#'
(echo normal& findstr /b "#" "config\strata-profile.txt")> "config\strata-profile.tmp"
move /y "config\strata-profile.tmp" "config\strata-profile.txt" >nul
exit /b 0
rem --- Pausa al terminar (desactivada 2026-10-14). Descomentar las 3 lineas para ver errores si Strata muere al arrancar ---
rem echo.
rem echo [start-cocobot] El servidor ha terminado (codigo %ERRORLEVEL%%). Pulsa una tecla para cerrar la ventana.
rem pause >nul
