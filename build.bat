@echo off
REM Build script for SEIN-IoT firmware
REM Make sure ESP-IDF environment is activated before running this script

echo ========================================
echo SEIN-IoT Firmware Build Script
echo ========================================
echo.

REM Check if idf.py is available
where idf.py >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: idf.py not found!
    echo.
    echo Please activate ESP-IDF environment first:
    echo   1. Open ESP-IDF Command Prompt, OR
    echo   2. Run: . %IDF_PATH%\export.bat (or export.sh on Linux/Mac)
    echo.
    pause
    exit /b 1
)

echo Setting target to ESP32-S3...
idf.py set-target esp32s3
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to set target
    pause
    exit /b 1
)

echo.
echo Building firmware...
idf.py build
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo ERROR: Build failed!
    pause
    exit /b 1
)

echo.
echo ========================================
echo Build completed successfully!
echo ========================================
echo.
echo To flash the firmware, run:
echo   idf.py flash
echo.
echo To flash and monitor, run:
echo   idf.py flash monitor
echo.
pause

