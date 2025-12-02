@echo off
REM Fix Python dependency metadata issues
REM Run this once to fix the dependency check problems

set PYTHON=C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe

echo Fixing Python package metadata...
echo.

REM Reinstall packages with proper metadata
"%PYTHON%" -m pip install --force-reinstall --no-deps cryptography==44.0.3
"%PYTHON%" -m pip install --force-reinstall --no-deps esp-idf-diag

echo.
echo Creating windows-curses stub package...
mkdir "%IDF_PYTHON_ENV_PATH%\Lib\site-packages\windows_curses" 2>nul
echo # Stub for windows-curses > "%IDF_PYTHON_ENV_PATH%\Lib\site-packages\windows_curses\__init__.py"

echo.
echo Done! Try running QUICK_FLASH.cmd again.

