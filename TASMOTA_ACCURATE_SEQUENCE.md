# Tasmota's Accurate Initialization Sequence

## Complete Two-Phase Boot Sequence

### Phase 1: Bootloader & Initial Setup
```
1. Device Boot-Up
   - Bootloader initializes hardware
   - Firmware loads into memory

2. Check for Stored WiFi Credentials
   - Device checks NVS/flash for saved WiFi credentials
   - If credentials exist and are valid → Skip to Phase 2
   - If no credentials or invalid → Continue to Phase 1 (AP Mode)
```

---

## Phase 1: AP Mode - Configuration Portal

### Step 1: AP Mode Activation
```
3. Access Point (AP) Mode Activation
   - Device enters AP mode
   - Broadcasts network: "tasmota_XXXXXX-####"
     * XXXXXX = derived from device MAC address
     * #### = unique number
   - AP is OPEN (no password required)
   - AP IP: 192.168.4.1
```

### Step 2: Configuration Web Server Start
```
4. Configuration Web Server Initialization
   - Web server starts on port 80
   - Accessible at: http://192.168.4.1
   - This is the CONFIGURATION portal (not main interface)
```

### Step 3: User Connection
```
5. User Connects to AP
   - User connects smartphone/tablet/computer to "tasmota_XXXXXX-####"
   - Device may show "No Internet" warning (this is normal)
   - User must stay connected to this network
```

### Step 4: Access Configuration Portal
```
6. Access Configuration Portal
   - Captive portal may auto-open (on some devices)
   - OR user manually navigates to: http://192.168.4.1
   - Configuration page loads
```

### Step 5: WiFi Network Scan
```
7. WiFi Network Scan
   - Configuration web server scans for available WiFi networks
   - Displays list of networks to user
   - User can see all nearby WiFi networks
```

### Step 6: WiFi Credential Entry
```
8. User Selects Network & Enters Password
   - User selects desired WiFi network from list
   - User enters WiFi password
   - User clicks "Save" or "Connect"
```

### Step 7: Credentials Saved & Reboot
```
9. Device Saves Credentials & Reboots
   - WiFi credentials saved to NVS/flash
   - Device reboots
   - AP mode remains active during reboot
```

---

## Phase 2: Station Mode - Main Interface

### Step 1: Boot with Saved Credentials
```
10. Device Boots with Saved Credentials
    - Bootloader loads firmware
    - Device reads saved WiFi credentials from NVS
```

### Step 2: WiFi Station Mode Connection
```
11. WiFi Station Mode Connection
    - Device switches from AP mode to Station (STA) mode
    - Attempts to connect to user's WiFi network
    - Uses saved credentials
```

### Step 3: AP Mode Disabled
```
12. AP Mode Disabled
    - Once connected to user's WiFi:
      → AP mode is DISABLED
      → "tasmota_XXXXXX-####" network disappears
    - Device is now ONLY in Station mode
```

### Step 4: Get IP Address
```
13. Device Gets IP Address
    - Device receives IP from router (DHCP)
    - IP address assigned (e.g., 192.168.1.100)
    - Device is now on user's local network
```

### Step 5: Main Web Server Start
```
14. Main Web Server Initialization
    - NEW web server starts (different from config portal)
    - Accessible at: http://<device-ip>/
    - This is the MAIN Tasmota interface
    - Features:
      * Device control
      * Configuration
      * Rules
      * MQTT settings
      * OTA updates
      * All device features
```

### Step 6: Peripheral Initialization
```
15. Peripheral Initialization
    - Sensors initialized
    - Relays initialized
    - Other hardware components initialized
    - Based on device configuration
```

### Step 7: Task Creation
```
16. Task Creation
    - MQTT communication task (if configured)
    - Sensor data processing tasks
    - User command handling tasks
    - Background monitoring tasks
```

### Step 8: MQTT Connection (Optional)
```
17. MQTT Connection (if configured)
    - Establishes connection to MQTT broker
    - Enables home automation integration
```

### Step 9: Rule Execution
```
18. Rule Execution
    - Processes and executes defined rules
    - Example: Turn on relay upon boot
```

