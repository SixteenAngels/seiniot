#include "web_server.h"
#include "esp_http_server.h"
#include "esp_log.h"
#include "fpga_service.h"
#include "ai_inference.h"
#include "wifi_manager.h"
#include "esp_system.h"
#include "esp_timer.h"
#include "esp_wifi.h"
#include "cJSON.h"
#include <string.h>
#include <stdbool.h>
#include <stdlib.h>
#include <stdint.h>
#include <math.h>

static const char *TAG = "web_server";

static httpd_handle_t server_handle = NULL;
static httpd_handle_t ws_handle = NULL;

#define MAX_WS_CLIENTS 4
static int ws_client_fds[MAX_WS_CLIENTS] = {0};
static int ws_client_count = 0;

// Forward declarations
static esp_err_t http_get_handler(httpd_req_t *req);
static esp_err_t http_get_config_handler(httpd_req_t *req);
static esp_err_t http_api_wifi_scan_handler(httpd_req_t *req);
static esp_err_t http_api_wifi_connect_handler(httpd_req_t *req);
static esp_err_t http_api_status_handler(httpd_req_t *req);
static esp_err_t http_api_handshake_handler(httpd_req_t *req);
static esp_err_t http_api_ping_handler(httpd_req_t *req);
static esp_err_t http_api_fir_handler(httpd_req_t *req);
static esp_err_t http_api_fft_handler(httpd_req_t *req);
static esp_err_t http_api_weights_handler(httpd_req_t *req);
static esp_err_t http_api_metrics_handler(httpd_req_t *req);
static esp_err_t http_api_ai_load_handler(httpd_req_t *req);
static esp_err_t http_api_ai_inference_handler(httpd_req_t *req);
static esp_err_t http_api_ai_info_handler(httpd_req_t *req);
static esp_err_t ws_handler(httpd_req_t *req);

// HTML Dashboard (embedded) - include after all standard headers
#include "dashboard_html.h"
#include "wifi_config_html.h"

static esp_err_t http_get_handler(httpd_req_t *req)
{
    // If in AP mode, show WiFi config page, otherwise show dashboard
    if (wifi_is_ap_mode()) {
        httpd_resp_set_type(req, "text/html");
        httpd_resp_send(req, wifi_config_html, HTTPD_RESP_USE_STRLEN);
    } else {
        httpd_resp_set_type(req, "text/html");
        httpd_resp_send(req, dashboard_html, HTTPD_RESP_USE_STRLEN);
    }
    return ESP_OK;
}

static esp_err_t http_get_config_handler(httpd_req_t *req)
{
    httpd_resp_set_type(req, "text/html");
    httpd_resp_send(req, wifi_config_html, HTTPD_RESP_USE_STRLEN);
    return ESP_OK;
}

static esp_err_t http_api_wifi_scan_handler(httpd_req_t *req)
{
    wifi_ap_record_t *ap_list = NULL;
    uint16_t ap_count = 0;

    esp_err_t ret = wifi_scan(&ap_list, &ap_count);
    
    cJSON *json = cJSON_CreateObject();
    if (ret == ESP_OK) {
        cJSON_AddBoolToObject(json, "success", true);
        cJSON *networks = cJSON_CreateArray();
        
        for (uint16_t i = 0; i < ap_count; i++) {
            cJSON *network = cJSON_CreateObject();
            cJSON_AddStringToObject(network, "ssid", (char*)ap_list[i].ssid);
            cJSON_AddNumberToObject(network, "rssi", ap_list[i].rssi);
            cJSON_AddNumberToObject(network, "channel", ap_list[i].primary);
            
            const char *auth_mode_str = "Unknown";
            switch (ap_list[i].authmode) {
                case WIFI_AUTH_OPEN: auth_mode_str = "Open"; break;
                case WIFI_AUTH_WEP: auth_mode_str = "WEP"; break;
                case WIFI_AUTH_WPA_PSK: auth_mode_str = "WPA"; break;
                case WIFI_AUTH_WPA2_PSK: auth_mode_str = "WPA2"; break;
                case WIFI_AUTH_WPA_WPA2_PSK: auth_mode_str = "WPA/WPA2"; break;
                case WIFI_AUTH_WPA3_PSK: auth_mode_str = "WPA3"; break;
                default: break;
            }
            cJSON_AddStringToObject(network, "auth", auth_mode_str);
            
            cJSON_AddItemToArray(networks, network);
        }
        
        cJSON_AddItemToObject(json, "networks", networks);
        
        if (ap_list) {
            free(ap_list);
        }
    } else {
        cJSON_AddBoolToObject(json, "success", false);
        cJSON_AddStringToObject(json, "error", esp_err_to_name(ret));
    }

    char *json_str = cJSON_Print(json);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(json);
    
    return ESP_OK;
}

