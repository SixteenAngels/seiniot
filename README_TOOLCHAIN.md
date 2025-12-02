# ESP32-S3 Toolchain Installation

## Problem
The build fails with:
```
CMake Error: The CMAKE_C_COMPILER: xtensa-esp32s3-elf-gcc is not a full path and was not found in the PATH.
```

This means the ESP32-S3 compiler toolchain is not installed.

## Solution

### Option 1: Install via Script (Recommended)
```cmd
INSTALL_TOOLCHAIN.cmd
```

This will install the ESP32-S3 toolchain and all required tools.

### Option 2: Install via ESP-IDF Tools
```cmd
cd C:\Espressif\frameworks\esp-idf-v5.5.1
python tools\idf_tools.py install
```

### Option 3: Use ESP-IDF Command Prompt
The ESP-IDF Command Prompt has all tools pre-configured:
1. Open **ESP-IDF Command Prompt** from Start Menu
2. Navigate to project: `cd /d E:\seiniot`
3. Run: `BUILD_BIN.cmd`

## What Gets Installed

The toolchain includes:
- **xtensa-esp32s3-elf-gcc**: C compiler for ESP32-S3
- **xtensa-esp32s3-elf-g++**: C++ compiler for ESP32-S3
- **xtensa-esp32s3-elf-objcopy**: Object file utilities
- Other build tools

## Installation Location

Tools are typically installed to:
- `C:\Espressif\tools\xtensa-esp32s3-elf-gcc\<version>\bin\`
- Or `%USERPROFILE%\.espressif\tools\xtensa-esp32s3-elf-gcc\<version>\bin\`

## After Installation

Once installed, run:
```cmd
BUILD_BIN.cmd
```

The wrapper script will automatically find and add the toolchain to PATH.

