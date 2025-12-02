@echo off
REM Flash a pre-built .bin file to ESP32-S3
REM Usage: FLASH_BIN.cmd [COM_PORT] [BIN_FILE]

setlocal enabledelayedexpansion

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

cd /d "%~dp0"

REM Get COM port (default COM12 for CH343)
set COM_PORT=%~1
if "%COM_PORT%"=="" set COM_PORT=COM12

REM Get binary file
set BIN_FILE=%~2
if "%BIN_FILE%"=="" (
    REM First check seiniot_bin folder (preferred location)
    if exist "seiniot_bin\sein-iot.bin" (
        set BIN_FILE=seiniot_bin\sein-iot.bin
    ) else (
        REM Look for any .bin in seiniot_bin
        for %%f in (seiniot_bin\*.bin) do (
            set BIN_FILE=%%f
            goto :found
        )
        REM Fallback to build directory
        if exist "build\sein-iot.bin" (
            set BIN_FILE=build\sein-iot.bin
        ) else (
            for %%f in (build\*.bin) do (
                set BIN_FILE=%%f
                goto :found
            )
            echo ERROR: No .bin file found
            echo Searched in: seiniot_bin\ and build\
            echo Usage: FLASH_BIN.cmd [COM_PORT] [BIN_FILE]
            echo Example: FLASH_BIN.cmd COM12 seiniot_bin\sein-iot.bin
            pause
            exit /b 1
        )
    )
)

:found
echo ========================================
echo Flashing Firmware Binary
echo ========================================
echo.
echo Port: %COM_PORT%
echo Binary: %BIN_FILE%
echo.
echo Make sure ESP32-S3 is connected to %COM_PORT%
echo Press any key to continue or Ctrl+C to cancel...
pause >nul
echo.

REM Use esptool to flash
echo Flashing...
"%PYTHON%" -m esptool --chip esp32s3 --port %COM_PORT% write_flash 0x0 "%BIN_FILE%"

if errorlevel 1 (
    echo.
    echo Flash failed. Try:
    echo - Holding BOOT button while flashing
    echo - Checking USB cable connection
    echo - Verifying COM port is correct
    pause
    exit /b 1
)

echo.
echo ========================================
echo Flash Complete!
echo ========================================
echo.
echo Starting monitor on %COM_PORT%...
echo Press Ctrl+] to exit monitor.
echo.

"%PYTHON%" -m esptool --port %COM_PORT% monitor

