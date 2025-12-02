@echo off
REM Install ESP32-S3 compiler toolchain
REM This is required to build firmware for ESP32-S3

setlocal enabledelayedexpansion

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

echo ========================================
echo Installing ESP32-S3 Toolchain
echo ========================================
echo.
echo This will install the xtensa-esp32s3-elf-gcc compiler.
echo This may take several minutes...
echo.
pause

cd /d "%IDF_PATH%"
"%PYTHON%" tools\idf_tools.py install

if errorlevel 1 (
    echo.
    echo ERROR: Installation failed
    pause
    exit /b 1
)

echo.
echo ========================================
echo Installation Complete!
echo ========================================
echo.
echo The ESP32-S3 toolchain should now be installed.
echo Run BUILD_BIN.cmd to build the firmware.
echo.
pause

