@echo off
REM Fix Python environment and build

echo ========================================
echo Fixing Python Environment and Building
echo ========================================
echo.

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set PYTHON_ENV=C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe

if not exist "%PYTHON_ENV%" (
    echo Python environment not found. Creating it...
    echo This will take 10-15 minutes...
    echo.
    cd /d "%IDF_PATH%"
    py -3.11 tools\idf_tools.py install-python-env
    if errorlevel 1 (
        echo ERROR: Failed to create Python environment
        pause
        exit /b 1
    )
    cd /d "%~dp0"
)

echo.
echo Checking if required packages are installed...
"%PYTHON_ENV%" -c "import click" 2>nul
if %errorlevel% neq 0 (
    echo.
    echo Required packages missing. Installing them...
    echo This may take 5-10 minutes...
    echo.
    
    "%PYTHON_ENV%" -m pip install --upgrade pip setuptools wheel
    if errorlevel 1 (
        echo ERROR: Failed to upgrade pip
        pause
        exit /b 1
    )
    
    echo Installing ESP-IDF requirements...
    
    REM Find constraints file - check multiple locations
    set CONSTRAINT_FILE=
    
    if exist "C:\Espressif\espidf.constraints.v5.5.txt" (
        set "CONSTRAINT_FILE=C:\Espressif\espidf.constraints.v5.5.txt"
        goto :install_with_constraints
    )
    
    if exist "%IDF_PATH%\..\espidf.constraints.v5.5.txt" (
        set "CONSTRAINT_FILE=%IDF_PATH%\..\espidf.constraints.v5.5.txt"
        goto :install_with_constraints
    )
    
    if exist "%USERPROFILE%\.espressif\espidf.constraints.v5.5.txt" (
        set "CONSTRAINT_FILE=%USERPROFILE%\.espressif\espidf.constraints.v5.5.txt"
        goto :install_with_constraints
    )
    
    REM If constraints file not found, install without it
    echo WARNING: Constraints file not found, installing without constraints...
    "%PYTHON_ENV%" -m pip install -r "%IDF_PATH%\tools\requirements\requirements.core.txt" --extra-index-url https://dl.espressif.com/pypi
    if errorlevel 1 (
        echo ERROR: Failed to install requirements
        pause
        exit /b 1
    )
    goto :verify_install
    
    :install_with_constraints
    echo Using constraints file: %CONSTRAINT_FILE%
    "%PYTHON_ENV%" -m pip install -r "%IDF_PATH%\tools\requirements\requirements.core.txt" --constraint "%CONSTRAINT_FILE%" --extra-index-url https://dl.espressif.com/pypi
    if errorlevel 1 (
        echo ERROR: Failed to install requirements with constraints
        echo Trying without constraints...
        "%PYTHON_ENV%" -m pip install -r "%IDF_PATH%\tools\requirements\requirements.core.txt" --extra-index-url https://dl.espressif.com/pypi
        if errorlevel 1 (
            echo ERROR: Failed to install requirements
            pause
            exit /b 1
        )
    )
    
    :verify_install
    if errorlevel 1 (
        echo ERROR: Failed to install requirements
        pause
        exit /b 1
    )
    
    echo.
    echo Verifying installation...
    "%PYTHON_ENV%" -c "import click; print('click module found!')"
    if %errorlevel% neq 0 (
        echo ERROR: click module still not found after installation
        pause
        exit /b 1
    )
)

echo.
echo ========================================
echo Python Environment Ready!
echo ========================================
echo.
echo Building firmware...
echo.

cd /d "%~dp0"
call BUILD_BIN.cmd

