@echo off
REM Complete setup script that installs Python 3.11 and sets up ESP-IDF
REM This is the recommended solution for Python 3.14 compatibility issues

echo ========================================
echo ESP-IDF Setup with Python 3.11
echo ========================================
echo.
echo Python 3.14 has compatibility issues with ESP-IDF v5.5.1
echo This script will help you install Python 3.11 and set up ESP-IDF
echo.
echo Python 3.11 will be installed alongside Python 3.14
echo Your system Python 3.14 will remain unchanged
echo.
pause

REM Check if Python 3.11 is already installed
py -3.11 --version >nul 2>&1
if %errorlevel% equ 0 (
    echo.
    echo Python 3.11 is already installed!
    echo.
    py -3.11 --version
    echo.
    echo Proceeding to ESP-IDF setup...
    goto :setup_esp_idf
)

REM Check if Python 3.12 is available (also works)
py -3.12 --version >nul 2>&1
if %errorlevel% equ 0 (
    echo.
    echo Python 3.12 is already installed!
    echo.
    py -3.12 --version
    echo.
    echo Proceeding to ESP-IDF setup...
    goto :setup_esp_idf
)

echo.
echo Python 3.11 or 3.12 not found.
echo.
echo ========================================
echo Step 1: Download Python 3.11
echo ========================================
echo.

set PYTHON_URL=https://www.python.org/ftp/python/3.11.9/python-3.11.9-amd64.exe
set PYTHON_INSTALLER=%TEMP%\python-3.11.9-amd64.exe

echo Downloading Python 3.11.9...
echo URL: %PYTHON_URL%
echo.

powershell -Command "try { Invoke-WebRequest -Uri '%PYTHON_URL%' -OutFile '%PYTHON_INSTALLER%' -ErrorAction Stop; Write-Host 'Download complete!' } catch { Write-Host 'Download failed. Please download manually from:' ; Write-Host 'https://www.python.org/downloads/release/python-3119/' ; exit 1 }"

if not exist "%PYTHON_INSTALLER%" (
    echo.
    echo ERROR: Download failed
    echo.
    echo Please download Python 3.11 manually from:
    echo https://www.python.org/downloads/release/python-3119/
    echo.
    echo Or Python 3.12 from:
    echo https://www.python.org/downloads/release/python-3120/
    echo.
    pause
    exit /b 1
)

echo.
echo ========================================
echo Step 2: Install Python 3.11
echo ========================================
echo.
echo IMPORTANT: During installation:
echo   1. Check "Add Python 3.11 to PATH" (recommended)
echo   2. Choose "Install for all users" or "Install just for me"
echo   3. Click "Install Now"
echo.
echo After installation completes, press any key to continue...
echo.
start /wait "" "%PYTHON_INSTALLER%"

REM Verify installation
py -3.11 --version >nul 2>&1
if %errorlevel% neq 0 (
    echo.
    echo ERROR: Python 3.11 installation verification failed
    echo Please ensure Python 3.11 is installed and added to PATH
    echo.
    pause
    exit /b 1
)

echo.
echo Python 3.11 installed successfully!
py -3.11 --version
echo.

:setup_esp_idf
echo.
echo ========================================
echo Step 3: Setup ESP-IDF with Python 3.11
echo ========================================
echo.

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1

if not exist "%IDF_PATH%\install.bat" (
    echo ERROR: ESP-IDF not found at %IDF_PATH%
    pause
    exit /b 1
)

REM Determine which Python to use
set PYTHON_CMD=python.exe
py -3.11 --version >nul 2>&1
if %errorlevel% equ 0 (
    set PYTHON_CMD=py -3.11
    echo Using Python 3.11 via py launcher
) else (
    py -3.12 --version >nul 2>&1
    if %errorlevel% equ 0 (
        set PYTHON_CMD=py -3.12
        echo Using Python 3.12 via py launcher
    ) else (
        where python3.11 >nul 2>&1
        if %errorlevel% equ 0 (
            set PYTHON_CMD=python3.11
            echo Using Python 3.11 directly
        ) else (
            echo WARNING: Could not find Python 3.11 or 3.12
            echo Will try to use system Python (may fail with Python 3.14)
        )
    )
)

echo.
echo Installing ESP-IDF tools and Python environment...
echo This will take 10-15 minutes...
echo.

cd /d "%IDF_PATH%"

REM First install tools
echo [1/2] Installing ESP-IDF tools...
%PYTHON_CMD% tools\idf_tools.py install --targets=esp32s3
if errorlevel 1 (
    echo ERROR: Failed to install ESP-IDF tools
    pause
    exit /b 1
)

REM Then install Python environment
echo.
echo [2/2] Setting up Python environment...
%PYTHON_CMD% tools\idf_tools.py install-python-env
if errorlevel 1 (
    echo ERROR: Failed to set up Python environment
    pause
    exit /b 1
)

echo.
echo ========================================
echo Setup Complete!
echo ========================================
echo.
echo ESP-IDF is now configured with Python 3.11/3.12
echo.
echo You can now build the firmware:
echo   cd E:\seiniot
echo   BUILD_BIN.cmd
echo.
pause

