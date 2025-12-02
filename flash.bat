@echo off
REM Flash script for SEIN-IoT firmware to ESP32-S3 on COM4
REM This script sets up ESP-IDF environment and flashes the firmware

echo ========================================
echo SEIN-IoT Firmware Flash Script
echo ========================================
echo.

REM Set ESP-IDF paths
set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env

REM Check if ESP-IDF is installed
if not exist "%IDF_PATH%\idf.py" (
    echo ERROR: ESP-IDF not found at %IDF_PATH%
    echo Please install ESP-IDF first.
    pause
    exit /b 1
)

REM Set Python path
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

REM Check if Python environment exists
if not exist "%PYTHON%" (
    echo ERROR: Python environment not found at %IDF_PYTHON_ENV_PATH%
    echo Please run install.bat first from ESP-IDF directory.
    pause
    exit /b 1
)

echo Setting up ESP-IDF environment...
set PATH=%IDF_PYTHON_ENV_PATH%\Scripts;%PATH%

REM Navigate to project directory
cd /d "%~dp0"
echo Current directory: %CD%
echo.

REM Set target
echo Setting target to ESP32-S3...
"%PYTHON%" "%IDF_PATH%\tools\idf.py" set-target esp32s3
if errorlevel 1 (
    echo ERROR: Failed to set target
    pause
    exit /b 1
)
echo.

REM Build the project
echo Building firmware...
"%PYTHON%" "%IDF_PATH%\tools\idf.py" -p COM4 build
if errorlevel 1 (
    echo ERROR: Build failed
    pause
    exit /b 1
)
echo.

REM Flash to device
echo ========================================
echo Flashing firmware to ESP32-S3 on COM4...
echo ========================================
echo.
echo Make sure ESP32-S3 is connected to COM4
echo Press any key to continue or Ctrl+C to cancel...
pause >nul
echo.

"%PYTHON%" "%IDF_PATH%\tools\idf.py" -p COM4 flash monitor

echo.
echo ========================================
echo Flash complete!
echo ========================================
pause

