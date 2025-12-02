# Complete Initialization Sequence

## Boot and Initialization Order

This document shows the exact sequence of initialization in the SEIN-IoT platform.

---

## 1. Bootloader Phase (Automatic)

```
I (29) boot: ESP-IDF v5.5.1 2nd stage bootloader
I (29) boot: compile time Nov 29 2025 20:09:33
I (29) boot: Multicore bootloader
I (29) boot: chip revision: v0.2
I (32) boot: efuse block revision: v1.3
I (36) boot.esp32s3: Boot SPI Speed : 80MHz
I (40) boot.esp32s3: SPI Mode       : DIO
I (43) boot.esp32s3: SPI Flash Size : 8MB
I (47) boot: Enabling RNG early entropy source...
I (52) boot: Partition Table:
I (54) boot: ## Label            Usage          Type ST Offset   Length
I (60) boot:  0 nvs              WiFi data        01 02 00009000 00006000
I (67) boot:  1 phy_init         RF data          01 01 0000f000 00001000
I (73) boot:  2 factory          factory app      00 00 00010000 00100000
I (80) boot: End of partition table
I (83) esp_image: segment 0: paddr=00010020 vaddr=3c0b0020 size=2e88ch (190604) map
I (124) esp_image: segment 1: paddr=0003e8b4 vaddr=3fc9cc00 size=01764h (  5988) load
I (126) esp_image: segment 2: paddr=00040020 vaddr=42000020 size=a396ch (670060) map
```

---

## 2. Application Startup Phase

### Step 1: System Initialization

```c
void app_main(void)
{
    // 1. Log startup
    ESP_LOGI(TAG, "=== SEIN-IoT Platform Starting ===");
    ESP_LOGI(TAG, "ESP-IDF Version: %s", esp_get_idf_version());
    ESP_LOGI(TAG, "Free heap: %d bytes", esp_get_free_heap_size());
```

**Expected Serial Output:**
```
I (xxx) app_main: === SEIN-IoT Platform Starting ===
I (xxx) app_main: ESP-IDF Version: v5.5.1
I (xxx) app_main: Free heap: xxxxx bytes
```

### Step 2: NVS (Non-Volatile Storage) Initialization

```c
    // 2. Initialize NVS
    esp_err_t ret = nvs_flash_init();
    if (ret == ESP_ERR_NVS_NO_FREE_PAGES || ret == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        ret = nvs_flash_init();
    }
    ESP_ERROR_CHECK(ret);
    ESP_LOGI(TAG, "NVS initialized");
```

**Expected Serial Output:**
```
I (xxx) app_main: NVS initialized
```

### Step 3: FPGA Service Initialization

```c
    // 3. Initialize FPGA with dual interface support
    fpga_service_config_t fpga_config = {
        .enable_spi = true,
        .enable_parallel = true,
        .default_interface = FPGA_INTERFACE_PARALLEL
    };
    
    fpga_service_start_dual(&fpga_config);
    ESP_LOGI(TAG, "FPGA service started (dual interface)");
```

**Expected Serial Output:**
```
I (xxx) app_main: FPGA service started (dual interface)
```

### Step 4: FPGA Configuration (Parallel Interface)

```c
    // 4. Initialize FPGA configuration via parallel interface
    if (fpga_config_init() == ESP_OK) {
        ESP_LOGI(TAG, "FPGA configuration initialized");
        
        uint8_t status;
        if (fpga_config_get_status(&status) == ESP_OK) {
            ESP_LOGI(TAG, "FPGA Status (parallel): 0x%02X", status);
        }
    }
```

**Expected Serial Output:**
```
I (xxx) app_main: FPGA configuration initialized
I (xxx) app_main: FPGA Status (parallel): 0xXX
```

### Step 5: Security Module Initialization

```c
    // 5. Initialize security module
    security_init();
    ESP_LOGI(TAG, "Security module initialized");
```

**Expected Serial Output:**
```
I (xxx) app_main: Security module initialized
```

### Step 6: FPGA Handshake

```c
    // 6. Perform FPGA handshake (with retries)
    ESP_LOGI(TAG, "Attempting FPGA handshake...");
    int handshake_retries = 3;
    bool handshake_success = false;
    
    for (int i = 0; i < handshake_retries; i++) {
        ret = fpga_handshake();
        if (ret == ESP_OK) {
            handshake_success = true;
            ESP_LOGI(TAG, "FPGA handshake successful");
            break;
        }
        ESP_LOGW(TAG, "Handshake attempt %d/%d failed: %s", i + 1, handshake_retries, esp_err_to_name(ret));
        vTaskDelay(pdMS_TO_TICKS(1000));
    }

    if (!handshake_success) {
        ESP_LOGE(TAG, "FPGA handshake failed after %d attempts", handshake_retries);
    }
```

