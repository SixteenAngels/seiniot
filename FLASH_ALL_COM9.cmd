@echo off
REM Flash all components (bootloader + partition table + application) to COM9
REM Files should be in seiniot_bin folder

echo ========================================
echo Flashing All Components to COM9
echo ========================================
echo.

set PYTHON=C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe
set PORT=COM9

cd /d "%~dp0"

REM Check if files exist
if not exist "seiniot_bin\bootloader.bin" (
    echo ERROR: bootloader.bin not found in seiniot_bin folder
    pause
    exit /b 1
)

if not exist "seiniot_bin\partition-table.bin" (
    echo ERROR: partition-table.bin not found in seiniot_bin folder
    pause
    exit /b 1
)

if not exist "seiniot_bin\sein-iot.bin" (
    echo ERROR: sein-iot.bin not found in seiniot_bin folder
    pause
    exit /b 1
)

echo Files found:
echo   - bootloader.bin
echo   - partition-table.bin
echo   - sein-iot.bin
echo.
echo Port: %PORT%
echo.
echo Make sure ESP32-S3 is connected to %PORT%
echo Press any key to continue or Ctrl+C to cancel...
pause >nul
echo.

echo Step 1: Erasing flash...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% erase_flash
if errorlevel 1 (
    echo ERROR: Erase failed
    pause
    exit /b 1
)

echo.
echo Step 2: Flashing bootloader at 0x0...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% write_flash 0x0 seiniot_bin\bootloader.bin
if errorlevel 1 (
    echo ERROR: Bootloader flash failed
    pause
    exit /b 1
)

echo.
echo Step 3: Flashing partition table at 0x8000...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% write_flash 0x8000 seiniot_bin\partition-table.bin
if errorlevel 1 (
    echo ERROR: Partition table flash failed
    pause
    exit /b 1
)

echo.
echo Step 4: Flashing application at 0x10000...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% write_flash 0x10000 seiniot_bin\sein-iot.bin
if errorlevel 1 (
    echo ERROR: Application flash failed
    pause
    exit /b 1
)

echo.
echo ========================================
echo Flash Complete!
echo ========================================
echo.
echo Starting monitor... (Press Ctrl+] to exit)
echo.

"%PYTHON%" C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p %PORT% monitor

