#ifndef MQTT_CLIENT_H
#define MQTT_CLIENT_H

/**
 * @brief Start MQTT client
 */
void mqtt_app_start(void);

/**
 * @brief Publish sensor data
 * @param sensor Sensor name
 * @param value Sensor value
 */
void mqtt_publish_sensor_data(const char *sensor, float value);

/**
 * @brief Publish FPGA computation result
 * @param data Result data
 * @param len Data length
 */
void mqtt_publish_fpga_result(const uint8_t *data, size_t len);

/**
 * @brief Check if MQTT is connected
 * @return true if connected
 */
bool mqtt_is_connected(void);

#endif // MQTT_CLIENT_H

