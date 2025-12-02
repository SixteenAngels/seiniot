#include "wifi_manager.h"
#include "esp_wifi.h"
#include "esp_event.h"
#include "esp_log.h"
#include "esp_netif.h"
#include "nvs_flash.h"
#include "nvs.h"
#include "freertos/FreeRTOS.h"
#include "freertos/event_groups.h"
#include <string.h>
#include <stdbool.h>

static const char *TAG = "wifi_manager";

static EventGroupHandle_t s_wifi_event_group = NULL;
static int s_retry_num = 0;
static bool connected = false;
static bool ap_mode = true;
static bool config_phase = false;  // True during Phase 1 (config), false in Phase 2 (normal operation)
static esp_netif_t *ap_netif = NULL;
static esp_netif_t *sta_netif = NULL;

#define WIFI_CONNECTED_BIT BIT0
#define WIFI_FAIL_BIT      BIT1

static void event_handler(void* arg, esp_event_base_t event_base,
                          int32_t event_id, void* event_data)
{
    if (event_base == WIFI_EVENT && event_id == WIFI_EVENT_AP_START) {
        ESP_LOGI(TAG, "WiFi AP started");
    } else if (event_base == WIFI_EVENT && event_id == WIFI_EVENT_AP_STOP) {
        ESP_LOGI(TAG, "WiFi AP stopped");
    } else if (event_base == WIFI_EVENT && event_id == WIFI_EVENT_STA_START) {
        esp_wifi_connect();
    } else if (event_base == WIFI_EVENT && event_id == WIFI_EVENT_STA_DISCONNECTED) {
        connected = false;
        if (s_retry_num < 5) {
            esp_wifi_connect();
            s_retry_num++;
            ESP_LOGI(TAG, "Retry to connect to AP (%d/5)", s_retry_num);
        } else {
            if (s_wifi_event_group) {
                xEventGroupSetBits(s_wifi_event_group, WIFI_FAIL_BIT);
            }
            ESP_LOGE(TAG, "Failed to connect after 5 attempts");

            // Stop retry attempts
            s_retry_num = 99; // Prevent further retries
            
            // Phase 2 → Phase 1 fallback:
            // If STA cannot connect, fall back to AP setup mode so user can reconfigure.
            ESP_LOGW(TAG, "Falling back to AP setup mode for reconfiguration");
            wifi_set_config_phase(true);
            
            // Stop STA connection attempts before starting AP
            esp_wifi_disconnect();
            
            wifi_start_ap();
        }
    } else if (event_base == IP_EVENT && event_id == IP_EVENT_STA_GOT_IP) {
        ip_event_got_ip_t* event = (ip_event_got_ip_t*) event_data;
        ESP_LOGI(TAG, "Got IP:" IPSTR, IP2STR(&event->ip_info.ip));
        s_retry_num = 0;
        connected = true;
        // Don't disable AP mode if we're in config phase - keep config page visible until reboot
        if (!config_phase) {
            ap_mode = false;
        } else {
            ESP_LOGI(TAG, "Station connected but keeping AP active (config phase - will reboot soon)");
        }
        if (s_wifi_event_group) {
            xEventGroupSetBits(s_wifi_event_group, WIFI_CONNECTED_BIT);
        }
    }
}

void wifi_manager_init(void)
{
    s_wifi_event_group = xEventGroupCreate();

    ESP_ERROR_CHECK(esp_netif_init());
    ESP_ERROR_CHECK(esp_event_loop_create_default());

    // Create default AP and STA netifs (we'll decide which mode to use in app_main)
    ap_netif = esp_netif_create_default_wifi_ap();
    sta_netif = esp_netif_create_default_wifi_sta();

    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK(esp_wifi_init(&cfg));

    // Register event handlers for WiFi + IP events
    ESP_ERROR_CHECK(esp_event_handler_instance_register(WIFI_EVENT,
                                                        ESP_EVENT_ANY_ID,
                                                        &event_handler,
                                                        NULL,
                                                        NULL));
    ESP_ERROR_CHECK(esp_event_handler_instance_register(IP_EVENT,
                                                        IP_EVENT_STA_GOT_IP,
                                                        &event_handler,
                                                        NULL,
                                                        NULL));
}

