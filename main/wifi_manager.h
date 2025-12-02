#ifndef WIFI_MANAGER_H
#define WIFI_MANAGER_H

#include <stdbool.h>
#include "esp_err.h"
#include "esp_wifi_types.h"

// WiFi AP Configuration (Phase 1 setup AP)
// Matches system sequence: SSID "Sein-IoT-Setup", open network
#define WIFI_AP_SSID      "Sein-IoT-Setup"
#define WIFI_AP_PASSWORD  ""  // Empty password = Open AP (no authentication)
#define WIFI_AP_CHANNEL   1
#define WIFI_AP_MAX_CONN  4

// WiFi Configuration Storage Keys
#define NVS_NAMESPACE     "wifi_config"
#define NVS_KEY_SSID      "ssid"
#define NVS_KEY_PASSWORD  "password"

/**
 * @brief Initialize WiFi manager (starts in AP mode for configuration)
 */
void wifi_manager_init(void);

/**
 * @brief Check if WiFi is connected (station mode)
 * @return true if connected
 */
bool wifi_is_connected(void);

/**
 * @brief Get current WiFi mode
 * @return true if in AP mode, false if in station mode
 */
bool wifi_is_ap_mode(void);

/**
 * @brief Start WiFi Access Point for configuration
 */
void wifi_start_ap(void);

/**
 * @brief Start WiFi Station mode with saved credentials
 */
esp_err_t wifi_start_sta(void);

/**
 * @brief Connect to WiFi network
 * @param ssid Network SSID
 * @param password Network password
 * @return ESP_OK on success
 */
esp_err_t wifi_connect(const char *ssid, const char *password);

/**
 * @brief Scan for available WiFi networks
 * @param ap_list Output array for access points (caller must free)
 * @param ap_count Output number of access points found
 * @return ESP_OK on success
 */
esp_err_t wifi_scan(wifi_ap_record_t **ap_list, uint16_t *ap_count);

/**
 * @brief Save WiFi credentials to NVS
 * @param ssid Network SSID
 * @param password Network password
 * @return ESP_OK on success
 */
esp_err_t wifi_save_credentials(const char *ssid, const char *password);

/**
 * @brief Load WiFi credentials from NVS
 * @param ssid Output SSID buffer
 * @param ssid_len SSID buffer length
 * @param password Output password buffer
 * @param password_len Password buffer length
 * @return ESP_OK if credentials found, ESP_ERR_NOT_FOUND otherwise
 */
esp_err_t wifi_load_credentials(char *ssid, size_t ssid_len, 
                                 char *password, size_t password_len);

/**
 * @brief Get AP IP address
 * @param ip_str Output IP address string
 * @param len Buffer length
 * @return ESP_OK on success
 */
esp_err_t wifi_get_ap_ip(char *ip_str, size_t len);

/**
 * @brief Wait for WiFi connection (blocking)
 */
void wifi_wait_connected(void);

/**
 * @brief Disable WiFi AP mode (after connecting to user's WiFi)
 */
void wifi_disable_ap(void);

/**
 * @brief Stop/disconnect WiFi STA and stop retry attempts
 * Used when falling back to AP mode for reconfiguration
 */
void wifi_disconnect_sta(void);

/**
 * @brief Set configuration phase (Phase 1 = config, Phase 2 = normal operation)
 * @param phase true for config phase, false for normal operation
 */
void wifi_set_config_phase(bool phase);

#endif // WIFI_MANAGER_H
