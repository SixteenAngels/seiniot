# Auto-Detection Feature

The `QUICK_FLASH.cmd` script now automatically detects your ESP32-S3 device and COM port!

## How It Works

1. **Automatic Detection**: The script scans all available COM ports and uses `esptool` to identify ESP32-S3 devices
2. **Fallback**: If auto-detection fails, it uses the first available COM port or ESP-IDF's built-in detection
3. **Manual Override**: You can still specify a port manually if needed

## Usage

Just run the script - no need to specify COM port:

```cmd
QUICK_FLASH.cmd
```

## Manual Port Selection

If you want to use a specific port, set it before running:

```cmd
set COM_PORT=COM3
QUICK_FLASH.cmd
```

## Detection Methods

The script tries multiple methods:

1. **esptool chip_id**: Fast detection using ESP-IDF's esptool
2. **Port scanning**: Scans Windows COM ports
3. **ESP-IDF auto-detection**: Falls back to ESP-IDF's built-in port detection

## Troubleshooting

- **"Could not auto-detect ESP32-S3"**: 
  - Make sure your ESP32-S3 is connected via USB
  - Try holding the BOOT button while running detection
  - The script will still use the first available port as fallback

- **Wrong port detected**:
  - Manually set the port: `set COM_PORT=COMx`
  - Or disconnect other USB serial devices

- **Detection timeout**:
  - Device might be in a different mode
  - Try resetting the ESP32-S3
  - Check USB cable connection

