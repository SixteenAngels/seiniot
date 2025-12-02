@echo off
REM Quick flash script - Run this in CMD (not PowerShell)
REM Auto-detects ESP32-S3 device and COM port (defaults to COM12 for CH343)

setlocal enabledelayedexpansion

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

cd /d "%~dp0"

echo ========================================
echo SEIN-IoT: Building and Flashing
echo Using COM12 for CH343 board
echo ========================================
echo.

if not exist "%PYTHON%" (
    echo ERROR: Python not found at %PYTHON%
    pause
    exit /b 1
)

if not exist "idf_wrapper.py" (
    echo ERROR: idf_wrapper.py not found
    pause
    exit /b 1
)

REM Set up ESP-IDF environment - bypass dependency check
echo Setting up ESP-IDF environment...
set COM_PORT=COM12
set IDF_TOOLS_PATH=%USERPROFILE%\.espressif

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

REM Also try common ESP-IDF tool locations
for %%p in (
    "%IDF_TOOLS_PATH%\tools\cmake\*\bin"
    "%IDF_TOOLS_PATH%\tools\ninja\*\bin"
) do (
    if exist "%%p" (
        set "PATH=%%p;%PATH%"
    )
)

REM Verify cmake is available
where cmake >nul 2>&1
if errorlevel 1 (
    echo WARNING: cmake not found in PATH
    echo Trying to use idf_wrapper.py which will set up PATH...
) else (
    echo Environment configured - cmake found.
)
echo.

echo Using COM port: %COM_PORT% (CH343)
echo.

echo [1/3] Setting target to ESP32-S3...
"%PYTHON%" idf_wrapper.py set-target esp32s3
if errorlevel 1 (
    echo ERROR: Failed to set target
    echo Make sure ESP-IDF environment is set up correctly.
    goto :error
)
if not exist "sdkconfig" (
    echo ERROR: sdkconfig not created
    goto :error
)
echo Target set successfully.
echo.

echo [2/3] Building firmware...
"%PYTHON%" idf_wrapper.py -p %COM_PORT% build
set BUILD_RESULT=%ERRORLEVEL%

REM Check if build succeeded
timeout /t 2 /nobreak >nul
if exist "build\sein-iot.bin" (
    echo Build successful! Binary: build\sein-iot.bin
    
    REM Copy to seiniot_bin folder
    if not exist "seiniot_bin" mkdir seiniot_bin
    copy "build\sein-iot.bin" "seiniot_bin\sein-iot.bin" >nul
    echo Copied to: seiniot_bin\sein-iot.bin
) else (
    dir /b build\*.bin >nul 2>&1
    if errorlevel 1 (
        echo.
        echo ERROR: Build failed - no binary found
        echo Check the build output above for actual errors.
        goto :error
    ) else (
        echo Build completed - binary found.
        REM Copy any .bin files to seiniot_bin
        if not exist "seiniot_bin" mkdir seiniot_bin
        for %%f in (build\*.bin) do (
            copy "%%f" "seiniot_bin\%%~nxf" >nul
            echo Copied to: seiniot_bin\%%~nxf
        )
    )
)
echo.

echo [3/3] Flashing to %COM_PORT% (CH343) and starting monitor...
echo Make sure ESP32-S3 is connected to %COM_PORT%
echo Press any key to continue or Ctrl+C to cancel...
pause >nul
echo.

"%PYTHON%" idf_wrapper.py -p %COM_PORT% flash monitor
if errorlevel 1 (
    echo.
    echo Flash failed. Try holding BOOT button on ESP32-S3.
    goto :error
)

goto :end

:error
echo.
echo ========================================
echo ERROR: Operation failed!
echo ========================================
echo.
echo Troubleshooting:
echo - Make sure ESP32-S3 is connected to %COM_PORT%
echo - Try holding BOOT button while flashing
echo - Check USB cable connection
echo - Ensure ESP-IDF environment is set up (cmake must be in PATH)
echo - Current port: %COM_PORT%
echo - To use a different port: set COM_PORT=COMx before running
echo.
pause
exit /b 1

:end
echo.
echo ========================================
echo Done! Monitor is running on %COM_PORT%
echo Press Ctrl+] to exit monitor.
echo ========================================