**Expected Serial Output (Success):**
```
I (xxx) app_main: Attempting FPGA handshake...
I (xxx) app_main: FPGA handshake successful
```

**Expected Serial Output (Failure):**
```
I (xxx) app_main: Attempting FPGA handshake...
W (xxx) app_main: Handshake attempt 1/3 failed: ESP_ERR_TIMEOUT
W (xxx) app_main: Handshake attempt 2/3 failed: ESP_ERR_TIMEOUT
W (xxx) app_main: Handshake attempt 3/3 failed: ESP_ERR_TIMEOUT
E (xxx) app_main: FPGA handshake failed after 3 attempts
```

### Step 7: FPGA Tests (Currently Commented Out)

```c
    // 7. Basic FPGA tests (SKIPPED - commented out to prevent blocking)
    ESP_LOGI(TAG, "FPGA tests skipped (to prevent blocking WiFi init)");
```

**Expected Serial Output:**
```
I (xxx) app_main: FPGA tests skipped (to prevent blocking WiFi init)
```

### Step 8: AI Inference Module Initialization

```c
    // 8. Initialize AI module
    ai_init();
    ESP_LOGI(TAG, "AI inference module initialized");
```

**Expected Serial Output:**
```
I (xxx) app_main: AI inference module initialized
```

### Step 9: WiFi Manager Initialization (AP Mode)

```c
    // 9. Initialize WiFi Manager (starts in AP mode for configuration)
    wifi_manager_init();
    ESP_LOGI(TAG, "WiFi manager initialized (AP mode)");
```

**Expected Serial Output:**
```
I (xxx) app_main: WiFi manager initialized (AP mode)
I (xxx) wifi_manager: WiFi AP started. SSID: SEIN-IoT-Config, Password: sein12345
```

### Step 10: Get AP IP Address

```c
    // 10. Get AP IP address
    char ap_ip[16] = "192.168.4.1";
    if (wifi_get_ap_ip(ap_ip, sizeof(ap_ip)) == ESP_OK) {
        ESP_LOGI(TAG, "WiFi AP IP: %s", ap_ip);
    }
```

**Expected Serial Output:**
```
I (xxx) app_main: WiFi AP IP: 192.168.4.1
```

### Step 11: Web Server Start

```c
    // 11. Start web server (will show config page in AP mode)
    web_server_start();
    ESP_LOGI(TAG, "Web server started");
    ESP_LOGI(TAG, "Connect to WiFi: SEIN-IoT-Config (Password: sein12345)");
    ESP_LOGI(TAG, "Then open: http://%s/", ap_ip);
```

**Expected Serial Output:**
```
I (xxx) app_main: Web server started
I (xxx) app_main: Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
I (xxx) app_main: Then open: http://192.168.4.1/
```

### Step 12: Try to Connect to Saved WiFi

```c
    // 12. Try to load saved WiFi credentials and connect
    esp_err_t wifi_ret = wifi_start_sta();
    if (wifi_ret == ESP_OK) {
        ESP_LOGI(TAG, "Found saved WiFi credentials, connecting...");
        wifi_wait_connected();
        if (wifi_is_connected()) {
            ESP_LOGI(TAG, "WiFi connected to saved network");
        }
    } else {
        ESP_LOGI(TAG, "No saved WiFi credentials. Use web interface to configure.");
    }
```

**Expected Serial Output (No Saved Credentials):**
```
I (xxx) app_main: No saved WiFi credentials. Use web interface to configure.
```

**Expected Serial Output (With Saved Credentials):**
```
I (xxx) app_main: Found saved WiFi credentials, connecting...
I (xxx) wifi_manager: Got IP: 192.168.1.xxx
I (xxx) app_main: WiFi connected to saved network
```

### Step 13: Create Tasks

```c
    // 13. Only start FPGA processing if WiFi is connected (not in AP mode)
    if (wifi_is_connected()) {
        xTaskCreatePinnedToCore(fpga_processing_task, "fpga_proc",
                               PROCESSING_TASK_STACK, NULL,
                               PROCESSING_TASK_PRIORITY, NULL, 1);
    }

    xTaskCreatePinnedToCore(websocket_status_task, "ws_status",
                           STATUS_TASK_STACK, NULL,
                           STATUS_TASK_PRIORITY, NULL, 1);

    xTaskCreatePinnedToCore(health_monitor_task, "health",
                           HEALTH_TASK_STACK, NULL,
                           HEALTH_TASK_PRIORITY, NULL, 0);

    // 14. Start streaming task (can be controlled via web interface)
    streaming_task_start();
    ESP_LOGI(TAG, "Streaming task started");
```

**Expected Serial Output:**
```
I (xxx) app_main: Streaming task started
```

