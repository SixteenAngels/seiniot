@echo off
REM Quick build and flash script for COM4
REM Usage: build_flash.cmd

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

cd /d "%~dp0"

echo Building and flashing to COM4...
"%PYTHON%" "%IDF_PATH%\tools\idf.py" set-target esp32s3
"%PYTHON%" "%IDF_PATH%\tools\idf.py" -p COM4 build flash monitor

