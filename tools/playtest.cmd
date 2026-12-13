@echo off
setlocal
cd /d "%~dp0.."
if not exist "zig-out\bin\buzzness-tycoon.exe" (
    echo Run zig build -Doptimize=ReleaseFast first.
    exit /b 1
)
if not exist output mkdir output
set "BT_WINDOWED=1"
set "BT_STEAM=0"
set "BT_AUTOPLAY=1"
set "BT_PHASE="
set "BT_DAYLEN=120"
set "BT_SAVE_PATH=%CD%\output\meadow.txt"
if /i "%~1"=="rain" (
    set "BT_PHASE=0.42"
    set "BT_SAVE_PATH=%CD%\output\rain.txt"
)
if /i "%~1"=="progression" (
    set "BT_DAYLEN="
    set "BT_SAVE_PATH=%CD%\output\progression.txt"
)
if /i "%~1"=="hive" (
    set "BT_SAVE_PATH=%CD%\output\hive.txt"
    if not exist output\hive.txt copy /y tools\hive-preview.txt output\hive.txt >nul
    if not exist output\hive.txt exit /b 1
)
"zig-out\bin\buzzness-tycoon.exe"
