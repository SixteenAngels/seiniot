# Using CMD (Command Prompt) to Build and Flash

## Quick Start

### Option 1: Double-click the script
1. Open File Explorer and navigate to `E:\seiniot`
2. Double-click `QUICK_FLASH.cmd`
3. The script will automatically:
   - Set target to ESP32-S3
   - Build the firmware
   - Flash to COM4
   - Start serial monitor

### Option 2: Run from CMD
1. Open **Command Prompt** (CMD) - **NOT PowerShell**
2. Navigate to project:
   ```cmd
   cd /d E:\seiniot
   ```
3. Run the script:
   ```cmd
   QUICK_FLASH.cmd
   ```

## Available Scripts

### `QUICK_FLASH.cmd` (Recommended)
- All-in-one: Build + Flash + Monitor
- Just double-click or run from CMD

### `flash.bat`
- Interactive script with prompts
- Asks for confirmation before flashing

### `build_flash.cmd`
- Minimal script, no prompts
- Quick build and flash

## Manual Commands (if scripts don't work)

Open CMD and run:

```cmd
cd /d E:\seiniot

set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env

C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py set-target esp32s3

C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM4 build

C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM4 flash monitor
```

## Important Notes

- **Use CMD, not PowerShell** - The scripts are designed for CMD
- Make sure ESP32-S3 is connected to **COM4**
- If COM port is different, edit the script and change `COM4` to your port
- Hold BOOT button on ESP32-S3 if flashing fails

## After Flashing

1. Connect to WiFi: `SEIN-IoT-Config` (password: `sein12345`)
2. Open browser: `http://192.168.4.1/`
3. Configure your WiFi network
4. Access the FPGA dashboard