### Step 14: Platform Ready

```c
    // 15. Platform ready
    ESP_LOGI(TAG, "=== SEIN-IoT Platform Ready ===");
    ESP_LOGI(TAG, "Web dashboard: http://<device-ip>/");
    ESP_LOGI(TAG, "WebSocket: ws://<device-ip>/ws");
}
```

**Expected Serial Output:**
```
I (xxx) app_main: === SEIN-IoT Platform Ready ===
I (xxx) app_main: Web dashboard: http://<device-ip>/
I (xxx) app_main: WebSocket: ws://<device-ip>/ws
```

---

## Complete Expected Sequence (Summary)

```
[Bootloader messages...]

I (xxx) app_main: === SEIN-IoT Platform Starting ===
I (xxx) app_main: ESP-IDF Version: v5.5.1
I (xxx) app_main: Free heap: xxxxx bytes
I (xxx) app_main: NVS initialized
I (xxx) app_main: FPGA service started (dual interface)
I (xxx) app_main: FPGA configuration initialized
I (xxx) app_main: FPGA Status (parallel): 0xXX
I (xxx) app_main: Security module initialized
I (xxx) app_main: Attempting FPGA handshake...
I (xxx) app_main: FPGA handshake successful (or failed after 3 attempts)
I (xxx) app_main: FPGA tests skipped (to prevent blocking WiFi init)
I (xxx) app_main: AI inference module initialized
I (xxx) app_main: WiFi manager initialized (AP mode)
I (xxx) wifi_manager: WiFi AP started. SSID: SEIN-IoT-Config, Password: sein12345
I (xxx) app_main: WiFi AP IP: 192.168.4.1
I (xxx) app_main: Web server started
I (xxx) app_main: Connect to WiFi: SEIN-IoT-Config (Password: sein12345)
I (xxx) app_main: Then open: http://192.168.4.1/
I (xxx) app_main: No saved WiFi credentials. Use web interface to configure.
I (xxx) app_main: Streaming task started
I (xxx) app_main: === SEIN-IoT Platform Ready ===
I (xxx) app_main: Web dashboard: http://<device-ip>/
I (xxx) app_main: WebSocket: ws://<device-ip>/ws
```

---

## Task Execution (After Initialization)

Once initialized, these tasks run in parallel:

1. **websocket_status_task** (Priority 1, Core 1)
   - Broadcasts status every 2 seconds

2. **health_monitor_task** (Priority 1, Core 0)
   - Logs system health every 60 seconds

3. **streaming_task** (Priority 2)
   - Real-time FFT streaming at 10 Hz

4. **fpga_processing_task** (Priority 3, Core 1) - Only if WiFi connected
   - Periodic FPGA operations every 30 seconds

---

## Blocking Points

**Potential blocking operations (in order):**

1. **NVS initialization** - Should complete quickly
2. **FPGA service start** - Should complete quickly
3. **FPGA handshake** - Has 3 retries with 1 second delays (max 3 seconds)
4. **FPGA tests** - **COMMENTED OUT** to prevent blocking
5. **WiFi initialization** - Should complete quickly

**If WiFi AP doesn't appear, check:**
- Did it reach "WiFi manager initialized"?
- Did it reach "WiFi AP started"?
- Where does the sequence stop?

---

## Timing Estimates

| Operation | Typical Time |
|-----------|--------------|
| NVS init | < 100ms |
| FPGA service start | < 50ms |
| FPGA config init | < 50ms |
| Security init | < 50ms |
| FPGA handshake (success) | < 500ms |
| FPGA handshake (failure, 3 retries) | ~3 seconds |
| AI init | < 100ms |
| WiFi init | < 500ms |
| Web server start | < 200ms |
| **Total (success)** | **~1-2 seconds** |
| **Total (FPGA handshake fails)** | **~4-5 seconds** |

---

## Troubleshooting by Sequence Position

### Stops at "NVS initialized"
- **Issue**: FPGA service initialization failed
- **Check**: FPGA pin configuration, hardware connections

### Stops at "FPGA service started"
- **Issue**: FPGA config init failed
- **Check**: Parallel bus connections

### Stops at "Attempting FPGA handshake"
- **Issue**: Handshake hanging (no FPGA connected)
- **Solution**: Handshake has timeout, should continue after 3 retries

### Stops at "AI inference module initialized"
- **Issue**: WiFi initialization failed
- **Check**: WiFi driver errors, menuconfig settings

### Stops at "WiFi manager initialized"
- **Issue**: WiFi AP start failed
- **Check**: WiFi error messages, channel conflicts

### Reaches "Platform Ready"
- **Success!** All initialization complete

---

This sequence shows exactly what happens and in what order. Use it to identify where initialization stops if there are issues.

