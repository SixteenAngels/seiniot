@echo off
REM Workaround for Python 3.14 compatibility with ESP-IDF
REM This modifies the requirements to skip windows-curses

echo ========================================
echo Fixing Python 3.14 Compatibility
echo ========================================
echo.

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set REQUIREMENTS=%IDF_PATH%\tools\requirements\requirements.core.txt

if not exist "%REQUIREMENTS%" (
    echo ERROR: Requirements file not found at %REQUIREMENTS%
    pause
    exit /b 1
)

echo Creating backup of requirements file...
copy "%REQUIREMENTS%" "%REQUIREMENTS%.backup" >nul

echo.
echo Modifying requirements to skip windows-curses...
echo.

REM Create a modified requirements file without windows-curses
findstr /V /C:"windows-curses" "%REQUIREMENTS%" > "%REQUIREMENTS%.temp"
move /Y "%REQUIREMENTS%.temp" "%REQUIREMENTS%" >nul

echo.
echo Requirements file modified.
echo.
echo Now try running install.bat again:
echo   cd C:\Espressif\frameworks\esp-idf-v5.5.1
echo   install.bat
echo.
echo If it still fails, you may need to install Python 3.11 or 3.12
echo Run: INSTALL_PYTHON311.cmd
echo.
pause

