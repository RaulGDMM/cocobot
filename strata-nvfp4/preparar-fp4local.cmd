@echo off
rem ============================================================
rem  Prepara el pack NVIDIA FP4-Local para Strata (perfil fp4local)
rem  Doble clic DESPUES de cerrar todo (Wallpaper Engine, juegos, etc.)
rem  Tarda ~20-40 min. Al terminar pone el perfil fp4local como activo.
rem  Reversible con volver-a-normal.cmd
rem ============================================================
setlocal
set "BASE=E:\Workspace\Openclaw\strata-nvfp4"
set "OUT=%BASE%\strata-nvfp4\models\fp4-local"
set "LOG=%BASE%\prepare-fp4local.log"

rem --- guardia: negarse si Strata sigue vivo (proteccion RAM) ---
powershell -NoProfile -Command "if (Get-Process strata -ErrorAction SilentlyContinue) { exit 1 }"
if errorlevel 1 (
  echo.
  echo  [NO] Strata sigue en ejecucion. Cierra todo primero
  echo       (start-hermes / la ventana del servidor) y vuelve a ejecutar esto.
  echo       Motivo: la conversion necesita la RAM libre que ocupa el engine.
  pause
  exit /b 1
)

echo  Cerrando el servidor de Strata si queda alguno en :8097 ...
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*serve.server*--engine strata*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"

echo.
echo  [1/2] Convirtiendo NVIDIA FP4-Local -^> pack Strata (~20-40 min, no cierres esta ventana)
echo        Log: %LOG%
wsl.exe -u root -e bash -lc "cd /root/.hermes/cache/scratch && fp4-venv/bin/python strata-up/tools/nvfp4_local_pack.py prepare --model /mnt/e/Workspace/Openclaw/strata-nvfp4/fp4local-src --out /mnt/e/Workspace/Openclaw/strata-nvfp4/strata-nvfp4/models/fp4-local" > "%LOG%" 2>&1
if errorlevel 1 (
  echo.
  echo  [FALLO] La conversion dio error. Ultimas lineas del log:
  powershell -NoProfile -Command "Get-Content '%LOG%' -Tail 12"
  echo  Puedes reintentar: este script retoma donde lo dejo (preparar-fp4local.cmd otra vez).
  echo  El perfil sigue en el anterior; nada cambiado.
  pause
  exit /b 1
)

echo.
echo  [2/2] Convirtiendo OK. Activando perfil fp4local (censurado, NVIDIA QAD).
> "%BASE%\strata-nvfp4\config\strata-profile.txt" echo fp4local

echo.
echo  ============================================================
echo   LISTO. Ahora arranca HERMES como siempre (start-hermes).
echo   Si algo fuese mal al arrancar, doble clic en volver-a-normal.cmd
echo   (vuelve al NVFP4-GPTQ de siempre) y reabre.
echo  ============================================================
pause
