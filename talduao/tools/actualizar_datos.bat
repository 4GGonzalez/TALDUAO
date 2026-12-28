@echo off
cd /d "%~dp0\.."
python tools\excel_a_datos.py
if errorlevel 1 goto fin
python tools\generar_mapa.py
:fin
pause
