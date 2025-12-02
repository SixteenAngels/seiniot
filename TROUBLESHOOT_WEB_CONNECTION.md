# Troubleshooting Web Connection Timeout

## Problem
Cannot connect to `http://192.168.4.1/` - connection times out.

## Diagnostic Steps

### Step 1: Verify WiFi AP is Actually Running

**Check your WiFi network list:**
- Do you see **"SEIN-IoT-Config"** network?
- If NO → WiFi AP didn't start (see Step 2)
- If YES → Continue to Step 3

### Step 2: Check Serial Monitor Output

**Critical**: Check serial monitor for these messages:

**Must see these messages:**
```
I (xxx) app_main: WiFi manager initialized (AP mode)
I (xxx) wifi_manager: WiFi AP started. SSID: SEIN-IoT-Config, Password: sein12345
I (xxx) app_main: WiFi AP IP: 192.168.4.1
I (xxx) app_main: Web server started
I (xxx) app_main: Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
```

**If you DON'T see "WiFi AP started":**
- WiFi AP didn't start
- Check for WiFi error messages
- See troubleshooting below

**If you DON'T see "Web server started":**
- Web server didn't start
- Check for web server error messages
- See troubleshooting below

### Step 3: Verify You're Connected to the Right Network

**On your computer:**
1. Check WiFi connection status
2. Verify you're connected to **"SEIN-IoT-Config"**
3. Check your computer's IP address (should be 192.168.4.x)

**Windows:**
```cmd
ipconfig
```
Look for:
```
Wireless LAN adapter Wi-Fi:
   IPv4 Address. . . . . . . . . . . : 192.168.4.x
```

**If your IP is NOT 192.168.4.x:**
- You're not connected to the ESP32 AP
- Disconnect and reconnect to "SEIN-IoT-Config"

### Step 4: Check IP Address

**Try these URLs:**
- `http://192.168.4.1/`
- `http://192.168.4.1:80/`
- `http://sein-iot.local/` (if mDNS is enabled)

### Step 5: Ping Test

**Windows:**
```cmd
ping 192.168.4.1
```

**Expected:**
```
Pinging 192.168.4.1 with 32 bytes of data:
Reply from 192.168.4.1: bytes=32 time=XXms TTL=XX
```

**If ping fails:**
- Device not responding
- Check serial monitor for crashes
- Try resetting device

### Step 6: Check Firewall

**Windows Firewall might be blocking:**
1. Open Windows Defender Firewall
2. Check if it's blocking the connection
3. Temporarily disable firewall to test
4. If it works, add exception for port 80

## Common Issues and Solutions

### Issue 1: WiFi AP Not Started

**Symptoms:**
- Don't see "SEIN-IoT-Config" in WiFi list
- Serial monitor shows WiFi errors

**Solutions:**
1. **Check serial monitor** - Look for WiFi error messages
2. **Reset device** - Press RESET button
3. **Check WiFi enabled in menuconfig:**
   ```cmd
   idf.py menuconfig
   ```
   Navigate to: Component config → Wi-Fi → Enable Wi-Fi

### Issue 2: Web Server Not Started

**Symptoms:**
- See "WiFi AP started" but no "Web server started"
- Can connect to WiFi but can't access web

**Solutions:**
1. **Check serial monitor** - Look for web server errors
2. **Check heap memory** - Web server needs memory
3. **Rebuild and reflash:**
   ```cmd
   idf.py build
   idf.py -p COM9 flash monitor
   ```

### Issue 3: Wrong IP Address

**Symptoms:**
- Connected to WiFi but wrong IP

**Solution:**
1. Check serial monitor for actual IP:
   ```
   I (xxx) app_main: WiFi AP IP: 192.168.4.1
   ```
2. If different, use that IP instead

### Issue 4: Device Crashed After Startup

**Symptoms:**
- Initial messages appear, then nothing
- No response to ping

**Solution:**
1. **Check serial monitor** - Look for crash messages
2. **Look for stack traces** - Guru Meditation Error, etc.
3. **Check heap memory** - Might be out of memory
4. **Reset device** - Press RESET button

### Issue 5: Firewall/Proxy Blocking

**Symptoms:**
- Can ping device but can't access web

**Solution:**
1. **Disable firewall temporarily** to test
2. **Check proxy settings** - Disable if enabled
3. **Try different browser** - Chrome, Edge, Firefox

## Quick Diagnostic Checklist

- [ ] See "SEIN-IoT-Config" in WiFi list?
- [ ] Connected to "SEIN-IoT-Config"?
- [ ] Computer IP is 192.168.4.x?
- [ ] Serial monitor shows "WiFi AP started"?
- [ ] Serial monitor shows "Web server started"?
- [ ] Can ping 192.168.4.1?
- [ ] No firewall blocking?
- [ ] Device not crashed (check serial monitor)?

## What to Share for Help

Please share:
1. **Serial monitor output** - Complete from boot to current
2. **WiFi connection status** - Are you connected to SEIN-IoT-Config?
3. **Computer IP address** - Run `ipconfig` (Windows) or `ifconfig` (Linux/Mac)
4. **Ping results** - `ping 192.168.4.1`
5. **Any error messages** - From serial monitor or browser

## Quick Fixes to Try

### Fix 1: Reset Everything

1. **Disconnect from WiFi** on your computer
2. **Press RESET** on ESP32-S3
3. **Wait 10 seconds** for device to fully boot
4. **Connect to "SEIN-IoT-Config"** again
5. **Try `http://192.168.4.1/`** again

### Fix 2: Check Serial Monitor

```cmd
idf.py -p COM9 monitor
```

Watch for:
- Does it reach "Web server started"?
- Any error messages?
- Does it crash after starting?

### Fix 3: Reflash Firmware

```cmd
idf.py -p COM9 erase-flash flash monitor
```

This ensures clean state.

### Fix 4: Try Different Browser/Device

- Try different browser (Chrome, Edge, Firefox)
- Try from phone/tablet
- Try incognito/private mode

## Expected Behavior

**When working correctly:**
1. Device boots
2. WiFi AP "SEIN-IoT-Config" appears
3. You connect with password "sein12345"
4. Your computer gets IP 192.168.4.x
5. `http://192.168.4.1/` loads web interface

**If any step fails, that's where the problem is.**

