# Troubleshooting WiFi AP Not Appearing

## Quick Checks

### 1. Check Serial Monitor Output

Look for these messages in the serial monitor:

**Expected messages:**
```
I (xxx) app_main: WiFi manager initialized (AP mode)
I (xxx) app_main: WiFi AP IP: 192.168.4.1
I (xxx) app_main: Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
```

**Error messages to look for:**
```
E (xxx) wifi: ... (any error starting with E)
E (xxx) app_main: ... (any error)
```

### 2. Common Issues

#### Issue 1: WiFi Not Initialized

**Symptoms:**
- No WiFi AP appears
- No WiFi-related messages in serial monitor

**Solution:**
- Check if `wifi_manager_init()` was called
- Check serial monitor for initialization errors

#### Issue 2: WiFi Driver Failed

**Symptoms:**
- Error messages about WiFi driver
- "WiFi init failed" messages

**Solution:**
- Reset the device
- Check if WiFi is enabled in menuconfig

#### Issue 3: AP Configuration Issue

**Symptoms:**
- WiFi manager initialized but no AP
- Error about AP configuration

**Solution:**
- Check AP SSID and password in `wifi_manager.c`
- Verify WiFi channel is valid (1-13)

## Debugging Steps

### Step 1: Check Full Serial Output

Make sure you see the complete boot sequence. Look for:

```
I (xxx) app_main: === SEIN-IoT Platform Starting ===
I (xxx) app_main: NVS initialized
I (xxx) app_main: FPGA service started
I (xxx) app_main: Security module initialized
I (xxx) app_main: AI inference module initialized
I (xxx) app_main: WiFi manager initialized (AP mode)  ← Should see this
I (xxx) app_main: Web server started
```

### Step 2: Check for Errors

Look for any lines starting with `E` (Error):

```
E (xxx) wifi: ...
E (xxx) app_main: ...
```

### Step 3: Verify WiFi Manager Code

Check `main/wifi_manager.c` for:
- AP SSID: Should be "SEIN-IoT-Config"
- AP Password: Should be "sein12345"
- WiFi channel: Should be 1-13

### Step 4: Check WiFi Status

Add debug output to see WiFi status. You can check via serial monitor if there are any status messages.

## Manual WiFi AP Start

If WiFi AP doesn't start automatically, you can try:

### Method 1: Reset Device

1. Press RESET button on ESP32-S3
2. Watch serial monitor for boot sequence
3. Check if AP appears after reset

### Method 2: Check WiFi Configuration

Verify in `main/wifi_manager.c`:

```c
#define WIFI_AP_SSID      "SEIN-IoT-Config"
#define WIFI_AP_PASSWORD  "sein12345"
#define WIFI_AP_CHANNEL   1
#define WIFI_AP_MAX_CONN  4
```

### Method 3: Rebuild and Reflash

If WiFi still doesn't work:

```cmd
REM Clean build
idf.py fullclean

REM Rebuild
idf.py build

REM Reflash
idf.py -p COM9 flash monitor
```

## Common Error Messages

### "WiFi init failed"
- **Cause**: WiFi driver initialization failed
- **Solution**: Reset device, check power supply

### "AP start failed"
- **Cause**: Cannot start access point
- **Solution**: Check channel (1-13), check SSID/password

### "NVS init failed"
- **Cause**: Non-volatile storage initialization failed
- **Solution**: Erase flash and reflash

## Quick Fix Commands

### 1. Erase and Reflash

```cmd
idf.py -p COM9 erase-flash flash monitor
```

### 2. Check WiFi in Menuconfig

```cmd
idf.py menuconfig
```

Navigate to:
- Component config → Wi-Fi
- Make sure "Wi-Fi" is enabled

### 3. Monitor Serial Output

```cmd
idf.py -p COM9 monitor
```

Watch for WiFi-related messages.

## Expected Serial Output

You should see something like:

```
I (xxx) app_main: === SEIN-IoT Platform Starting ===
I (xxx) app_main: ESP-IDF Version: v5.5.1
I (xxx) app_main: Free heap: xxxxx bytes
I (xxx) app_main: NVS initialized
I (xxx) app_main: FPGA service started (dual interface)
I (xxx) app_main: Security module initialized
I (xxx) app_main: AI inference module initialized
I (xxx) wifi_manager: WiFi manager initializing...
I (xxx) wifi_manager: Starting WiFi AP...
I (xxx) wifi_manager: WiFi AP started
I (xxx) wifi_manager: AP SSID: SEIN-IoT-Config
I (xxx) wifi_manager: AP IP: 192.168.4.1
I (xxx) app_main: WiFi manager initialized (AP mode)
I (xxx) app_main: Web server started
I (xxx) app_main: Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
I (xxx) app_main: Then open: http://192.168.4.1/
```

## If Still Not Working

1. **Share the serial monitor output** - Copy the full boot sequence
2. **Check for error messages** - Look for lines starting with `E`
3. **Try reset** - Press RESET button
4. **Check WiFi settings** - Verify SSID and password in code
5. **Rebuild** - Do a clean build and reflash

## Next Steps

Please share:
1. **Full serial monitor output** from boot to current state
2. **Any error messages** (lines starting with `E`)
3. **Last successful message** you see

This will help identify exactly where the issue is occurring.

