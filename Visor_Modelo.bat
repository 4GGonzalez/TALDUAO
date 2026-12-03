@echo off
rem ============================================================
rem  VISOR DE MODELOS de MI RPG
rem  Arrastra un archivo .glb sobre este .bat (o: Visor_Modelo.bat modelo.glb [arma.glb])
rem  Edita la ruta de Godot si hace falta.
rem ============================================================
set GODOT=C:\Godot\Godot_v4.7.2-stable_win64.exe
cd /d "%~dp0"
if "%~1"=="" (
  echo Arrastra un archivo .glb sobre este .bat.
  pause
  exit /b 1
)
if "%~2"=="" (
  "%GODOT%" --path . res://escenas/visor_modelo.tscn -- "%~1"
) else (
  "%GODOT%" --path . res://escenas/visor_modelo.tscn -- "%~1" "--arma=%~2"
)
