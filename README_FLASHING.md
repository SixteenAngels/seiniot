# Flashing Firmware Guide

This guide explains how to build and flash the SEIN-IoT firmware.

## Quick Start

### Option 1: Build and Flash Automatically
```cmd
QUICK_FLASH.cmd
```
This will:
- Auto-detect COM port (defaults to COM12 for CH343)
- Build the firmware
- Flash to ESP32-S3
- Start serial monitor

### Option 2: Build Binary Only
```cmd
BUILD_BIN.cmd
```
This will:
- Build the firmware
- Show location of .bin file
- Provide flashing instructions

### Option 3: Flash Pre-built Binary
```cmd
FLASH_BIN.cmd [COM_PORT] [BIN_FILE]
```
Examples:
```cmd
FLASH_BIN.cmd COM12 build\sein-iot.bin
FLASH_BIN.cmd COM3
```

## Manual Flashing

### Using esptool (Direct)
```cmd
python -m esptool --chip esp32s3 --port COM12 write_flash 0x0 build\sein-iot.bin
```

### Using idf.py
```cmd
idf.py -p COM12 flash
```

### Using idf.py with monitor
```cmd
idf.py -p COM12 flash monitor
```

## Binary File Location

After building, the binary file is located at:
- `build\sein-iot.bin` (main application)
- `build\bootloader\bootloader.bin` (bootloader)
- `build\partition_table\partition-table.bin` (partition table)

## Flash Addresses

For ESP32-S3, typical flash addresses are:
- **0x0**: Bootloader
- **0x8000**: Partition table
- **0x10000**: Application

To flash all components:
```cmd
esptool.py --chip esp32s3 --port COM12 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

## Troubleshooting

### "cmake not found"
Run `INSTALL_TOOLS.cmd` to install ESP-IDF tools, or:
1. Run `install.bat` from ESP-IDF directory
2. Or install cmake separately and add to PATH

### Flash fails
1. Hold BOOT button on ESP32-S3
2. Press and release RESET button
3. Release BOOT button
4. Try flashing again

### Wrong COM port
- Check Device Manager for correct COM port
- For CH343, default is COM12
- Set manually: `set COM_PORT=COMx` before running scripts

### Binary not found
- Run `BUILD_BIN.cmd` first to build the firmware
- Check `build` directory exists
- Verify build completed successfully

## CH343 Board (COM12)

The scripts default to COM12 for CH343 USB-to-Serial adapters. If your board uses a different port:
```cmd
set COM_PORT=COM3
QUICK_FLASH.cmd
```

Or specify in command:
```cmd
FLASH_BIN.cmd COM3
```

