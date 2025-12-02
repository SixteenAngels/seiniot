@echo off
REM Build firmware and create .bin file for easy flashing
REM This script builds the firmware and shows where the .bin file is located

setlocal enabledelayedexpansion

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

cd /d "%~dp0"

echo ========================================
echo SEIN-IoT: Building Firmware Binary
echo ========================================
echo.

if not exist "%PYTHON%" (
    echo Python environment not found at %PYTHON%
    echo.
    echo Attempting to create Python environment automatically...
    echo This may take 5-10 minutes...
    echo.
    
    REM Try to find Python 3.11 or 3.12
    py -3.11 --version >nul 2>&1
    if %errorlevel% equ 0 (
        echo Found Python 3.11 - creating ESP-IDF environment...
        cd /d "%IDF_PATH%"
        py -3.11 tools\idf_tools.py install-python-env
        if errorlevel 1 (
            echo.
            echo ERROR: Failed to create Python environment
            echo Please run manually: cd C:\Espressif\frameworks\esp-idf-v5.5.1 ^&^& py -3.11 tools\idf_tools.py install-python-env
            pause
            exit /b 1
        )
        cd /d "%~dp0"
        REM Check if environment was created
        if exist "%PYTHON%" (
            echo Python environment created successfully!
            goto :python_found
        )
    )
    
    py -3.12 --version >nul 2>&1
    if %errorlevel% equ 0 (
        echo Found Python 3.12 - creating ESP-IDF environment...
        cd /d "%IDF_PATH%"
        py -3.12 tools\idf_tools.py install-python-env
        if errorlevel 1 (
            echo.
            echo ERROR: Failed to create Python environment
            pause
            exit /b 1
        )
        cd /d "%~dp0"
        if exist "%PYTHON%" (
            echo Python environment created successfully!
            goto :python_found
        )
    )
    
    echo.
    echo ERROR: Could not create Python environment
    echo Please run manually: cd C:\Espressif\frameworks\esp-idf-v5.5.1 ^&^& py -3.11 tools\idf_tools.py install-python-env
    echo.
    pause
    exit /b 1
)

:python_found

if not exist "idf_wrapper.py" (
    echo ERROR: idf_wrapper.py not found
    pause
    exit /b 1
)

REM Set up ESP-IDF environment
echo Setting up ESP-IDF environment...
set IDF_TOOLS_PATH=%USERPROFILE%\.espressif

REM CRITICAL: Clear XTENSA_GNU_CONFIG to prevent conflicts
REM ESP-IDF will set it correctly via cmake command line
if defined XTENSA_GNU_CONFIG (
    echo Clearing XTENSA_GNU_CONFIG from CMD environment...
    set XTENSA_GNU_CONFIG=
)

REM Try to find and add cmake to PATH manually
if exist "%IDF_TOOLS_PATH%\tools" (
    for /d %%t in ("%IDF_TOOLS_PATH%\tools\*") do (
        if exist "%%t\bin\cmake.exe" (
            set "PATH=%%t\bin;%PATH%"
            echo Found cmake in %%t\bin
        )
        if exist "%%t\Scripts\cmake.exe" (
            set "PATH=%%t\Scripts;%PATH%"
            echo Found cmake in %%t\Scripts
        )
    )
)
echo.

echo [1/2] Setting target to ESP32-S3...
if not exist "sdkconfig" (
    "%PYTHON%" idf_wrapper.py set-target esp32s3
    if errorlevel 1 (
        echo ERROR: Failed to set target
        pause
        exit /b 1
    )
) else (
    echo Target already configured.
)
echo.

echo [2/2] Building firmware...
"%PYTHON%" idf_wrapper.py build
if errorlevel 1 (
    echo.
    echo ERROR: Build failed
    pause
    exit /b 1
)

echo.
echo ========================================
echo Build Complete!
echo ========================================
echo.

REM Create seiniot_bin folder if it doesn't exist
if not exist "seiniot_bin" (
    mkdir seiniot_bin
    echo Created folder: seiniot_bin
)

REM Find and copy the .bin file
set BIN_COPIED=0
if exist "build\sein-iot.bin" (
    copy "build\sein-iot.bin" "seiniot_bin\sein-iot.bin" >nul
    echo Copied: build\sein-iot.bin -^> seiniot_bin\sein-iot.bin
    set BIN_COPIED=1
    set BIN_FILE=seiniot_bin\sein-iot.bin
    set BIN_PATH=%CD%\seiniot_bin\sein-iot.bin
) else (
    REM Look for any .bin file in build directory
    for %%f in (build\*.bin) do (
        set "SOURCE_BIN=%%f"
        set "BIN_NAME=%%~nxf"
        copy "%%f" "seiniot_bin\%BIN_NAME%" >nul
        echo Copied: %%f -^> seiniot_bin\%BIN_NAME%
        set BIN_COPIED=1
        set BIN_FILE=seiniot_bin\%BIN_NAME%
        set BIN_PATH=%CD%\seiniot_bin\%BIN_NAME%
        goto :found
    )
)

:found
if %BIN_COPIED%==1 (
    echo.
    echo ========================================
    echo Binary saved to seiniot_bin folder!
    echo ========================================
    echo.
    echo Binary file: %BIN_FILE%
    echo Full path: %BIN_PATH%
    echo.
    echo ========================================
    echo To flash this binary:
    echo ========================================
    echo.
    echo Using esptool:
    echo   esptool.py --chip esp32s3 --port COM12 write_flash 0x0 %BIN_FILE%
    echo.
    echo Or using FLASH_BIN.cmd:
    echo   FLASH_BIN.cmd COM12 %BIN_FILE%
    echo.
    echo Or use QUICK_FLASH.cmd for automatic flashing
    echo.
) else (
    echo WARNING: No .bin file found in build directory
    echo Build may have failed - check errors above
)

pause

