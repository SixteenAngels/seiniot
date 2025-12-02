@echo off
REM Quick install script - Installs cmake and other ESP-IDF tools
REM Run this first if cmake is missing

echo ========================================
echo Quick Install: ESP-IDF Tools
echo ========================================
echo.
echo This will install cmake and other required tools.
echo This may take several minutes...
echo.
pause

call INSTALL_CMAKE.cmd

if errorlevel 1 (
    echo.
    echo Installation had issues. You can also:
    echo 1. Run ESP-IDF Command Prompt (has tools pre-configured)
    echo 2. Install cmake manually from https://cmake.org/download/
    pause
    exit /b 1
)

echo.
echo ========================================
echo Installation complete!
echo ========================================
echo.
echo You can now run BUILD_BIN.cmd to build the firmware.
echo.
pause

