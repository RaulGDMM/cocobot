@echo off
rem Pasa al perfil Basalt SIN CENSURA (pack NVFP4 Heretic). Doble clic con todo cerrado.
setlocal
set "BASE=E:\Workspace\Openclaw\strata-nvfp4"
> "%BASE%\strata-nvfp4\config\strata-profile.txt" echo basalt-uncensored
echo  Perfil cambiado a "basalt-uncensored" (Qwen4-35B Heretic en Basalt). Arranca start-hermes como siempre.
pause
