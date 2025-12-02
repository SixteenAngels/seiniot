# Flashing All Components to COM9

## Files in seiniot_bin Folder

After copying, you should have:
- `seiniot_bin\bootloader.bin` - Bootloader
- `seiniot_bin\partition-table.bin` - Partition table
- `seiniot_bin\sein-iot.bin` - Application firmware

## Method 1: Using esptool (Direct)

### Step 1: Erase Flash (Optional but Recommended)

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 erase_flash
```

### Step 2: Flash All Three Components

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 ^
  write_flash 0x0 seiniot_bin\bootloader.bin ^
  write_flash 0x8000 seiniot_bin\partition-table.bin ^
  write_flash 0x10000 seiniot_bin\sein-iot.bin
```

### Step 3: Verify Flash (Optional)

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 --verify ^
  write_flash 0x0 seiniot_bin\bootloader.bin ^
  write_flash 0x8000 seiniot_bin\partition-table.bin ^
  write_flash 0x10000 seiniot_bin\sein-iot.bin
```

## Method 2: Using idf.py (Easiest - Recommended)

This method automatically uses the files from `build/` folder, but you can also use it:

```cmd
REM Erase flash
idf.py -p COM9 erase-flash

REM Flash all components (automatically finds bootloader, partition table, and app)
idf.py -p COM9 flash

REM Start monitor
idf.py -p COM9 monitor
```

Or do it all at once:
```cmd
idf.py -p COM9 erase-flash flash monitor
```

## Method 3: Using Wrapper Script

```cmd
REM Erase first
python idf_wrapper.py -p COM9 erase-flash

REM Then flash all components
python idf_wrapper.py -p COM9 flash monitor
```

## Method 4: One-Line Command (All at Once)

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 erase_flash && C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 write_flash 0x0 seiniot_bin\bootloader.bin write_flash 0x8000 seiniot_bin\partition-table.bin write_flash 0x10000 seiniot_bin\sein-iot.bin
```

## Flash Addresses Reference

| Component | File | Address | Size |
|-----------|------|---------|------|
| Bootloader | `seiniot_bin\bootloader.bin` | **0x0** | ~28KB |
| Partition Table | `seiniot_bin\partition-table.bin` | **0x8000** | 4KB |
| Application | `seiniot_bin\sein-iot.bin` | **0x10000** | ~958KB |

## Quick Flash Script

Create `FLASH_ALL_COM9.cmd`:

```cmd
@echo off
echo ========================================
echo Flashing All Components to COM9
echo ========================================
echo.

set PYTHON=C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe
set PORT=COM9

cd /d "%~dp0"

echo Step 1: Erasing flash...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% erase_flash
if errorlevel 1 (
    echo ERROR: Erase failed
    pause
    exit /b 1
)

echo.
echo Step 2: Flashing bootloader...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% write_flash 0x0 seiniot_bin\bootloader.bin
if errorlevel 1 (
    echo ERROR: Bootloader flash failed
    pause
    exit /b 1
)

echo.
echo Step 3: Flashing partition table...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% write_flash 0x8000 seiniot_bin\partition-table.bin
if errorlevel 1 (
    echo ERROR: Partition table flash failed
    pause
    exit /b 1
)

echo.
echo Step 4: Flashing application...
"%PYTHON%" -m esptool --chip esp32s3 --port %PORT% write_flash 0x10000 seiniot_bin\sein-iot.bin
if errorlevel 1 (
    echo ERROR: Application flash failed
    pause
    exit /b 1
)

echo.
echo ========================================
echo Flash Complete!
echo ========================================
echo.
echo Starting monitor... (Press Ctrl+] to exit)
echo.

"%PYTHON%" C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p %PORT% monitor
```

Then run:
```cmd
FLASH_ALL_COM9.cmd
```

## Troubleshooting

### If Flash Fails

1. **Enter Download Mode**:
   - Hold BOOT button
   - Press and release RESET
   - Release BOOT button
   - Try again

2. **Lower Baud Rate**:
   ```cmd
   python -m esptool --chip esp32s3 --port COM9 -b 115200 write_flash 0x0 seiniot_bin\bootloader.bin write_flash 0x8000 seiniot_bin\partition-table.bin write_flash 0x10000 seiniot_bin\sein-iot.bin
   ```

3. **Check Files Exist**:
   ```cmd
   dir seiniot_bin\*.bin
   ```

## Expected Output After Flash

After successful flash, you should see in the monitor:
```
=== SEIN-IoT Platform Starting ===
ESP-IDF Version: v5.5.1
NVS initialized
FPGA service started (dual interface)
WiFi manager initialized (AP mode)
Web server started
Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
```

**No SHA-256 errors!**

## Summary

**Recommended Method:**
```cmd
idf.py -p COM9 erase-flash flash monitor
```

**Manual Method (using seiniot_bin files):**
```cmd
python -m esptool --chip esp32s3 --port COM9 write_flash 0x0 seiniot_bin\bootloader.bin write_flash 0x8000 seiniot_bin\partition-table.bin write_flash 0x10000 seiniot_bin\sein-iot.bin
```