### Step 10: Normal Operation
```
19. Normal Operation
    - Device fully operational
    - Main web interface available
    - Monitoring inputs
    - Controlling outputs
    - Responding to user commands
```

---

## Complete Sequence Flow

```
┌─────────────────────────────────────────────────────────┐
│ PHASE 1: AP MODE - CONFIGURATION PORTAL                 │
├─────────────────────────────────────────────────────────┤
│ 1. Bootloader                                            │
│ 2. Check WiFi credentials → NONE FOUND                  │
│ 3. Start AP Mode: "tasmota_XXXXXX-####"                  │
│ 4. Start Configuration Web Server: http://192.168.4.1    │
│ 5. User connects to AP                                    │
│ 6. User accesses http://192.168.4.1                      │
│ 7. Web server SCANS WiFi networks                        │
│ 8. User selects network & enters password                │
│ 9. Credentials saved → Device reboots                    │
└─────────────────────────────────────────────────────────┘
                          ↓
┌─────────────────────────────────────────────────────────┐
│ PHASE 2: STATION MODE - MAIN INTERFACE                  │
├─────────────────────────────────────────────────────────┤
│ 10. Bootloader                                           │
│ 11. Read saved WiFi credentials                          │
│ 12. Connect to user's WiFi (Station mode)                │
│ 13. AP Mode DISABLED (network disappears)                │
│ 14. Get IP address from router (e.g., 192.168.1.100)     │
│ 15. Start MAIN Web Server: http://<device-ip>/          │
│ 16. Initialize peripherals                               │
│ 17. Create tasks                                         │
│ 18. Connect to MQTT (if configured)                      │
│ 19. Execute rules                                        │
│ 20. Normal operation                                     │
└─────────────────────────────────────────────────────────┘
```

---

## Key Points

### Two Separate Web Servers:
1. **Configuration Web Server** (Phase 1)
   - Only in AP mode
   - Purpose: WiFi setup
   - Features: Network scan, credential entry
   - URL: `http://192.168.4.1`
   - Disappears after WiFi connection

2. **Main Web Server** (Phase 2)
   - Only in Station mode
   - Purpose: Device control & configuration
   - Features: Full Tasmota interface
   - URL: `http://<device-ip>/`
   - Permanent (until next reset)

### AP Mode Behavior:
- **Phase 1**: AP mode ON (for configuration)
- **Phase 2**: AP mode OFF (after WiFi connection)
- AP only appears when device has no WiFi credentials

### Network Scan:
- Configuration web server actively scans WiFi networks
- Displays list to user
- User selects from list (no manual entry needed)

### Reboot Between Phases:
- Device reboots after saving WiFi credentials
- This ensures clean transition from AP to Station mode

---

## Visual Timeline

```
Time →
│
├─ Boot
│  ├─ Check credentials → NONE
│  ├─ Start AP: "tasmota_XXXXXX"
│  └─ Start Config Web Server (192.168.4.1)
│
├─ User connects to AP
│  └─ Opens http://192.168.4.1
│
├─ Config Portal Active
│  ├─ Scans WiFi networks
│  ├─ User selects network
│  ├─ User enters password
│  └─ Saves credentials
│
├─ REBOOT
│
├─ Boot with credentials
│  ├─ Connect to user's WiFi
│  ├─ AP Mode DISABLED
│  └─ Get IP address
│
├─ Main Web Server Starts
│  └─ http://<device-ip>/
│
└─ Normal Operation
   ├─ Peripherals initialized
   ├─ Tasks created
   └─ MQTT connected (if configured)
```

---

## Summary

**Tasmota uses a TWO-PHASE approach:**

1. **Phase 1 (AP Mode)**: Configuration portal that scans WiFi and allows setup
2. **Phase 2 (Station Mode)**: Main interface after connecting to user's WiFi

**Key Features:**
- Configuration web server scans WiFi networks automatically
- User-friendly network selection (no manual SSID entry)
- AP mode disabled after successful connection
- Two separate web servers for different purposes
- Clean reboot between phases

This design ensures users can easily configure WiFi without needing to know network details beforehand!

