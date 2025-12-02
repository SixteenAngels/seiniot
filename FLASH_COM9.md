# Flashing to COM9 - Quick Guide

## Quick Flash Commands for COM9

### Method 1: Flash Application Only (Recommended)

```cmd
python -m esptool --chip esp32s3 --port COM9 write_flash 0x10000 build\sein-iot.bin
```

### Method 2: Full Flash (First Time or After Erase)

```cmd
python -m esptool --chip esp32s3 --port COM9 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

### Method 3: Using ESP-IDF Python

```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe -m esptool --chip esp32s3 --port COM9 write_flash 0x10000 build\sein-iot.bin
```

### Method 4: Using idf.py (Easiest)

```cmd
idf.py -p COM9 flash
```

Or with monitor:
```cmd
idf.py -p COM9 flash monitor
```

### Method 5: Using Provided Script

```cmd
FLASH_BIN.cmd COM9
```

Or specify the binary:
```cmd
FLASH_BIN.cmd COM9 seiniot_bin\sein-iot.bin
```

## If Flashing Fails

1. **Enter Download Mode**:
   - Hold BOOT button
   - Press and release RESET button
   - Release BOOT button
   - Try flashing again

2. **Lower Baud Rate**:
   ```cmd
   python -m esptool --chip esp32s3 --port COM9 -b 115200 write_flash 0x10000 build\sein-iot.bin
   ```

3. **Erase and Reflash**:
   ```cmd
   python -m esptool --chip esp32s3 --port COM9 erase_flash
   python -m esptool --chip esp32s3 --port COM9 write_flash 0x0 build\bootloader\bootloader.bin write_flash 0x8000 build\partition_table\partition-table.bin write_flash 0x10000 build\sein-iot.bin
   ```

## Monitor Serial Output

After flashing, monitor the output:

```cmd
idf.py -p COM9 monitor
```

Or using esptool:
```cmd
python -m esptool --port COM9 monitor
```

Press `Ctrl+]` to exit monitor.

