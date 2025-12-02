@echo off
REM Setup ESP-IDF Python Environment
REM Run this script to create the Python virtual environment for ESP-IDF

echo ========================================
echo ESP-IDF Python Environment Setup
echo ========================================
echo.

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1

if not exist "%IDF_PATH%\install.bat" (
    echo ERROR: ESP-IDF not found at %IDF_PATH%
    echo Please install ESP-IDF first.
    pause
    exit /b 1
)

echo This will create the Python virtual environment for ESP-IDF.
echo This may take 10-15 minutes...
echo.
pause

cd /d "%IDF_PATH%"
call install.bat

echo.
echo ========================================
echo Setup Complete!
echo ========================================
echo.
echo You can now build the firmware using BUILD_BIN.cmd
echo.
pause