void wifi_start_ap(void)
{
    wifi_config_t wifi_config = {
        .ap = {
            .ssid = WIFI_AP_SSID,
            .ssid_len = strlen(WIFI_AP_SSID),
            .password = WIFI_AP_PASSWORD,
            .channel = WIFI_AP_CHANNEL,
            .authmode = WIFI_AUTH_WPA2_PSK,
            .max_connection = WIFI_AP_MAX_CONN,
        },
    };

    if (strlen(WIFI_AP_PASSWORD) == 0) {
        wifi_config.ap.authmode = WIFI_AUTH_OPEN;
    }

    // Use APSTA mode so we can scan WiFi networks while AP is active
    // This allows the configuration page to scan and show available networks
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_APSTA));
    ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_AP, &wifi_config));
    ESP_ERROR_CHECK(esp_wifi_start());

    ap_mode = true;
    if (strlen(WIFI_AP_PASSWORD) == 0) {
        ESP_LOGI(TAG, "WiFi AP started. SSID: %s (Open - No password)", WIFI_AP_SSID);
    } else {
        ESP_LOGI(TAG, "WiFi AP started. SSID: %s, Password: %s", WIFI_AP_SSID, WIFI_AP_PASSWORD);
    }
    ESP_LOGI(TAG, "WiFi mode: APSTA (AP + Station) - scanning enabled for configuration");
}

esp_err_t wifi_start_sta(void)
{
    char ssid[32] = {0};
    char password[64] = {0};

    // Try to load saved credentials
    esp_err_t ret = wifi_load_credentials(ssid, sizeof(ssid), password, sizeof(password));
    if (ret != ESP_OK) {
        ESP_LOGI(TAG, "No saved WiFi credentials found");
        return ESP_ERR_NOT_FOUND;
    }

    return wifi_connect(ssid, password);
}

esp_err_t wifi_connect(const char *ssid, const char *password)
{
    if (!ssid) {
        return ESP_ERR_INVALID_ARG;
    }

    // Keep AP mode active during connection (APSTA mode)
    // This allows config page to remain accessible until reboot
    bool keep_ap = ap_mode;  // Remember if we were in AP mode
    
    // Prepare STA config first (before restarting WiFi)
    wifi_config_t wifi_config = {
        .sta = {
            .threshold.authmode = WIFI_AUTH_WPA2_PSK,
        },
    };

    strncpy((char*)wifi_config.sta.ssid, ssid, sizeof(wifi_config.sta.ssid) - 1);
    if (password) {
        strncpy((char*)wifi_config.sta.password, password, sizeof(wifi_config.sta.password) - 1);
    }

    if (keep_ap) {
        // Switch to APSTA mode to keep AP active while connecting to user's WiFi
        // Need to stop WiFi first, set config, change mode, then restart
        esp_wifi_stop();
        vTaskDelay(pdMS_TO_TICKS(100)); // Give WiFi time to stop
        
        // Set STA config BEFORE restarting (so it's ready when STA_START fires)
        ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_STA, &wifi_config));
        
        ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_APSTA));
        esp_wifi_start(); // Restart WiFi in APSTA mode
        vTaskDelay(pdMS_TO_TICKS(200)); // Give WiFi time to start
        ESP_LOGI(TAG, "Switched to APSTA mode - AP remains active during WiFi connection");
    } else {
        // If not in AP mode, just use Station mode
        ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
        ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_STA, &wifi_config));
    }
    
    if (!keep_ap) {
        // Only start WiFi if we're not already running (in AP mode)
        ESP_ERROR_CHECK(esp_wifi_start());
    }

    // Don't set ap_mode = false here - keep it true so config page stays visible
    // ap_mode will be set to false after reboot when credentials are loaded
    s_retry_num = 0;
    connected = false;

    ESP_LOGI(TAG, "Connecting to WiFi: %s (AP mode remains active)", ssid);

    // Save credentials
    wifi_save_credentials(ssid, password);
    
    // Explicitly trigger WiFi connection
    // If WiFi is already started (AP mode), STA_START event won't fire, so we need to connect manually
    esp_err_t ret = esp_wifi_connect();
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to initiate WiFi connection: %s", esp_err_to_name(ret));
        return ret;
    }
    
    // Keep config_phase = true so config page stays visible until reboot

    return ESP_OK;
}

