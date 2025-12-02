@echo off
REM Install Python 3.11 for ESP-IDF
REM This script downloads and installs Python 3.11 alongside your existing Python

echo ========================================
echo Installing Python 3.11 for ESP-IDF
echo ========================================
echo.
echo Python 3.14 is too new for ESP-IDF v5.5.1
echo We need to install Python 3.11 or 3.12
echo.
echo This will download Python 3.11 installer
echo You can install it alongside Python 3.14
echo.
pause

echo.
echo Downloading Python 3.11 installer...
echo.

REM Download Python 3.11.9 (stable version)
set PYTHON_URL=https://www.python.org/ftp/python/3.11.9/python-3.11.9-amd64.exe
set PYTHON_INSTALLER=%TEMP%\python-3.11.9-amd64.exe

echo Downloading from: %PYTHON_URL%
echo Saving to: %PYTHON_INSTALLER%
echo.

powershell -Command "Invoke-WebRequest -Uri '%PYTHON_URL%' -OutFile '%PYTHON_INSTALLER%'"

if exist "%PYTHON_INSTALLER%" (
    echo.
    echo Download complete!
    echo.
    echo ========================================
    echo Installing Python 3.11
    echo ========================================
    echo.
    echo IMPORTANT: During installation:
    echo   1. Check "Add Python 3.11 to PATH" (optional, but recommended)
    echo   2. Choose "Install for all users" or "Install just for me"
    echo   3. Click "Install Now"
    echo.
    echo After installation, run install.bat again from ESP-IDF directory
    echo.
    pause
    
    start "" "%PYTHON_INSTALLER%"
    
    echo.
    echo Python 3.11 installer launched.
    echo Please complete the installation, then:
    echo   1. Run: cd C:\Espressif\frameworks\esp-idf-v5.5.1
    echo   2. Run: install.bat
    echo.
) else (
    echo ERROR: Failed to download Python 3.11 installer
    echo.
    echo Please download manually from:
    echo https://www.python.org/downloads/release/python-3119/
    echo.
    echo Or use Python 3.12:
    echo https://www.python.org/downloads/release/python-3120/
    echo.
)

pause

