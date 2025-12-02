# Fixing SHA-256 Comparison Failed Error

## Problem

You're seeing:
```
SHA-256 comparison failed:
Calculated: 6211372a91a9b2289f58d47e24b8eb4657d96653544f4cc44c6b3b64215c6d72
Expected: 6a46aafaf6f7cf0b58cfa97a50ce83f73c2e31c512ecf3f259da74228353cfec
Attempting to boot anyway...
```

This means the bootloader detected a hash mismatch, indicating:
- Flash was incomplete or corrupted
- Binary doesn't match what was built
- Flash memory has issues

## Solution: Erase and Reflash Everything

### Step 1: Erase Flash Completely

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 erase_flash
```

### Step 2: Full Flash (Bootloader + Partition Table + Application)

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

### Step 3: Verify Flash

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 --verify ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

## Alternative: Using idf.py (Easier)

### Step 1: Erase Flash

```cmd
idf.py -p COM9 erase-flash
```

### Step 2: Full Flash

```cmd
idf.py -p COM9 flash
```

### Step 3: Monitor

```cmd
idf.py -p COM9 monitor
```

Or do it all at once:
```cmd
idf.py -p COM9 erase-flash flash monitor
```

## Using Wrapper Script

```cmd
REM Erase first
python idf_wrapper.py -p COM9 erase-flash

REM Then flash
python idf_wrapper.py -p COM9 flash monitor
```

## If Problem Persists

### 1. Lower Baud Rate

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 -b 115200 erase_flash
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 -b 115200 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

### 2. Rebuild Firmware

Make sure you're flashing the latest build:

```cmd
python idf_wrapper.py build
```

Then flash:
```cmd
python idf_wrapper.py -p COM9 erase-flash flash monitor
```

### 3. Check Binary Files Exist

Verify these files exist:
- `build\bootloader\bootloader.bin`
- `build\partition_table\partition-table.bin`
- `build\sein-iot.bin`

### 4. Try Different USB Port/Cable

Sometimes USB issues can cause incomplete flashes.

## Quick Fix Script

Create a file `FIX_FLASH.cmd`:

```cmd
@echo off
echo Erasing flash...
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 erase_flash

echo.
echo Flashing bootloader, partition table, and application...
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin

echo.
echo Flash complete! Starting monitor...
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM9 monitor
```

## Expected Output After Fix

After successful flash, you should see:
```
=== SEIN-IoT Platform Starting ===
ESP-IDF Version: v5.5.1
NVS initialized
FPGA service started (dual interface)
WiFi manager initialized (AP mode)
Web server started
```

**No SHA-256 error!**

## Summary

**Quick Fix:**
```cmd
REM 1. Erase
idf.py -p COM9 erase-flash

REM 2. Flash everything
idf.py -p COM9 flash monitor
```

Or using esptool directly:
```cmd
REM 1. Erase
python -m esptool --chip esp32s3 --port COM9 erase_flash

REM 2. Full flash
python -m esptool --chip esp32s3 --port COM9 write_flash 0x0 build\bootloader\bootloader.bin write_flash 0x8000 build\partition_table\partition-table.bin write_flash 0x10000 build\sein-iot.bin
```

