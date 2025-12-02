// =============================================================================
// FILE: fpga_config.c
// FPGA configuration implementation (parallel interface)
// =============================================================================
#include "fpga_config.h"
#include "fpga_parallel.h"
#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include <string.h>

static const char *TAG = "FPGA_CONFIG";

esp_err_t fpga_config_init(void)
{
    ESP_LOGI(TAG, "Initializing FPGA configuration");
    
    // Reset FPGA
    esp_err_t ret = fpga_config_reset();
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to reset FPGA");
        return ret;
    }
    
    // Wait for ready
    vTaskDelay(pdMS_TO_TICKS(100));
    
    uint8_t status;
    ret = fpga_config_get_status(&status);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to read status");
        return ret;
    }
    
    if (!(status & FPGA_REG_STATUS_READY)) {
        ESP_LOGE(TAG, "FPGA not ready after reset");
        return ESP_ERR_INVALID_STATE;
    }
    
    ESP_LOGI(TAG, "FPGA configuration complete (status: 0x%02X)", status);
    return ESP_OK;
}

esp_err_t fpga_config_reset(void)
{
    ESP_LOGI(TAG, "Resetting FPGA");
    
    // Set reset bit
    esp_err_t ret = fpga_parallel_write_register(FPGA_REG_CONTROL, FPGA_CTRL_RESET);
    if (ret != ESP_OK) return ret;
    
    vTaskDelay(pdMS_TO_TICKS(10));
    
    // Clear reset bit
    ret = fpga_parallel_write_register(FPGA_REG_CONTROL, 0x00);
    if (ret != ESP_OK) return ret;
    
    return ESP_OK;
}

esp_err_t fpga_config_get_status(uint8_t *status)
{
    if (!status) return ESP_ERR_INVALID_ARG;
    
    return fpga_parallel_read_register(FPGA_REG_STATUS, status);
}

esp_err_t fpga_config_send_command(uint8_t cmd, const uint8_t *data, size_t len)
{
    ESP_LOGI(TAG, "Sending command: 0x%02X (len=%d)", cmd, len);
    
    // Check if FPGA is ready
    uint8_t status;
    esp_err_t ret = fpga_config_get_status(&status);
    if (ret != ESP_OK) return ret;
    
    if (status & FPGA_REG_STATUS_BUSY) {
        ESP_LOGW(TAG, "FPGA busy, waiting...");
        vTaskDelay(pdMS_TO_TICKS(10));
        
        ret = fpga_config_get_status(&status);
        if (ret != ESP_OK || (status & FPGA_REG_STATUS_BUSY)) {
            ESP_LOGE(TAG, "FPGA still busy");
            return ESP_ERR_TIMEOUT;
        }
    }
    
    // Write command
    ret = fpga_parallel_write_register(FPGA_REG_CMD, cmd);
    if (ret != ESP_OK) return ret;
    
    // Write data length
    ret = fpga_parallel_write_register(FPGA_REG_DATA_LEN, len & 0xFF);
    if (ret != ESP_OK) return ret;
    
    // Write data if present
    if (data && len > 0) {
        ret = fpga_parallel_write_burst(FPGA_REG_DATA_FIFO, data, len);
        if (ret != ESP_OK) return ret;
    }
    
    // Start execution
    ret = fpga_parallel_write_register(FPGA_REG_CONTROL, FPGA_CTRL_START);
    if (ret != ESP_OK) return ret;
    
    return ESP_OK;
}

esp_err_t fpga_config_read_result(uint8_t *data, size_t *len)
{
    if (!data || !len) return ESP_ERR_INVALID_ARG;
    
    // Wait for completion
    for (int retry = 0; retry < 100; retry++) {
        uint8_t status;
        esp_err_t ret = fpga_config_get_status(&status);
        if (ret != ESP_OK) return ret;
        
        if (!(status & FPGA_REG_STATUS_BUSY)) {
            // Check for errors
            if (status & FPGA_REG_STATUS_ERROR) {
                ESP_LOGE(TAG, "FPGA reported error");
                return ESP_ERR_INVALID_RESPONSE;
            }
            break;
        }
        
        vTaskDelay(pdMS_TO_TICKS(10));
    }
    
    // Read result length
    uint8_t result_len;
    esp_err_t ret = fpga_parallel_read_register(FPGA_REG_RESULT_LEN, &result_len);
    if (ret != ESP_OK) return ret;
    
    *len = result_len;
    
    if (result_len == 0) {
        return ESP_OK;
    }
    
    // Read result data
    ret = fpga_parallel_read_burst(FPGA_REG_RESULT_FIFO, data, result_len);
    if (ret != ESP_OK) return ret;
    
    ESP_LOGI(TAG, "Read result: %d bytes", result_len);
    
    return ESP_OK;
}

