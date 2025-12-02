# Flashing Firmware Using esptool - Complete Guide

## Overview

This guide explains how to flash the SEIN-IoT firmware to ESP32-S3 using **esptool** directly. esptool is the official ESP32 flashing tool that comes with ESP-IDF.

---

## Prerequisites

1. **Firmware binary built** - Located at `build/sein-iot.bin` or `seiniot_bin/sein-iot.bin`
2. **ESP32-S3 connected** - Via USB cable
3. **COM port identified** - Check Device Manager (Windows) or `ls /dev/tty*` (Linux/Mac)
4. **Python environment** - ESP-IDF Python environment with esptool installed

---

## Step 1: Find Your COM Port

### Windows

**Method 1: Device Manager**
1. Press `Win + X` → Device Manager
2. Expand "Ports (COM & LPT)"
3. Look for "USB Serial Port" or "CH343" or "CP210x"
4. Note the COM port number (e.g., COM3, COM4, COM12)

**Method 2: Command Line**
```cmd
mode
```
Look for COM ports in the output.

**Method 3: PowerShell**
```powershell
Get-PnPDevice -Class Ports | Where-Object {$_.Status -eq "OK"}
```

### Linux/Mac

```bash
ls /dev/ttyUSB*    # Linux
ls /dev/tty.usbserial*  # Mac
ls /dev/ttyACM*    # Alternative Linux
```

---

## Step 2: Prepare ESP32-S3 for Flashing

### Enter Download Mode

**Method 1: Automatic (Recommended)**
- Most ESP32-S3 boards enter download mode automatically when esptool connects
- No button pressing needed in most cases

**Method 2: Manual (If automatic fails)**
1. **Hold BOOT button** on ESP32-S3
2. **Press and release RESET button** (while holding BOOT)
3. **Release BOOT button**
4. Board is now in download mode

---

## Step 3: Flash Methods

### Method 1: Flash Application Only (Quick)

This flashes only the application binary. Use this if bootloader and partition table are already flashed.

```bash
# Windows (CMD)
python -m esptool --chip esp32s3 --port COM4 write_flash 0x10000 build\sein-iot.bin

# Linux/Mac
python -m esptool --chip esp32s3 --port /dev/ttyUSB0 write_flash 0x10000 build/sein-iot.bin
```

**Parameters:**
- `--chip esp32s3` - Target chip type
- `--port COM4` - Your COM port (change as needed)
- `write_flash` - Flash command
- `0x10000` - Flash address for application
- `build\sein-iot.bin` - Path to binary file

### Method 2: Full Flash (Complete)

This flashes bootloader, partition table, and application. Use this for first-time flashing or after erasing.

```bash
# Windows (CMD)
python -m esptool --chip esp32s3 --port COM4 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin

# Linux/Mac
python -m esptool --chip esp32s3 --port /dev/ttyUSB0 \
  write_flash 0x0 build/bootloader/bootloader.bin \
  write_flash 0x8000 build/partition_table/partition-table.bin \
  write_flash 0x10000 build/sein-iot.bin
```

**Flash Addresses:**
- `0x0` - Bootloader
- `0x8000` - Partition table
- `0x10000` - Application

### Method 3: Using Flash Arguments File

ESP-IDF generates a flash arguments file that contains all necessary parameters:

```bash
# Windows
cd build
python -m esptool --chip esp32s3 -b 460800 --before default_reset --after hard_reset write_flash @flash_args

# Linux/Mac
cd build
python -m esptool --chip esp32s3 -b 460800 --before default_reset --after hard_reset write_flash @flash_args
```

### Method 4: Flash with Verification

Add `--verify` to verify the flash after writing:

```bash
python -m esptool --chip esp32s3 --port COM4 --verify write_flash 0x10000 build\sein-iot.bin
```

### Method 5: Flash with Erase

Erase flash before writing (useful for troubleshooting):

```bash
python -m esptool --chip esp32s3 --port COM4 erase_flash
python -m esptool --chip esp32s3 --port COM4 write_flash 0x10000 build\sein-iot.bin
```

---

