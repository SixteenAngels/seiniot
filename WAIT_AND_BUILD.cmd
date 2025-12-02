@echo off
REM Wait for Python environment to be ready, then build

echo ========================================
echo Waiting for Python Environment Setup
echo ========================================
echo.

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set PYTHON_ENV=C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe

echo Checking if Python environment exists...
echo.

REM Wait up to 15 minutes for environment to be created
set /a count=0
set /a max_wait=90

:wait_loop
if exist "%PYTHON_ENV%" (
    echo Python environment found!
    echo.
    echo Verifying required packages...
    "%PYTHON_ENV%" -c "import click" 2>nul
    if %errorlevel% equ 0 (
        echo Required packages installed!
        echo.
        echo ========================================
        echo Starting Build
        echo ========================================
        echo.
        cd /d "%~dp0"
        call BUILD_BIN.cmd
        exit /b %errorlevel%
    ) else (
        echo Environment exists but packages not ready yet...
        echo Waiting a bit more...
        timeout /t 10 >nul 2>&1
        set /a count+=1
        if %count% lss %max_wait% goto :wait_loop
        echo.
        echo ERROR: Environment exists but packages not installed
        echo Please run: cd %IDF_PATH% ^&^& py -3.11 tools\idf_tools.py install-python-env
        pause
        exit /b 1
    )
) else (
    echo Environment not ready yet... (waiting %count%/%max_wait%)
    timeout /t 10 >nul 2>&1
    set /a count+=1
    if %count% lss %max_wait% goto :wait_loop
    echo.
    echo ERROR: Python environment not created after 15 minutes
    echo Please run: cd %IDF_PATH% ^&^& py -3.11 tools\idf_tools.py install-python-env
    pause
    exit /b 1
)