// Timer callback for scheduled reboot
static void reboot_timer_callback(void* arg)
{
    ESP_LOGI(TAG, "Rebooting device to complete WiFi setup...");
    vTaskDelay(pdMS_TO_TICKS(500)); // Small delay to ensure log is sent
    esp_restart();
}

static esp_err_t http_api_wifi_connect_handler(httpd_req_t *req)
{
    char content[512];
    int ret = httpd_req_recv(req, content, sizeof(content) - 1);
    if (ret <= 0) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    content[ret] = '\0';

    cJSON *json = cJSON_Parse(content);
    if (json == NULL) {
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    cJSON *ssid_item = cJSON_GetObjectItem(json, "ssid");
    cJSON *password_item = cJSON_GetObjectItem(json, "password");
    
    if (ssid_item == NULL || !cJSON_IsString(ssid_item)) {
        cJSON_Delete(json);
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    const char *ssid = cJSON_GetStringValue(ssid_item);
    const char *password = password_item ? cJSON_GetStringValue(password_item) : "";

    esp_err_t err = wifi_connect(ssid, password);

    cJSON *response = cJSON_CreateObject();
    cJSON_AddBoolToObject(response, "success", err == ESP_OK);
    if (err != ESP_OK) {
        cJSON_AddStringToObject(response, "error", esp_err_to_name(err));
    } else {
        cJSON_AddStringToObject(response, "message", "Connecting to WiFi... Device will reboot in 3 seconds.");
        
        // Schedule reboot after 3 seconds to complete WiFi setup
        esp_timer_handle_t reboot_timer = NULL;
        const esp_timer_create_args_t reboot_timer_args = {
            .callback = &reboot_timer_callback,
            .name = "wifi_reboot_timer"
        };
        
        if (esp_timer_create(&reboot_timer_args, &reboot_timer) == ESP_OK) {
            esp_timer_start_once(reboot_timer, 3000000); // 3 seconds in microseconds
            ESP_LOGI(TAG, "WiFi credentials saved. Device will reboot in 3 seconds to complete setup.");
        } else {
            ESP_LOGE(TAG, "Failed to create reboot timer");
        }
    }

    char *json_str = cJSON_Print(response);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(response);
    cJSON_Delete(json);
    
    return ESP_OK;
}

static esp_err_t http_api_status_handler(httpd_req_t *req)
{
    cJSON *json = cJSON_CreateObject();
    cJSON_AddBoolToObject(json, "fpga_authenticated", fpga_is_authenticated());
    cJSON_AddBoolToObject(json, "wifi_connected", wifi_is_connected());
    cJSON_AddNumberToObject(json, "free_heap", esp_get_free_heap_size());
    cJSON_AddNumberToObject(json, "uptime", esp_timer_get_time() / 1000000);

    char *json_str = cJSON_Print(json);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(json);
    return ESP_OK;
}

static esp_err_t http_api_handshake_handler(httpd_req_t *req)
{
    esp_err_t ret = fpga_handshake();
    cJSON *json = cJSON_CreateObject();
    cJSON_AddBoolToObject(json, "success", ret == ESP_OK);
    if (ret != ESP_OK) {
        cJSON_AddStringToObject(json, "error", esp_err_to_name(ret));
    }

    char *json_str = cJSON_Print(json);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(json);
    return ESP_OK;
}

static esp_err_t http_api_ping_handler(httpd_req_t *req)
{
    esp_err_t ret = fpga_ping();
    cJSON *json = cJSON_CreateObject();
    cJSON_AddBoolToObject(json, "success", ret == ESP_OK);
    if (ret != ESP_OK) {
        cJSON_AddStringToObject(json, "error", esp_err_to_name(ret));
    }

    char *json_str = cJSON_Print(json);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(json);
    return ESP_OK;
}

static esp_err_t http_api_fir_handler(httpd_req_t *req)
{
    char content[1024];
    int ret = httpd_req_recv(req, content, sizeof(content) - 1);
    if (ret <= 0) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    content[ret] = '\0';

    cJSON *json = cJSON_Parse(content);
    if (json == NULL) {
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    cJSON *data_array = cJSON_GetObjectItem(json, "data");
    if (data_array == NULL || !cJSON_IsArray(data_array)) {
        cJSON_Delete(json);
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    int array_size = cJSON_GetArraySize(data_array);
    uint8_t *data = (uint8_t*)malloc(array_size);
    if (data == NULL) {
        cJSON_Delete(json);
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }

    for (int i = 0; i < array_size; i++) {
        cJSON *item = cJSON_GetArrayItem(data_array, i);
        data[i] = (uint8_t)cJSON_GetNumberValue(item);
    }

    uint8_t *resp = NULL;
    uint16_t resp_len = 0;
    esp_err_t err = fpga_fir_run(data, array_size, &resp, &resp_len);

    cJSON *response = cJSON_CreateObject();
    cJSON_AddBoolToObject(response, "success", err == ESP_OK);
    if (err == ESP_OK && resp != NULL) {
        cJSON *result_array = cJSON_CreateArray();
        for (uint16_t i = 0; i < resp_len; i++) {
            cJSON_AddItemToArray(result_array, cJSON_CreateNumber(resp[i]));
        }
        cJSON_AddItemToObject(response, "result", result_array);
        free(resp);
    } else {
        cJSON_AddStringToObject(response, "error", esp_err_to_name(err));
    }

    char *json_str = cJSON_Print(response);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(response);
    cJSON_Delete(json);
    free(data);
    return ESP_OK;
}

static esp_err_t http_api_fft_handler(httpd_req_t *req)
{
    char content[1024];
    int ret = httpd_req_recv(req, content, sizeof(content) - 1);
    if (ret <= 0) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    content[ret] = '\0';

    cJSON *json = cJSON_Parse(content);
    if (json == NULL) {
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    cJSON *data_array = cJSON_GetObjectItem(json, "data");
    if (data_array == NULL || !cJSON_IsArray(data_array)) {
        cJSON_Delete(json);
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    int array_size = cJSON_GetArraySize(data_array);
    uint8_t *data = (uint8_t*)malloc(array_size);
    if (data == NULL) {
        cJSON_Delete(json);
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }

    for (int i = 0; i < array_size; i++) {
        cJSON *item = cJSON_GetArrayItem(data_array, i);
        data[i] = (uint8_t)cJSON_GetNumberValue(item);
    }

    uint8_t *resp = NULL;
    uint16_t resp_len = 0;
    esp_err_t err = fpga_fft_run(data, array_size, &resp, &resp_len);

    cJSON *response = cJSON_CreateObject();
    cJSON_AddBoolToObject(response, "success", err == ESP_OK);
    if (err == ESP_OK && resp != NULL) {
        cJSON *result_array = cJSON_CreateArray();
        for (uint16_t i = 0; i < resp_len; i++) {
            cJSON_AddItemToArray(result_array, cJSON_CreateNumber(resp[i]));
        }
        cJSON_AddItemToObject(response, "result", result_array);
        free(resp);
    } else {
        cJSON_AddStringToObject(response, "error", esp_err_to_name(err));
    }

    char *json_str = cJSON_Print(response);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(response);
    cJSON_Delete(json);
    free(data);
    return ESP_OK;
}

static esp_err_t http_api_weights_handler(httpd_req_t *req)
{
    char content[2048];
    int ret = httpd_req_recv(req, content, sizeof(content) - 1);
    if (ret <= 0) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    content[ret] = '\0';

    cJSON *json = cJSON_Parse(content);
    if (json == NULL) {
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    cJSON *weights_array = cJSON_GetObjectItem(json, "weights");
    cJSON *fragment_item = cJSON_GetObjectItem(json, "fragment");
    if (weights_array == NULL || !cJSON_IsArray(weights_array) || fragment_item == NULL) {
        cJSON_Delete(json);
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    int array_size = cJSON_GetArraySize(weights_array);
    uint8_t *weights = (uint8_t*)malloc(array_size);
    if (weights == NULL) {
        cJSON_Delete(json);
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }

    for (int i = 0; i < array_size; i++) {
        cJSON *item = cJSON_GetArrayItem(weights_array, i);
        weights[i] = (uint8_t)cJSON_GetNumberValue(item);
    }

    uint16_t fragment = (uint16_t)cJSON_GetNumberValue(fragment_item);
    esp_err_t err = fpga_load_weights(weights, array_size, fragment);

    cJSON *response = cJSON_CreateObject();
    cJSON_AddBoolToObject(response, "success", err == ESP_OK);
    if (err != ESP_OK) {
        cJSON_AddStringToObject(response, "error", esp_err_to_name(err));
    }

    char *json_str = cJSON_Print(response);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(response);
    cJSON_Delete(json);
    free(weights);
    return ESP_OK;
}

static esp_err_t http_api_metrics_handler(httpd_req_t *req)
{
    cJSON *json = cJSON_CreateObject();
    cJSON_AddNumberToObject(json, "uptime", esp_timer_get_time() / 1000000);
    cJSON_AddNumberToObject(json, "free_heap", esp_get_free_heap_size());
    cJSON_AddNumberToObject(json, "min_free_heap", esp_get_minimum_free_heap_size());
    
    wifi_ap_record_t ap_info;
    if (esp_wifi_sta_get_ap_info(&ap_info) == ESP_OK) {
        cJSON_AddNumberToObject(json, "rssi", ap_info.rssi);
    }

    char *json_str = cJSON_Print(json);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(json);
    return ESP_OK;
}

static esp_err_t http_api_ai_load_handler(httpd_req_t *req)
{
    char content[4096];
    int ret = httpd_req_recv(req, content, sizeof(content) - 1);
    if (ret <= 0) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    content[ret] = '\0';

    cJSON *json = cJSON_Parse(content);
    if (json == NULL) {
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    cJSON *type_item = cJSON_GetObjectItem(json, "type");
    cJSON *weights_array = cJSON_GetObjectItem(json, "weights");
    if (type_item == NULL || weights_array == NULL || !cJSON_IsArray(weights_array)) {
        cJSON_Delete(json);
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    const char *type_str = cJSON_GetStringValue(type_item);
    ai_model_type_t model_type = AI_MODEL_MNIST;
    if (strcmp(type_str, "cifar10") == 0) {
        model_type = AI_MODEL_CIFAR10;
    }

    int array_size = cJSON_GetArraySize(weights_array);
    uint8_t *weights = (uint8_t*)malloc(array_size);
    if (weights == NULL) {
        cJSON_Delete(json);
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }

    for (int i = 0; i < array_size; i++) {
        cJSON *item = cJSON_GetArrayItem(weights_array, i);
        weights[i] = (uint8_t)cJSON_GetNumberValue(item);
    }

    esp_err_t err = ai_load_model(model_type, weights, array_size);

    cJSON *response = cJSON_CreateObject();
    cJSON_AddBoolToObject(response, "success", err == ESP_OK);
    if (err != ESP_OK) {
        cJSON_AddStringToObject(response, "error", esp_err_to_name(err));
    }

    char *json_str = cJSON_Print(response);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(response);
    cJSON_Delete(json);
    free(weights);
    return ESP_OK;
}

static esp_err_t http_api_ai_inference_handler(httpd_req_t *req)
{
    char content[2048];
    int ret = httpd_req_recv(req, content, sizeof(content) - 1);
    if (ret <= 0) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    content[ret] = '\0';

    cJSON *json = cJSON_Parse(content);
    if (json == NULL) {
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    cJSON *input_array = cJSON_GetObjectItem(json, "input");
    if (input_array == NULL || !cJSON_IsArray(input_array)) {
        cJSON_Delete(json);
        httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, NULL);
        return ESP_FAIL;
    }

    int array_size = cJSON_GetArraySize(input_array);
    uint8_t *input = (uint8_t*)malloc(array_size);
    if (input == NULL) {
        cJSON_Delete(json);
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }

    for (int i = 0; i < array_size; i++) {
        cJSON *item = cJSON_GetArrayItem(input_array, i);
        input[i] = (uint8_t)cJSON_GetNumberValue(item);
    }

    float *output = NULL;
    size_t output_len = 0;
    esp_err_t err = ai_inference(input, array_size, &output, &output_len);

    cJSON *response = cJSON_CreateObject();
    cJSON_AddBoolToObject(response, "success", err == ESP_OK);
    if (err == ESP_OK && output != NULL) {
        cJSON *result_array = cJSON_CreateArray();
        for (size_t i = 0; i < output_len; i++) {
            cJSON_AddItemToArray(result_array, cJSON_CreateNumber(output[i]));
        }
        cJSON_AddItemToObject(response, "predictions", result_array);
        free(output);
    } else {
        cJSON_AddStringToObject(response, "error", esp_err_to_name(err));
    }

    char *json_str = cJSON_Print(response);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(response);
    cJSON_Delete(json);
    free(input);
    return ESP_OK;
}

static esp_err_t http_api_ai_info_handler(httpd_req_t *req)
{
    cJSON *json = ai_get_model_info();
    if (json == NULL) {
        json = cJSON_CreateObject();
        cJSON_AddStringToObject(json, "status", "no_model_loaded");
    }

    char *json_str = cJSON_Print(json);
    httpd_resp_set_type(req, "application/json");
    httpd_resp_send(req, json_str, HTTPD_RESP_USE_STRLEN);
    free(json_str);
    cJSON_Delete(json);
    return ESP_OK;
}

static void ws_register_client(int fd)
{
    for (int i = 0; i < MAX_WS_CLIENTS; i++) {
        if (ws_client_fds[i] == 0) {
            ws_client_fds[i] = fd;
            ws_client_count++;
            ESP_LOGI(TAG, "WebSocket client connected (fd=%d, total=%d)", fd, ws_client_count);
            return;
        }
    }
    ESP_LOGW(TAG, "Max WebSocket clients reached");
}

static void ws_unregister_client(int fd)
{
    for (int i = 0; i < MAX_WS_CLIENTS; i++) {
        if (ws_client_fds[i] == fd) {
            ws_client_fds[i] = 0;
            ws_client_count--;
            ESP_LOGI(TAG, "WebSocket client disconnected (fd=%d, total=%d)", fd, ws_client_count);
            return;
        }
    }
}

static esp_err_t ws_handler(httpd_req_t *req)
{
    if (req->method == HTTP_GET) {
        ESP_LOGI(TAG, "WebSocket handshake");
        return ESP_OK;
    }

    httpd_ws_frame_t ws_pkt;
    memset(&ws_pkt, 0, sizeof(httpd_ws_frame_t));
    esp_err_t ret = httpd_ws_recv_frame(req, &ws_pkt, 0);  // Get frame type and size
    if (ret != ESP_OK) {
        return ret;
    }
    ws_pkt.payload = (uint8_t*)calloc(1, ws_pkt.len > 0 ? ws_pkt.len : 1024);
    if (ws_pkt.payload == NULL) {
        return ESP_ERR_NO_MEM;
    }

    if (ws_pkt.type == HTTPD_WS_TYPE_TEXT || ws_pkt.type == HTTPD_WS_TYPE_BINARY) {
        if (ws_pkt.len > 0) {
            ret = httpd_ws_recv_frame(req, &ws_pkt, ws_pkt.len);
            if (ret != ESP_OK) {
                free(ws_pkt.payload);
                return ret;
            }
        }
        if (ws_pkt.len > 0) {
            ws_register_client(httpd_req_to_sockfd(req));
            
            // Handle commands
            if (ws_pkt.type == HTTPD_WS_TYPE_TEXT) {
                cJSON *json = cJSON_Parse((char*)ws_pkt.payload);
                if (json != NULL) {
                    cJSON *cmd = cJSON_GetObjectItem(json, "cmd");
                    if (cmd != NULL && cJSON_IsString(cmd)) {
                        const char *cmd_str = cJSON_GetStringValue(cmd);
                        if (strcmp(cmd_str, "start_stream") == 0) {
                            // Start streaming (handled by streaming_task)
                        } else if (strcmp(cmd_str, "stop_stream") == 0) {
                            // Stop streaming
                        }
                    }
                    cJSON_Delete(json);
                }
            }
        }
    }

    if (ws_pkt.type == HTTPD_WS_TYPE_CLOSE) {
        ws_unregister_client(httpd_req_to_sockfd(req));
    }

    free(ws_pkt.payload);
    return ESP_OK;
}

void websocket_broadcast_data(const char *type, const uint8_t *data, size_t len)
{
    if (ws_client_count == 0) {
        return;
    }

    cJSON *json = cJSON_CreateObject();
    cJSON_AddStringToObject(json, "type", type);
    cJSON *data_array = cJSON_CreateArray();
    for (size_t i = 0; i < len; i++) {
        cJSON_AddItemToArray(data_array, cJSON_CreateNumber(data[i]));
    }
    cJSON_AddItemToObject(json, "data", data_array);

    char *json_str = cJSON_Print(json);
    if (json_str == NULL) {
        cJSON_Delete(json);
        return;
    }

    httpd_ws_frame_t ws_pkt;
    memset(&ws_pkt, 0, sizeof(httpd_ws_frame_t));
    ws_pkt.payload = (uint8_t*)json_str;
    ws_pkt.len = strlen(json_str);
    ws_pkt.type = HTTPD_WS_TYPE_TEXT;

    for (int i = 0; i < MAX_WS_CLIENTS; i++) {
        if (ws_client_fds[i] != 0) {
            httpd_ws_send_frame_async(ws_handle, ws_client_fds[i], &ws_pkt);
        }
    }

    free(json_str);
    cJSON_Delete(json);
}

void websocket_broadcast_status(void)
{
    if (ws_client_count == 0) {
        return;
    }

    cJSON *json = cJSON_CreateObject();
    cJSON_AddStringToObject(json, "type", "status");
    cJSON_AddBoolToObject(json, "fpga_authenticated", fpga_is_authenticated());
    cJSON_AddBoolToObject(json, "wifi_connected", wifi_is_connected());
    cJSON_AddNumberToObject(json, "free_heap", esp_get_free_heap_size());
    cJSON_AddNumberToObject(json, "uptime", esp_timer_get_time() / 1000000);

    char *json_str = cJSON_Print(json);
    if (json_str == NULL) {
        cJSON_Delete(json);
        return;
    }

    httpd_ws_frame_t ws_pkt;
    memset(&ws_pkt, 0, sizeof(httpd_ws_frame_t));
    ws_pkt.payload = (uint8_t*)json_str;
    ws_pkt.len = strlen(json_str);
    ws_pkt.type = HTTPD_WS_TYPE_TEXT;

    for (int i = 0; i < MAX_WS_CLIENTS; i++) {
        if (ws_client_fds[i] != 0) {
            httpd_ws_send_frame_async(ws_handle, ws_client_fds[i], &ws_pkt);
        }
    }

    free(json_str);
    cJSON_Delete(json);
}

void web_server_start(void)
{
    // If server is already started, don't start it again
    if (server_handle != NULL) {
        ESP_LOGI(TAG, "HTTP server already started");
        return;
    }
    
    httpd_config_t config = HTTPD_DEFAULT_CONFIG();
    config.max_open_sockets = MAX_WS_CLIENTS + 2;
    config.max_uri_handlers = 20;

    ESP_LOGI(TAG, "Starting HTTP server on port %d", config.server_port);
    if (httpd_start(&server_handle, &config) == ESP_OK) {
        // Register URI handlers
        httpd_uri_t root = {
            .uri = "/",
            .method = HTTP_GET,
            .handler = http_get_handler,
        };
        httpd_register_uri_handler(server_handle, &root);

        httpd_uri_t config_page = {
            .uri = "/config",
            .method = HTTP_GET,
            .handler = http_get_config_handler,
        };
        httpd_register_uri_handler(server_handle, &config_page);

        httpd_uri_t api_wifi_scan = {
            .uri = "/api/wifi/scan",
            .method = HTTP_GET,
            .handler = http_api_wifi_scan_handler,
        };
        httpd_register_uri_handler(server_handle, &api_wifi_scan);

        httpd_uri_t api_wifi_connect = {
            .uri = "/api/wifi/connect",
            .method = HTTP_POST,
            .handler = http_api_wifi_connect_handler,
        };
        httpd_register_uri_handler(server_handle, &api_wifi_connect);

        httpd_uri_t api_status = {
            .uri = "/api/status",
            .method = HTTP_GET,
            .handler = http_api_status_handler,
        };
        httpd_register_uri_handler(server_handle, &api_status);

        httpd_uri_t api_handshake = {
            .uri = "/api/handshake",
            .method = HTTP_POST,
            .handler = http_api_handshake_handler,
        };
        httpd_register_uri_handler(server_handle, &api_handshake);

        httpd_uri_t api_ping = {
            .uri = "/api/ping",
            .method = HTTP_POST,
            .handler = http_api_ping_handler,
        };
        httpd_register_uri_handler(server_handle, &api_ping);

        httpd_uri_t api_fir = {
            .uri = "/api/fir",
            .method = HTTP_POST,
            .handler = http_api_fir_handler,
        };
        httpd_register_uri_handler(server_handle, &api_fir);

        httpd_uri_t api_fft = {
            .uri = "/api/fft",
            .method = HTTP_POST,
            .handler = http_api_fft_handler,
        };
        httpd_register_uri_handler(server_handle, &api_fft);

        httpd_uri_t api_weights = {
            .uri = "/api/weights",
            .method = HTTP_POST,
            .handler = http_api_weights_handler,
        };
        httpd_register_uri_handler(server_handle, &api_weights);

        httpd_uri_t api_metrics = {
            .uri = "/api/metrics",
            .method = HTTP_GET,
            .handler = http_api_metrics_handler,
        };
        httpd_register_uri_handler(server_handle, &api_metrics);

        httpd_uri_t api_ai_load = {
            .uri = "/api/ai/load",
            .method = HTTP_POST,
            .handler = http_api_ai_load_handler,
        };
        httpd_register_uri_handler(server_handle, &api_ai_load);

        httpd_uri_t api_ai_inference = {
            .uri = "/api/ai/inference",
            .method = HTTP_POST,
            .handler = http_api_ai_inference_handler,
        };
        httpd_register_uri_handler(server_handle, &api_ai_inference);

        httpd_uri_t api_ai_info = {
            .uri = "/api/ai/info",
            .method = HTTP_GET,
            .handler = http_api_ai_info_handler,
        };
        httpd_register_uri_handler(server_handle, &api_ai_info);

        // WebSocket handler
        httpd_uri_t ws = {
            .uri = "/ws",
            .method = HTTP_GET,
            .handler = ws_handler,
            .is_websocket = true,
        };
        httpd_register_uri_handler(server_handle, &ws);
        ws_handle = server_handle;

        ESP_LOGI(TAG, "HTTP server started");
    } else {
        ESP_LOGE(TAG, "Failed to start HTTP server");
    }
}