## Step 4: Using ESP-IDF Python Environment

If you're using ESP-IDF, use the Python from the ESP-IDF environment:

### Windows

```cmd
# Set environment
set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env

# Use ESP-IDF Python
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM4 write_flash 0x10000 build\sein-iot.bin
```

### Linux/Mac

```bash
# Activate ESP-IDF environment
. $HOME/esp/esp-idf/export.sh

# Use esptool
python -m esptool --chip esp32s3 --port /dev/ttyUSB0 write_flash 0x10000 build/sein-iot.bin
```

---

## Step 5: Advanced Options

### Set Baud Rate

Higher baud rate = faster flashing (if your USB chip supports it):

```bash
python -m esptool --chip esp32s3 --port COM4 -b 921600 write_flash 0x10000 build\sein-iot.bin
```

Common baud rates: `115200`, `230400`, `460800`, `921600`

### Flash with Compression

Compress data during transfer (faster for large files):

```bash
python -m esptool --chip esp32s3 --port COM4 --compress write_flash 0x10000 build\sein-iot.bin
```

### Flash Specific Size

Limit flash size (useful for testing):

```bash
python -m esptool --chip esp32s3 --port COM4 write_flash 0x10000 build\sein-iot.bin --flash_size 8MB
```

---

## Complete Example Commands

### Windows - Full Flash

```cmd
REM Navigate to project
cd E:\seiniot

REM Set ESP-IDF Python
set PYTHON=C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe

REM Full flash
%PYTHON% -m esptool --chip esp32s3 --port COM4 ^
  --before default_reset --after hard_reset ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

### Linux/Mac - Full Flash

```bash
# Navigate to project
cd ~/seiniot

# Activate ESP-IDF (if not already)
. $HOME/esp/esp-idf/export.sh

# Full flash
python -m esptool --chip esp32s3 --port /dev/ttyUSB0 \
  --before default_reset --after hard_reset \
  write_flash 0x0 build/bootloader/bootloader.bin \
  write_flash 0x8000 build/partition_table/partition-table.bin \
  write_flash 0x10000 build/sein-iot.bin
```

### Quick Flash (Application Only)

```bash
# Windows
python -m esptool --chip esp32s3 --port COM4 write_flash 0x10000 seiniot_bin\sein-iot.bin

