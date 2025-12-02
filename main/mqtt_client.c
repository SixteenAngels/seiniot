#include "mqtt_client.h"
#include "esp_log.h"
#include "esp_mqtt.h"
#include "cJSON.h"
#include <string.h>
#include <stdbool.h>
#include <stdlib.h>

static const char *TAG = "mqtt_client";

// MQTT Configuration
#define MQTT_BROKER_URI "mqtt://192.168.1.100:1883"  // Change to your broker
#define MQTT_DEVICE_ID  "device001"
#define MQTT_USERNAME   NULL  // Set if broker requires auth
#define MQTT_PASSWORD   NULL

static esp_mqtt_client_handle_t mqtt_client = NULL;
static bool mqtt_connected = false;

static void mqtt_event_handler(void *handler_args, esp_event_base_t base,
                                int32_t event_id, void *event_data)
{
    esp_mqtt_event_handle_t event = (esp_mqtt_event_handle_t)event_data;
    esp_mqtt_client_handle_t client = event->client;

    switch ((esp_mqtt_event_id_t)event_id) {
        case MQTT_EVENT_CONNECTED:
            ESP_LOGI(TAG, "MQTT Connected");
            mqtt_connected = true;
            // Subscribe to commands
            esp_mqtt_client_subscribe(client, "sein-iot/device001/commands/#", 0);
            break;

        case MQTT_EVENT_DISCONNECTED:
            ESP_LOGI(TAG, "MQTT Disconnected");
            mqtt_connected = false;
            break;

        case MQTT_EVENT_SUBSCRIBED:
            ESP_LOGI(TAG, "MQTT subscribed, msg_id=%d", event->msg_id);
            break;

        case MQTT_EVENT_PUBLISHED:
            ESP_LOGD(TAG, "MQTT published, msg_id=%d", event->msg_id);
            break;

        case MQTT_EVENT_DATA:
            ESP_LOGI(TAG, "MQTT data received, topic=%.*s, data=%.*s",
                     event->topic_len, event->topic,
                     event->data_len, event->data);
            // Handle commands here
            break;

        case MQTT_EVENT_ERROR:
            ESP_LOGE(TAG, "MQTT error");
            break;

        default:
            break;
    }
}

void mqtt_app_start(void)
{
    esp_mqtt_client_config_t mqtt_cfg = {
        .broker.address.uri = MQTT_BROKER_URI,
        .credentials.username = MQTT_USERNAME,
        .credentials.authentication.password = MQTT_PASSWORD,
    };

    mqtt_client = esp_mqtt_client_init(&mqtt_cfg);
    esp_mqtt_client_register_event(mqtt_client, ESP_EVENT_ANY_ID, mqtt_event_handler, NULL);
    esp_mqtt_client_start(mqtt_client);
    ESP_LOGI(TAG, "MQTT client started");
}

void mqtt_publish_sensor_data(const char *sensor, float value)
{
    if (!mqtt_connected || mqtt_client == NULL) {
        return;
    }

    cJSON *json = cJSON_CreateObject();
    cJSON_AddStringToObject(json, "sensor", sensor);
    cJSON_AddNumberToObject(json, "value", value);
    cJSON_AddNumberToObject(json, "timestamp", (double)esp_timer_get_time() / 1000000.0);

    char *json_str = cJSON_Print(json);
    char topic[128];
    snprintf(topic, sizeof(topic), "sein-iot/%s/sensors/%s", MQTT_DEVICE_ID, sensor);

    esp_mqtt_client_publish(mqtt_client, topic, json_str, 0, 1, 0);
    free(json_str);
    cJSON_Delete(json);
}

void mqtt_publish_fpga_result(const uint8_t *data, size_t len)
{
    if (!mqtt_connected || mqtt_client == NULL || data == NULL) {
        return;
    }

    // Convert to hex string
    char *hex_str = (char*)malloc(len * 2 + 1);
    if (hex_str == NULL) {
        return;
    }

    for (size_t i = 0; i < len; i++) {
        sprintf(&hex_str[i * 2], "%02X", data[i]);
    }
    hex_str[len * 2] = '\0';

    char topic[128];
    snprintf(topic, sizeof(topic), "sein-iot/%s/fpga/results", MQTT_DEVICE_ID);

    esp_mqtt_client_publish(mqtt_client, topic, hex_str, 0, 1, 0);
    free(hex_str);
}

bool mqtt_is_connected(void)
{
    return mqtt_connected;
}

