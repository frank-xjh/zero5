@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "PROJECT_DIR=%~dp0."
set "GODOT=%SCRIPT_DIR%..\tools\godot-4.7-windows\Godot_v4.7-stable_win64.exe"
set "GODOT_CONSOLE=%SCRIPT_DIR%..\tools\godot-4.7-windows\Godot_v4.7-stable_win64_console.exe"

if not exist "%GODOT%" (
  echo Godot 4.7 Windows executable was not found:
  echo %GODOT%
  pause
  exit /b 1
)
if not exist "%GODOT_CONSOLE%" (
  echo Godot 4.7 Windows console executable was not found:
  echo %GODOT_CONSOLE%
  pause
  exit /b 1
)

echo Checking imported assets...
"%GODOT_CONSOLE%" --headless --path "%PROJECT_DIR%" --import
if errorlevel 1 (
  echo Asset import failed. See the messages above.
  pause
  exit /b 1
)

start "Rockman Zero 5" "%GODOT%" --path "%PROJECT_DIR%" %*
