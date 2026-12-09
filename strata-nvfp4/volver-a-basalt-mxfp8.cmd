@echo off
rem Pasa al perfil Basalt MODO CALIDAD + CENSURA (pack MXFP8, kv int8, ctx 512K). Doble clic con todo cerrado.
setlocal
set "BASE=E:\Workspace\Openclaw\strata-nvfp4"
> "%BASE%\strata-nvfp4\config\strata-profile.txt" echo basalt-mxfp8
echo  Perfil cambiado a "basalt-mxfp8" (Qwen4-35B MXFP8 calidad, censurado). Arranca start-hermes como siempre.
pause