esp_err_t wifi_scan(wifi_ap_record_t **ap_list, uint16_t *ap_count)
{
    if (!ap_list || !ap_count) {
        return ESP_ERR_INVALID_ARG;
    }

    // Check WiFi mode - scanning requires STA or APSTA mode
    wifi_mode_t mode;
    esp_err_t ret = esp_wifi_get_mode(&mode);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to get WiFi mode: %s", esp_err_to_name(ret));
        return ret;
    }

    if (mode == WIFI_MODE_AP) {
        ESP_LOGW(TAG, "WiFi is in AP-only mode. Switching to APSTA mode for scanning...");
        // Temporarily switch to APSTA mode to enable scanning
        ret = esp_wifi_set_mode(WIFI_MODE_APSTA);
        if (ret != ESP_OK) {
            ESP_LOGE(TAG, "Failed to switch to APSTA mode: %s", esp_err_to_name(ret));
            return ret;
        }
        vTaskDelay(pdMS_TO_TICKS(100)); // Give WiFi time to switch modes
    }

    ESP_LOGI(TAG, "Starting WiFi scan...");
    
    // Start scan
    wifi_scan_config_t scan_config = {
        .ssid = NULL,
        .bssid = NULL,
        .channel = 0,
        .show_hidden = false,
        .scan_type = WIFI_SCAN_TYPE_ACTIVE,
        .scan_time = {
            .active = {
                .min = 100,
                .max = 300
            }
        }
    };

    ret = esp_wifi_scan_start(&scan_config, true);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "WiFi scan failed: %s", esp_err_to_name(ret));
        return ret;
    }

    // Get number of APs
    uint16_t number = 0;
    ret = esp_wifi_scan_get_ap_num(&number);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to get AP count: %s", esp_err_to_name(ret));
        return ret;
    }

    ESP_LOGI(TAG, "WiFi scan completed. Found %d networks", number);

    if (number == 0) {
        *ap_list = NULL;
        *ap_count = 0;
        ESP_LOGW(TAG, "No WiFi networks found in scan");
        return ESP_OK;
    }

    // Allocate memory for AP list
    wifi_ap_record_t *ap_records = (wifi_ap_record_t*)malloc(sizeof(wifi_ap_record_t) * number);
    if (ap_records == NULL) {
        ESP_LOGE(TAG, "Failed to allocate memory for AP list");
        return ESP_ERR_NO_MEM;
    }

    // Get AP records
    ret = esp_wifi_scan_get_ap_records(&number, ap_records);
    if (ret != ESP_OK) {
        free(ap_records);
        ESP_LOGE(TAG, "Failed to get AP records: %s", esp_err_to_name(ret));
        return ret;
    }

    *ap_list = ap_records;
    *ap_count = number;

    ESP_LOGI(TAG, "WiFi scan successful - returning %d networks", number);
    return ESP_OK;
}

esp_err_t wifi_save_credentials(const char *ssid, const char *password)
{
    nvs_handle_t nvs_handle;
    esp_err_t ret = nvs_open(NVS_NAMESPACE, NVS_READWRITE, &nvs_handle);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to open NVS: %s", esp_err_to_name(ret));
        return ret;
    }

    if (ssid) {
        ret = nvs_set_str(nvs_handle, NVS_KEY_SSID, ssid);
        if (ret != ESP_OK) {
            ESP_LOGE(TAG, "Failed to save SSID: %s", esp_err_to_name(ret));
            nvs_close(nvs_handle);
            return ret;
        }
    }

    if (password) {
        ret = nvs_set_str(nvs_handle, NVS_KEY_PASSWORD, password);
        if (ret != ESP_OK) {
            ESP_LOGE(TAG, "Failed to save password: %s", esp_err_to_name(ret));
            nvs_close(nvs_handle);
            return ret;
        }
    }

    ret = nvs_commit(nvs_handle);
    nvs_close(nvs_handle);

    if (ret == ESP_OK) {
        ESP_LOGI(TAG, "WiFi credentials saved");
    }

    return ret;
}

