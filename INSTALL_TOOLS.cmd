@echo off
REM Install ESP-IDF tools (cmake, ninja, etc.)
REM This script helps install missing ESP-IDF tools

setlocal enabledelayedexpansion

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

echo ========================================
echo ESP-IDF Tools Installation Helper
echo ========================================
echo.

if not exist "%IDF_PATH%" (
    echo ERROR: ESP-IDF not found at %IDF_PATH%
    pause
    exit /b 1
)

if not exist "%PYTHON%" (
    echo ERROR: Python not found at %PYTHON%
    pause
    exit /b 1
)

echo This will install ESP-IDF tools (cmake, ninja, etc.)
echo.
echo Option 1: Install via ESP-IDF install.bat
if exist "%IDF_PATH%\install.bat" (
    echo   Found install.bat at: %IDF_PATH%\install.bat
    echo   This will install all required tools.
    echo.
    set /p choice1="Run install.bat? (Y/N): "
    if /i "!choice1!"=="Y" (
        echo.
        echo Running install.bat...
        cd /d "%IDF_PATH%"
        call install.bat
        cd /d "%~dp0"
        echo.
        echo Installation complete!
        goto :check
    )
) else (
    echo   install.bat not found at %IDF_PATH%
)

echo.
echo Option 2: Install tools via idf_tools.py
echo   This will install only the required tools.
echo.
set /p choice2="Install tools via idf_tools.py? (Y/N): "
if /i "!choice2!"=="Y" (
    echo.
    echo Installing ESP-IDF tools...
    "%PYTHON%" "%IDF_PATH%\tools\idf_tools.py" install
    if errorlevel 1 (
        echo ERROR: Tool installation failed
        pause
        exit /b 1
    )
    echo.
    echo Installation complete!
    goto :check
)

echo.
echo Option 3: Install cmake separately
echo   You can download cmake from: https://cmake.org/download/
echo   Or install via chocolatey: choco install cmake
echo.
set /p choice3="Open cmake download page? (Y/N): "
if /i "!choice3!"=="Y" (
    start https://cmake.org/download/
)

:check
echo.
echo ========================================
echo Verifying installation...
echo ========================================
echo.

REM Check for cmake
where cmake >nul 2>&1
if errorlevel 1 (
    echo ✗ cmake not found in PATH
    echo   Please add cmake to your system PATH or run export.bat
) else (
    echo ✓ cmake found
    cmake --version | findstr /C:"version"
)

REM Check for ninja
where ninja >nul 2>&1
if errorlevel 1 (
    echo ✗ ninja not found in PATH
) else (
    echo ✓ ninja found
    ninja --version
)

echo.
echo ========================================
echo Next Steps:
echo ========================================
echo.
echo 1. If tools are installed, run BUILD_BIN.cmd to build firmware
echo 2. Or run QUICK_FLASH.cmd to build and flash automatically
echo 3. Make sure to run export.bat or set up PATH correctly
echo.
pause

