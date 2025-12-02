#include <stdio.h>
#include <math.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "esp_log.h"
#include "nvs_flash.h"
#include "esp_system.h"
#include "esp_timer.h"

#include "fpga_spi.h"
#include "fpga_service.h"
#include "fpga_interface.h"
#include "fpga_config.h"
#include "security.h"
#include "wifi_manager.h"
#include "web_server.h"
#include "streaming_task.h"
#include "ai_inference.h"
#include "esp_netif.h"

static const char *TAG = "app_main";

// Task configurations
#define TELEMETRY_TASK_STACK     4096
#define TELEMETRY_TASK_PRIORITY  2
#define PROCESSING_TASK_STACK    4096
#define PROCESSING_TASK_PRIORITY 3
#define STATUS_TASK_STACK        2048
#define STATUS_TASK_PRIORITY     1
#define HEALTH_TASK_STACK        2048
#define HEALTH_TASK_PRIORITY     1

// Telemetry task removed - MQTT functionality removed

static void fpga_processing_task(void *pvParameters)
{
    ESP_LOGI(TAG, "FPGA processing task started");
    
    uint8_t test_signal[128];
    uint32_t tick = 0;
    
    while (1) {
        if (fpga_is_authenticated()) {
            // Generate test signal
            for (int i = 0; i < 128; i++) {
                float t = (float)i / 128.0f;
                float value = sin(2.0f * 3.14159f * 1000.0f * t + tick * 0.1f);
                test_signal[i] = (uint8_t)((value + 1.0f) * 127.5f);
            }
            tick++;
            
            // Run FFT
            uint8_t *result = NULL;
            uint16_t result_len = 0;
            esp_err_t ret = fpga_fft_run(test_signal, 128, &result, &result_len);
            
            if (ret == ESP_OK && result != NULL) {
                // Process result (MQTT removed)
                ESP_LOGD(TAG, "FFT result received: %d bytes", result_len);
                free(result);
            }
        }
        
        vTaskDelay(pdMS_TO_TICKS(30000));  // 30 second interval
    }
}

static void websocket_status_task(void *pvParameters)
{
    ESP_LOGI(TAG, "WebSocket status task started");
    
    while (1) {
        websocket_broadcast_status();
        vTaskDelay(pdMS_TO_TICKS(2000));  // 2 second interval
    }
}

static void health_monitor_task(void *pvParameters)
{
    ESP_LOGI(TAG, "Health monitor task started");
    
    while (1) {
        // Log system health
        ESP_LOGI(TAG, "=== System Health ===");
        ESP_LOGI(TAG, "Free heap: %d bytes", esp_get_free_heap_size());
        ESP_LOGI(TAG, "Min free heap: %d bytes", esp_get_minimum_free_heap_size());
        ESP_LOGI(TAG, "Uptime: %lld seconds", esp_timer_get_time() / 1000000);
        ESP_LOGI(TAG, "FPGA authenticated: %s", fpga_is_authenticated() ? "Yes" : "No");
        ESP_LOGI(TAG, "WiFi connected: %s", wifi_is_connected() ? "Yes" : "No");
        ESP_LOGI(TAG, "WiFi AP mode: %s", wifi_is_ap_mode() ? "Yes" : "No");
        ESP_LOGI(TAG, "Streaming active: %s", streaming_task_is_active() ? "Yes" : "No");
        
        vTaskDelay(pdMS_TO_TICKS(60000));  // 60 second interval
    }
}

