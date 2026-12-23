@echo off
cd /d "%~dp0"
rem ---    Perfil Strata (Cocobot 2026-10-25): normal | uncensored. Lo leen start-hermes.ps1 Y el broker
rem --- (ambos lanzan este .cmd) -> config\cocobot-<perfil>.json se copia a config\cocobot.json.
set "STRATA_PROFILE=normal"
if exist "config\strata-profile.txt" set /p STRATA_PROFILE=<"config\strata-profile.txt"
rem --- Perfiles basalt-* = motor Basalt, sin cocobot-*.json propio ---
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
if /i "%STRATA_PROFILE%"=="basalt-nemo" goto basalt_nemo
if /i "%STRATA_PROFILE%"=="muse" goto muse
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
if not defined BASALT_CFG set "BASALT_CFG=basalt_config-mxfp8.json"
if /i "%BASALT_CFG%"=="basalt_config-mxfp8-uncensored.json" if not exist "E:\Workspace\Openclaw\basalt\vectors\qwen4-35b-a3b-refusal-direction.gguf" (
  echo [start-cocobot] falta el cvec, uso el censurado
  set "BASALT_CFG=basalt_config-mxfp8.json"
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
if not exist "E:\Workspace\Openclaw\basalt\models\qwen4-mxfp8\Qwen4-35B-A3B-MXFP8.basalt" (
  echo [start-cocobot] falta el pack MXFP8, vuelvo a normal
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

:basalt_nemo
rem --- 2026-12-18 (Cocobot): perfil "basalt-nemo" = Mistral 5 Nano 95B-A7B via Basalt 0.9.0 oficial + pack jesdga (ctx 512K, kv fp8, vision, expert-cache 4350). Fallback: basalt-mxfp8 ---
if exist "E:\Workspace\Openclaw\basalt-nemo\basalt-nemo-fail.flag" (
  echo [start-cocobot] basalt-nemo fallo antes ^(borra basalt-nemo\basalt-nemo-fail.flag para reintentar^), arranco basalt-mxfp8
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0basalt-nemo-loop-breaker.ps1"
if errorlevel 1 (
  echo [start-cocobot] loop breaker de nemo activo, arranco basalt-mxfp8
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
if not exist "E:\Workspace\Openclaw\basalt\bin\basalt.exe" (
  echo [start-cocobot] falta basalt.exe, arranco basalt-mxfp8
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
if not exist "E:\Workspace\Openclaw\basalt-nemo\models\Mistral-5-Nano-Preview-MXFP4.basalt" (
  echo [start-cocobot] falta el pack de Mistral 5 Nano, arranco basalt-mxfp8
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
rem la api-key la define cada rama (Strata/basalt); esta rama entra por goto y debe fijarla ella misma
set "STRATA_API_KEY=PONER_API_KEY_AQUI"
title Basalt - Mistral 5 Nano :8097
echo [start-cocobot] perfil: basalt-nemo ^(Mistral 5 Nano, Basalt 0.9.0, ctx 512K, :8097^)
echo [start-cocobot] el motor corre en primer plano; esta ventana muestra los logs en vivo.
echo [start-cocobot] tambien se guardan en E:\Workspace\Openclaw\basalt-nemo\serve.log
del /q "E:\Workspace\Openclaw\basalt-nemo\basalt-nemo-ok.flag" 2>nul
set "PATH=E:\Workspace\Openclaw\basalt\win-tools\ninja;%PATH%"
rem vigilante en segundo plano: comprueba la carga sin bloquear esta ventana
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','%~dp0basalt-nemo-fallback-check.ps1' -WindowStyle Hidden"
rem motor en primer plano: igual que el daily (logs en ventana + serve.log)
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; & 'E:\Workspace\Openclaw\basalt\bin\basalt.exe' serve --config 'E:\Workspace\Openclaw\basalt-nemo\basalt_config-nemo.json' --api-key %STRATA_API_KEY% --python '%USERPROFILE%\AppData\Local\Programs\Python\Python312\python.exe' *>&1 | ForEach-Object { $_; Out-File -InputObject $_ -Append -Encoding utf8 'E:\Workspace\Openclaw\basalt-nemo\serve.log' }; exit $LASTEXITCODE"
echo [start-cocobot] basalt termino, codigo de salida %ERRORLEVEL%
rem solo hay fallback si ESTE arranque no cargo y no hay otro motor arrancando ni sirviendo (relevos del broker)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0basalt-nemo-after-exit.ps1"
if not errorlevel 1 exit /b 0
echo [start-cocobot] basalt-nemo no cargo; vuelvo a basalt-mxfp8
echo basalt-mxfp8> "config\strata-profile.txt"
set "BASALT_CFG=basalt_config-mxfp8.json"
goto basalt

:muse
set "MUSEDIR=E:\Workspace\Openclaw\models\muse-glimmer-1.5-nvfp4"
set "MUSELLAMA=E:\Workspace\Openclaw\llama.cpp-src\build-cuda\bin"
if not exist "%MUSEDIR%\Muse-Glimmer-1.5-30B-NVFP4.gguf" (
  echo [start-cocobot] falta el GGUF de Muse, arranco basalt-mxfp8
  echo basalt-mxfp8> "config\strata-profile.txt"
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
if not exist "%MUSELLAMA%\llama-server.exe" (
  echo [start-cocobot] falta llama-server.exe de Muse, arranco basalt-mxfp8
  echo basalt-mxfp8> "config\strata-profile.txt"
  set "BASALT_CFG=basalt_config-mxfp8.json"
  goto basalt
)
title Muse Glimmer 1.5 NVFP4 - Q8_0 KV 1M shared pool parallel 4 :8097
echo [start-cocobot] perfil: muse (Unsloth NVFP4, pool KV unificado 1M sin cap por slot, KV Q8_0, parallel 4, :8097)
"%MUSELLAMA%\llama-server.exe" --model "%MUSEDIR%\Muse-Glimmer-1.5-30B-NVFP4.gguf" --mmproj "%MUSEDIR%\mmproj-Muse-Glimmer-1.5-30B-Q4_K_M.gguf" --alias muse-glimmer-1.5 --host 0.0.0.0 --port 8097 --jinja --flash-attn on -ngl 99 --no-mmproj-offload --load-mode mmap --lazy-mode off --poll 100 --prio 2 -t 16 -tb 16 -c 1048576 --parallel 4 --kv-unified -b 512 -ub 512 -ctk q8_0 -ctv q8_0 --spec-type draft-dflash2 --spec-draft-model "%MUSEDIR%\dflash\dflash-Muse-Glimmer-1.5-30B-NVFP4.gguf" --spec-draft-ngl all --spec-draft-n-max 8 -ctkd q8_0 -ctvd q8_0 --image-max-tokens 4096 --temp 1.0 --top-p 0.95 --top-k 64 --min-p 0.0 --timeout 3600 --seed 42 --log-file "%MUSEDIR%\llama-server.log"
echo [start-cocobot] llama-server muse termino (codigo %ERRORLEVEL%)
rem solo hay fallback si ESTE arranque no cargo y no hay otro motor arrancando ni sirviendo (relevos del broker)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0muse-after-exit.ps1"
if not errorlevel 1 exit /b 0
echo [start-cocobot] Muse fallo; arranco basalt-mxfp8
echo basalt-mxfp8> "config\strata-profile.txt"
set "BASALT_CFG=basalt_config-mxfp8.json"
goto basalt


:set_profile_normal
rem --- Reescribe solo la linea 1 de strata-profile.txt, conservando los comentarios '#'
(echo normal& findstr /b "#" "config\strata-profile.txt")> "config\strata-profile.tmp"
move /y "config\strata-profile.tmp" "config\strata-profile.txt" >nul
exit /b 0
rem --- Pausa al terminar (desactivada 2026-10-14). Descomentar las 3 lineas para ver errores si Strata muere al arrancar ---
rem echo.
rem echo [start-cocobot] El servidor ha terminado (codigo %ERRORLEVEL%%). Pulsa una tecla para cerrar la ventana.
rem pause >nul
