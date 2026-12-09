@echo off
rem Vuelve al perfil Basalt CENSURADO (pack NVFP4 stock). Doble clic con todo cerrado.
setlocal
set "BASE=E:\Workspace\Openclaw\strata-nvfp4"
> "%BASE%\strata-nvfp4\config\strata-profile.txt" echo basalt
echo  Perfil revertido a "basalt" (Qwen4-35B censurado en Basalt). Arranca start-hermes como siempre.
pause