# Linux/Mac
python -m esptool --chip esp32s3 --port /dev/ttyUSB0 write_flash 0x10000 seiniot_bin/sein-iot.bin
```

---

## Troubleshooting

### Error: "Failed to connect to ESP32-S3"

**Solutions:**
1. **Check COM port** - Verify correct port in Device Manager
2. **Enter download mode** - Hold BOOT, press RESET, release BOOT
3. **Check USB cable** - Use data cable, not charge-only
4. **Try different USB port** - Some ports may not work
5. **Lower baud rate** - Try `-b 115200` instead of default

```bash
python -m esptool --chip esp32s3 --port COM4 -b 115200 write_flash 0x10000 build\sein-iot.bin
```

### Error: "A fatal error occurred: Failed to write flash"

**Solutions:**
1. **Erase flash first**:
   ```bash
   python -m esptool --chip esp32s3 --port COM4 erase_flash
   ```
2. **Check flash size** - Verify your board has enough flash
3. **Try slower baud rate** - Use `-b 115200`
4. **Check power supply** - Ensure stable power

### Error: "Serial port COM4 not found"

**Solutions:**
1. **Check Device Manager** - Verify COM port exists
2. **Close other programs** - Serial monitor, Arduino IDE, etc.
3. **Reconnect USB cable** - Unplug and replug
4. **Check drivers** - Install CH343/CP210x drivers if needed

### Error: "Permission denied" (Linux/Mac)

**Solutions:**
1. **Add user to dialout group** (Linux):
   ```bash
   sudo usermod -a -G dialout $USER
   # Log out and back in
   ```
2. **Use sudo** (not recommended for regular use):
   ```bash
   sudo python -m esptool ...
   ```
3. **Change permissions**:
   ```bash
   sudo chmod 666 /dev/ttyUSB0
   ```

### Flash Succeeds but Device Doesn't Boot

**Solutions:**
1. **Flash bootloader and partition table**:
   ```bash
   python -m esptool --chip esp32s3 --port COM4 write_flash 0x0 build\bootloader\bootloader.bin
   python -m esptool --chip esp32s3 --port COM4 write_flash 0x8000 build\partition_table\partition-table.bin
   ```
2. **Erase and reflash**:
   ```bash
   python -m esptool --chip esp32s3 --port COM4 erase_flash
   # Then full flash
   ```
3. **Check serial monitor** - See what error messages appear

---

## Useful esptool Commands

### Read Flash

```bash
python -m esptool --chip esp32s3 --port COM4 read_flash 0x10000 0x100000 flash_dump.bin
```

### Erase Flash

```bash
python -m esptool --chip esp32s3 --port COM4 erase_flash
```

### Erase Specific Region

```bash
python -m esptool --chip esp32s3 --port COM4 erase_region 0x10000 0x100000
```

### Get Chip Information

```bash
python -m esptool --chip esp32s3 --port COM4 chip_id
python -m esptool --chip esp32s3 --port COM4 flash_id
```

### Read MAC Address

```bash
python -m esptool --chip esp32s3 --port COM4 read_mac
```

---

## Quick Reference

### Common Flash Addresses (ESP32-S3)

| Component | Address | Size |
|-----------|---------|------|
| Bootloader | 0x0 | ~28KB |
| Partition Table | 0x8000 | 4KB |
| Application | 0x10000 | Variable |

### Binary File Locations

After building, binaries are located at:
- **Application**: `build/sein-iot.bin` or `seiniot_bin/sein-iot.bin`
- **Bootloader**: `build/bootloader/bootloader.bin`
- **Partition Table**: `build/partition_table/partition-table.bin`

### Typical Flash Sizes

- **4MB Flash**: Common on development boards
- **8MB Flash**: Recommended for this project
- **16MB Flash**: Available on some boards

---

## Using Provided Scripts

The project includes helper scripts that use esptool internally:

### Windows

```cmd
REM Flash pre-built binary
FLASH_BIN.cmd COM4

REM Or specify binary
FLASH_BIN.cmd COM4 seiniot_bin\sein-iot.bin

REM Quick flash (build + flash + monitor)
QUICK_FLASH.cmd
```

### Using idf.py (Recommended)

```bash
# Flash only
idf.py -p COM4 flash

# Flash and monitor
idf.py -p COM4 flash monitor

# Flash with specific baud rate
idf.py -p COM4 -b 921600 flash
```

---

## Verification After Flashing

### 1. Check Serial Output

```bash
# Windows
python -m esptool --port COM4 monitor

# Linux/Mac
python -m esptool --port /dev/ttyUSB0 monitor
```

Or use idf.py:
```bash
idf.py -p COM4 monitor
```

### 2. Expected Output

You should see:
```
=== SEIN-IoT Platform Starting ===
ESP-IDF Version: v5.5.1
NVS initialized
FPGA service started (dual interface)
WiFi manager initialized (AP mode)
Web server started
Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
```

### 3. Test Web Interface

1. Connect to WiFi: `SEIN-IoT-Config` (password: `sein12345`)
2. Open browser: `http://192.168.4.1/`
3. Verify dashboard loads

---

## Summary

**Quick Flash Command:**
```bash
python -m esptool --chip esp32s3 --port COM4 write_flash 0x10000 build\sein-iot.bin
```

**Full Flash Command:**
```bash
python -m esptool --chip esp32s3 --port COM4 write_flash 0x0 build\bootloader\bootloader.bin write_flash 0x8000 build\partition_table\partition-table.bin write_flash 0x10000 build\sein-iot.bin
```

**Recommended Method:**
Use `idf.py flash` which handles everything automatically:
```bash
idf.py -p COM4 flash monitor
```

---

**For more information, see:**
- `DOCUMENTATION.md` - Complete project documentation
- `QUICK_REFERENCE.md` - Quick command reference
- `FLASH_INSTRUCTIONS.md` - Alternative flashing methods

