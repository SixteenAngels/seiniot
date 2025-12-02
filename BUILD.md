# Building the SEIN-IoT Firmware

## Prerequisites

1. **ESP-IDF v5.0 or later** must be installed
2. **ESP-IDF environment** must be activated

## Quick Build

### Option 1: Using ESP-IDF Command Prompt (Windows)

1. Open **ESP-IDF Command Prompt** (installed with ESP-IDF)
2. Navigate to project directory:
   ```bash
   cd E:\seiniot
   ```
3. Build the firmware:
   ```bash
   idf.py set-target esp32s3
   idf.py build
   ```

### Option 2: Using PowerShell/CMD

1. Activate ESP-IDF environment:
   ```powershell
   # Navigate to ESP-IDF installation directory
   cd C:\Espressif\frameworks\esp-idf-v5.1
   # Activate environment
   .\export.bat
   # Navigate to project
   cd E:\seiniot
   ```

2. Build:
   ```bash
   idf.py set-target esp32s3
   idf.py build
   ```

### Option 3: Using the Build Script

1. Open **ESP-IDF Command Prompt**
2. Navigate to project:
   ```bash
   cd E:\seiniot
   ```
3. Run the build script:
   ```bash
   build.bat
   ```

## Build Commands

```bash
# Set target (ESP32-S3)
idf.py set-target esp32s3

# Build the project
idf.py build

# Clean build
idf.py fullclean
idf.py build

# Flash to device
idf.py flash

# Flash and monitor
idf.py flash monitor

# Monitor only
idf.py monitor
```

## Troubleshooting

### Error: "idf.py not found"

**Solution**: Activate ESP-IDF environment first:
- Windows: Open ESP-IDF Command Prompt, or run `export.bat` from ESP-IDF directory
- Linux/Mac: Source `export.sh` from ESP-IDF directory

### Error: "CMake not found"

**Solution**: Install CMake or ensure it's in your PATH

### Error: Build fails with dependency errors

**Solution**: Install dependencies:
```bash
idf.py install
```

### Error: "No space left on device"

**Solution**: Clean build directory:
```bash
idf.py fullclean
idf.py build
```

## Build Output

After successful build, the firmware binary will be located at:
```
build/sein-iot.bin
```

Flash this to your ESP32-S3 device using:
```bash
idf.py flash
```

## Configuration

Before building, you can customize settings:
```bash
idf.py menuconfig
```

This opens a configuration menu where you can adjust:
- WiFi settings
- Component configurations
- Debug levels
- Memory settings

## Next Steps

After building:
1. **Flash** the firmware: `idf.py flash`
2. **Monitor** serial output: `idf.py monitor`
3. **Connect** to WiFi AP: `SEIN-IoT-Config` (password: `sein12345`)
4. **Configure** WiFi via web interface at `http://192.168.4.1/`

