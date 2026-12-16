@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "SRC=%~dp0"
set "OUT=%LOCALAPPDATA%\FerricPlaytest\fast"
set "ENGINE=Godot_v4.7-stable_win64.exe"
set "PACK=Ferric-local.pck"
if not defined LOCALAPPDATA goto fail
if not exist "%SRC%build\%PACK%" goto missing
if not exist "%SRC%tools\godot-4.7-windows\%ENGINE%" goto missing
echo [1/2] Updating Ferric runtime and prebuilt data. No editor import.
robocopy "%SRC%tools\godot-4.7-windows" "%OUT%" "%ENGINE%" /R:1 /W:1 /NJH /NJS /NP /NDL
if errorlevel 8 goto fail
robocopy "%SRC%build" "%OUT%" "%PACK%" /R:1 /W:1 /NJH /NJS /NP /NDL
if errorlevel 8 goto fail
if not exist "%OUT%\%PACK%" goto fail
if not exist "%OUT%\%ENGINE%" goto fail
echo [2/2] Starting Ferric. Log: "%OUT%\game.log"
pushd "%OUT%" || goto fail
start "Ferric" "%OUT%\%ENGINE%" --main-pack "%OUT%\%PACK%" --log-file "%OUT%\game.log"
if errorlevel 1 goto fail
popd
exit /b 0
:missing
echo Missing data or engine. Build from WSL using tools/build_playtest.sh local
:fail
echo Launch failed. Close any running Ferric game and try again.
pause
exit /b 1
