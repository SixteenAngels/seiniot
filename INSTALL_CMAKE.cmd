@echo off
REM Install cmake for ESP-IDF
REM This script installs cmake using ESP-IDF tools

setlocal enabledelayedexpansion

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

echo ========================================
echo Installing CMake for ESP-IDF
echo ========================================
echo.

if not exist "%PYTHON%" (
    echo ERROR: Python not found
    pause
    exit /b 1
)

echo Installing ESP-IDF tools (cmake, ninja, etc.)...
echo This may take a few minutes...
echo.

cd /d "%IDF_PATH%"
"%PYTHON%" tools\idf_tools.py install

echo.
echo Verifying installation...
where cmake >nul 2>&1
if errorlevel 1 (
    echo WARNING: cmake not in PATH after installation
    echo You may need to run export.bat or restart the terminal
) else (
    echo ✓ cmake found
)

where ninja >nul 2>&1
if errorlevel 1 (
    echo WARNING: ninja not in PATH after installation
    echo You may need to run export.bat or restart the terminal
) else (
    echo ✓ ninja found
)

if errorlevel 1 (
    echo.
    echo ERROR: Installation failed
    echo.
    echo Alternative: Install cmake manually from https://cmake.org/download/
    echo Then add it to your system PATH
    pause
    exit /b 1
)

echo.
echo ========================================
echo Installation Complete!
echo ========================================
echo.
echo CMake should now be available.
echo Run BUILD_BIN.cmd to build the firmware.
echo.
pause