esp_err_t wifi_load_credentials(char *ssid, size_t ssid_len, 
                                 char *password, size_t password_len)
{
    nvs_handle_t nvs_handle;
    esp_err_t ret = nvs_open(NVS_NAMESPACE, NVS_READONLY, &nvs_handle);
    if (ret != ESP_OK) {
        return ret;
    }

    size_t required_size = ssid_len;
    ret = nvs_get_str(nvs_handle, NVS_KEY_SSID, ssid, &required_size);
    if (ret != ESP_OK) {
        nvs_close(nvs_handle);
        return ret;
    }

    required_size = password_len;
    ret = nvs_get_str(nvs_handle, NVS_KEY_PASSWORD, password, &required_size);
    nvs_close(nvs_handle);

    if (ret == ESP_OK) {
        ESP_LOGI(TAG, "Loaded WiFi credentials: SSID=%s", ssid);
    }

    return ret;
}

esp_err_t wifi_get_ap_ip(char *ip_str, size_t len)
{
    if (!ip_str || len == 0) {
        return ESP_ERR_INVALID_ARG;
    }

    if (!ap_netif) {
        return ESP_ERR_INVALID_STATE;
    }

    esp_netif_ip_info_t ip_info;
    esp_err_t ret = esp_netif_get_ip_info(ap_netif, &ip_info);
    if (ret != ESP_OK) {
        return ret;
    }

    snprintf(ip_str, len, IPSTR, IP2STR(&ip_info.ip));
    return ESP_OK;
}

bool wifi_is_connected(void)
{
    return connected;
}

bool wifi_is_ap_mode(void)
{
    return ap_mode;
}

void wifi_wait_connected(void)
{
    if (!s_wifi_event_group) {
        return;
    }

    // Wait up to 30 seconds for WiFi connection (5 retries × ~6 seconds each)
    const TickType_t timeout_ticks = pdMS_TO_TICKS(30000);
    
    EventBits_t bits = xEventGroupWaitBits(s_wifi_event_group,
                                           WIFI_CONNECTED_BIT | WIFI_FAIL_BIT,
                                           pdFALSE,
                                           pdFALSE,
                                           timeout_ticks);

    if (bits & WIFI_CONNECTED_BIT) {
        ESP_LOGI(TAG, "Connected to WiFi");
    } else if (bits & WIFI_FAIL_BIT) {
        ESP_LOGE(TAG, "Failed to connect to WiFi");
        // Stop STA connection attempts
        wifi_disconnect_sta();
    } else {
        ESP_LOGW(TAG, "WiFi connection timeout - no connection or failure event received");
        // Stop STA connection attempts on timeout
        wifi_disconnect_sta();
    }
}

void wifi_disconnect_sta(void)
{
    ESP_LOGI(TAG, "Stopping WiFi STA connection attempts...");
    
    // Stop retry attempts
    s_retry_num = 99; // Set to high value to prevent retries
    
    // Disconnect STA
    esp_wifi_disconnect();
    
    // Set connected flag to false
    connected = false;
    
    // Set failure bit so wifi_wait_connected() can exit
    if (s_wifi_event_group) {
        xEventGroupSetBits(s_wifi_event_group, WIFI_FAIL_BIT);
    }
    
    ESP_LOGI(TAG, "WiFi STA disconnected - ready for AP mode fallback");
}

void wifi_disable_ap(void)
{
    if (!ap_mode) {
        ESP_LOGI(TAG, "AP mode already disabled");
        return;
    }

    ESP_LOGI(TAG, "Disabling WiFi AP mode...");
    
    // Stop WiFi completely
    esp_wifi_stop();
    vTaskDelay(pdMS_TO_TICKS(100));
    
    // Set mode to Station only (no AP)
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
    
    // Restart WiFi in Station mode only
    ESP_ERROR_CHECK(esp_wifi_start());
    
    ap_mode = false;
    config_phase = false;  // Exit config phase - we're now in normal operation
    ESP_LOGI(TAG, "WiFi AP mode disabled. Device now in Station mode only.");
}

void wifi_set_config_phase(bool phase)
{
    config_phase = phase;
    if (phase) {
        ESP_LOGI(TAG, "Entering configuration phase (Phase 1)");
    } else {
        ESP_LOGI(TAG, "Entering normal operation phase (Phase 2)");
    }
}