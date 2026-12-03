@echo off
rem ============================================================
rem  Servidor de MI RPG (sin ventana de juego)
rem  1) Editá la ruta de Godot (conviene la version "console").
rem  2) Doble clic. Dejá la ventana abierta mientras haya gente jugando.
rem  Puerto UDP 7777 (config\config.json -> red.puerto). Permitilo en el firewall.
rem ============================================================
set GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe

cd /d "%~dp0"
if not exist "%GODOT%" (
  echo No se encontro Godot en: %GODOT%
  echo Edita este archivo y pone la ruta correcta en la linea "set GODOT=".
  pause
  exit /b 1
)
echo Registrando el proyecto (solo la primera vez tarda)...
"%GODOT%" --headless --path . --import
echo.
echo Iniciando el servidor...
"%GODOT%" --headless --path . -- --servidor
echo.
echo El servidor se detuvo.
pause
