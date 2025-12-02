# Flashing Instructions for ESP32-S3 on COM4

## Current Status

ESP-IDF v5.5.1 is installed, but there are Python 3.14 compatibility issues with some packages (`windows-curses`). However, the core functionality is available.

## Recommended Method: Use ESP-IDF Command Prompt

The easiest way to build and flash is to use the **ESP-IDF Command Prompt**:

1. **Open ESP-IDF Command Prompt** from Start Menu
   - This automatically sets up the environment correctly

2. **Navigate to project:**
   ```bash
   cd E:\seiniot
   ```

3. **Set target and build:**
   ```bash
   idf.py set-target esp32s3
   idf.py build
   ```

4. **Flash to COM4:**
   ```bash
   idf.py -p COM4 flash monitor
   ```

## Alternative: Manual Environment Setup

If you prefer to use PowerShell, you can manually set up the environment:

```powershell
# Set environment variables
$env:IDF_PATH = "C:\Espressif\frameworks\esp-idf-v5.5.1"
$env:IDF_PYTHON_ENV_PATH = "C:\Espressif\python_env\idf5.5_py3.14_env"

# Navigate to project
cd E:\seiniot

# Use Python directly (bypasses some dependency checks)
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py set-target esp32s3
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM4 build
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM4 flash monitor
```

## Note on Dependency Warnings

You may see warnings about `windows-curses` or `pyclang` dependencies. These are non-critical for building and flashing. The build should still proceed.

## After Flashing

1. **Connect to WiFi AP:**
   - SSID: `SEIN-IoT-Config`
   - Password: `sein12345`

2. **Open web browser:**
   - Go to: `http://192.168.4.1/`

3. **Configure WiFi:**
   - Scan for networks
   - Select your network
   - Enter password
   - Connect

4. **Access Dashboard:**
   - After connecting, the dashboard will be available at the device's IP address

## Troubleshooting

- **If build fails:** Check that all source files are present in `main/` directory
- **If flash fails:** Ensure ESP32-S3 is connected to COM4 and in download mode (hold BOOT button)
- **If monitor shows nothing:** Check baud rate (should be 115200) and COM port