void app_main(void)
{
    ESP_LOGI(TAG, "=== SEIN-IoT Platform Starting ===");
    ESP_LOGI(TAG, "ESP-IDF Version: %s", esp_get_idf_version());
    ESP_LOGI(TAG, "Free heap: %d bytes", esp_get_free_heap_size());

    // Initialize NVS
    esp_err_t ret = nvs_flash_init();
    if (ret == ESP_ERR_NVS_NO_FREE_PAGES || ret == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        ret = nvs_flash_init();
    }
    ESP_ERROR_CHECK(ret);
    ESP_LOGI(TAG, "NVS initialized");

    /**
     * Phase 1 - Tasmota-style WiFi behaviour
     *
     * 1) Start and check NVS (done above)
     * 2) Attempt WiFi STA using stored credentials
     * 3) If credentials missing  → enter AP setup mode
     * 4) If credentials wrong    → enter AP setup mode
     * 5) Start HTTP server with simple WiFi config page
     * 6) User saves new WiFi credentials
     * 7) Device reboots into STA mode
     * 8) If STA works  → continue normal operation (Phase 2)
     * 9) If STA fails  → fall back to AP mode again
     */

    // Initialize WiFi manager (creates netifs, event loop, etc.)
    wifi_manager_init();

    bool sta_connected = false;

    // Step 2: Attempt WiFi STA using stored credentials (if any)
    char saved_ssid[32] = {0};
    char saved_password[64] = {0};
    esp_err_t wifi_ret = wifi_load_credentials(saved_ssid, sizeof(saved_ssid),
                                               saved_password, sizeof(saved_password));

    if (wifi_ret == ESP_OK && strlen(saved_ssid) > 0) {
        ESP_LOGI(TAG, "Found saved WiFi credentials: %s", saved_ssid);
        ESP_LOGI(TAG, "Attempting Station connection (Phase 2 candidate)...");

        // Start AP mode immediately (APSTA) so web server can start right away
        // This allows configuration even if STA connection fails
        ESP_LOGI(TAG, "Starting AP mode for immediate web server access...");
        wifi_set_config_phase(true);  // Start in config phase
        wifi_start_ap();  // This will set APSTA mode
        
        // Start web server immediately so it's accessible while trying to connect
        web_server_start();
        ESP_LOGI(TAG, "Web server started - accessible at http://192.168.4.1/");
        
        // Now try to connect to saved WiFi (non-blocking, will retry in background)
        wifi_set_config_phase(false);  // We're trying normal operation
        wifi_connect(saved_ssid, saved_password);
        
        // Wait for connection with timeout (non-blocking for web server)
        wifi_wait_connected();

        if (wifi_is_connected()) {
            sta_connected = true;
            ESP_LOGI(TAG, "Connected to WiFi: %s", saved_ssid);
        } else {
            ESP_LOGW(TAG, "Failed to connect with saved WiFi credentials. AP mode remains active for reconfiguration.");
            // Stop STA connection attempts but keep AP active
            wifi_disconnect_sta();
            wifi_set_config_phase(true);  // Back to config phase
        }
    } else {
        ESP_LOGI(TAG, "No saved WiFi credentials found.");
    }

    // Steps 3 & 4: If no credentials or STA connection failed → ensure AP config mode (Phase 1)
    if (!sta_connected) {
        // If web server not started yet (no saved credentials case), start it now
        if (!wifi_is_ap_mode()) {
            ESP_LOGI(TAG, "Starting AP configuration mode (Phase 1).");
            wifi_set_config_phase(true);  // Phase 1 = configuration
            wifi_start_ap();
        }

        // Get AP IP address so user knows where to browse
        char ap_ip[16] = "192.168.4.1";
        if (wifi_get_ap_ip(ap_ip, sizeof(ap_ip)) == ESP_OK) {
            ESP_LOGI(TAG, "WiFi AP IP: %s", ap_ip);
            ESP_LOGI(TAG, "Connect to WiFi: Sein-IoT-Setup (Open - no password)");
            ESP_LOGI(TAG, "Then open: http://%s/ to configure WiFi.", ap_ip);
        } else {
            ESP_LOGW(TAG, "Failed to get AP IP address; using default 192.168.4.1");
            ESP_LOGI(TAG, "Connect to WiFi: Sein-IoT-Setup (Open - no password)");
            ESP_LOGI(TAG, "Then open: http://192.168.4.1/ to configure WiFi.");
        }

        // Start web server if not already started
        // (It's already started if we had saved credentials)
        web_server_start();
        ESP_LOGI(TAG, "Configuration web server available at http://192.168.4.1/");
        ESP_LOGI(TAG, "FPGA initialization will start after WiFi connection is established (Phase 2).");
    } else {
        // Phase 2: WiFi STA connected - disable AP and start main web server
        ESP_LOGI(TAG, "WiFi connection established - Entering Phase 2 (Normal Operation)");
        
        // Disable AP mode (Tasmota style - AP disappears after connection)
        wifi_disable_ap();
        ESP_LOGI(TAG, "AP mode disabled - device now in Station mode only");
        
        // Get STA IP address
        esp_netif_ip_info_t ip_info;
        if (esp_netif_get_ip_info(esp_netif_get_handle_from_ifkey("WIFI_STA_DEF"), &ip_info) == ESP_OK) {
            ESP_LOGI(TAG, "Device IP: " IPSTR, IP2STR(&ip_info.ip));
        }
        
        // Phase 2: Start Main Web Server (dashboard interface)
        web_server_start();
        ESP_LOGI(TAG, "Main web server started (Phase 2)");
        ESP_LOGI(TAG, "Web dashboard available at device IP address");
        
        // Initialize AI module (lightweight, doesn't block)
        ai_init();
        ESP_LOGI(TAG, "AI inference module initialized");

        // Initialize security module (lightweight, doesn't block)
        security_init();
        ESP_LOGI(TAG, "Security module initialized");
    }

    // WiFi connection is already handled at startup (above)
    // If we're in AP mode, user can configure via web interface
    // If we're connected, AP is already disabled

    // Platform is ready FIRST - web interface accessible immediately
    // This allows web interface access even if FPGA is not connected
    ESP_LOGI(TAG, "=== SEIN-IoT Platform Ready ===");
    if (wifi_is_connected()) {
        esp_netif_ip_info_t ip_info;
        if (esp_netif_get_ip_info(esp_netif_get_handle_from_ifkey("WIFI_STA_DEF"), &ip_info) == ESP_OK) {
            ESP_LOGI(TAG, "Web dashboard: http://" IPSTR "/", IP2STR(&ip_info.ip));
            ESP_LOGI(TAG, "WebSocket: ws://" IPSTR "/ws", IP2STR(&ip_info.ip));
        } else {
            ESP_LOGI(TAG, "Web dashboard: http://<device-ip>/");
            ESP_LOGI(TAG, "WebSocket: ws://<device-ip>/ws");
        }
    } else {
        ESP_LOGI(TAG, "Web configuration: http://192.168.4.1/");
        ESP_LOGI(TAG, "Connect to WiFi: Sein-IoT-Setup (Open - no password)");
    }
    ESP_LOGI(TAG, "Platform is accessible via web interface. Background tasks and FPGA initialization will proceed.");

    // Create background tasks AFTER platform is ready
    // Only start FPGA processing if WiFi is connected (not in AP mode)
    if (wifi_is_connected()) {
        xTaskCreatePinnedToCore(fpga_processing_task, "fpga_proc",
                               PROCESSING_TASK_STACK, NULL,
                               PROCESSING_TASK_PRIORITY, NULL, 1);
        ESP_LOGI(TAG, "FPGA processing task created");
    }

    xTaskCreatePinnedToCore(websocket_status_task, "ws_status",
                           STATUS_TASK_STACK, NULL,
                           STATUS_TASK_PRIORITY, NULL, 1);
    ESP_LOGI(TAG, "WebSocket status task created");

    xTaskCreatePinnedToCore(health_monitor_task, "health",
                           HEALTH_TASK_STACK, NULL,
                           HEALTH_TASK_PRIORITY, NULL, 0);
    ESP_LOGI(TAG, "Health monitor task created");

    // Start streaming task (can be controlled via web interface)
    streaming_task_start();
    ESP_LOGI(TAG, "Streaming task started");

    // Phase 2: Initialize FPGA LAST (after platform is ready and accessible)
    if (sta_connected && wifi_is_connected()) {
        ESP_LOGI(TAG, "Starting FPGA initialization (Phase 2 - Background)...");
        
        // Initialize FPGA with dual interface support
        ESP_LOGI(TAG, "Initializing FPGA (this may take a few seconds)...");
        fpga_service_config_t fpga_config = {
            .enable_spi = true,
            .enable_parallel = true,
            .default_interface = FPGA_INTERFACE_PARALLEL  // Use parallel for control
        };
        
        fpga_service_start_dual(&fpga_config);
        ESP_LOGI(TAG, "FPGA service started (dual interface)");
        
        // Initialize FPGA configuration via parallel interface
        if (fpga_config_init() == ESP_OK) {
            ESP_LOGI(TAG, "FPGA configuration initialized");
            
            // Read status via parallel interface
            uint8_t status;
            if (fpga_config_get_status(&status) == ESP_OK) {
                ESP_LOGI(TAG, "FPGA Status (parallel): 0x%02X", status);
            }
        }

        // Perform FPGA handshake (with retries)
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
            ESP_LOGW(TAG, "Web interface is still available. Connect FPGA and restart to enable FPGA features.");
        } else {
            ESP_LOGI(TAG, "FPGA is ready! FPGA features are now available via web interface.");
        }

        ESP_LOGI(TAG, "FPGA tests skipped (to prevent blocking)");
    } else {
        ESP_LOGI(TAG, "FPGA initialization skipped - waiting for WiFi connection (Phase 2)");
        ESP_LOGI(TAG, "Connect to WiFi AP and configure credentials to enable FPGA features.");
    }
}

