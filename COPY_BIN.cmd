@echo off
REM Copy built .bin file to seiniot_bin folder
REM This can be run after building to organize binaries

cd /d "%~dp0"

echo ========================================
echo Copying Binary to seiniot_bin folder
echo ========================================
echo.

REM Create seiniot_bin folder if it doesn't exist
if not exist "seiniot_bin" (
    mkdir seiniot_bin
    echo Created folder: seiniot_bin
)

REM Find and copy .bin files
set FILES_COPIED=0

if exist "build\sein-iot.bin" (
    copy "build\sein-iot.bin" "seiniot_bin\sein-iot.bin" >nul
    echo ✓ Copied: sein-iot.bin
    set FILES_COPIED=1
)

REM Copy bootloader if exists
if exist "build\bootloader\bootloader.bin" (
    if not exist "seiniot_bin\bootloader" mkdir seiniot_bin\bootloader
    copy "build\bootloader\bootloader.bin" "seiniot_bin\bootloader\bootloader.bin" >nul
    echo ✓ Copied: bootloader\bootloader.bin
    set FILES_COPIED=1
)

REM Copy partition table if exists
if exist "build\partition_table\partition-table.bin" (
    if not exist "seiniot_bin\partition_table" mkdir seiniot_bin\partition_table
    copy "build\partition_table\partition-table.bin" "seiniot_bin\partition_table\partition-table.bin" >nul
    echo ✓ Copied: partition_table\partition-table.bin
    set FILES_COPIED=1
)

REM Copy any other .bin files
for %%f in (build\*.bin) do (
    copy "%%f" "seiniot_bin\%%~nxf" >nul
    echo ✓ Copied: %%~nxf
    set FILES_COPIED=1
)

if %FILES_COPIED%==1 (
    echo.
    echo ========================================
    echo Files copied to seiniot_bin folder!
    echo ========================================
    echo.
    echo Location: %CD%\seiniot_bin
    echo.
    dir /b seiniot_bin
) else (
    echo.
    echo WARNING: No .bin files found in build directory
    echo Make sure you've built the firmware first.
)

echo.
pause

