// =============================================================================
// FILE: fpga_parallel.c
// 8-bit parallel bus implementation
// =============================================================================
#include "fpga_parallel.h"
#include "driver/gpio.h"
#include "esp_log.h"
#include "esp_rom_sys.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include <string.h>

static const char *TAG = "FPGA_PARALLEL";

// GPIO bit masks for parallel operations
static const int data_gpios[8] = {16, 17, 18, 19, 20, 21, 22, 23};
static const int addr_gpios[8] = {4, 5, 6, 7, 8, 9, 10, 11};

esp_err_t fpga_parallel_init(void)
{
    ESP_LOGI(TAG, "Initializing 8-bit parallel bus interface");
    
    // Configure data bus (D0-D7) as bidirectional
    gpio_config_t data_conf = {
        .pin_bit_mask = 0,
        .mode = GPIO_MODE_OUTPUT,
        .pull_up_en = GPIO_PULLUP_DISABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    
    for (int i = 0; i < 8; i++) {
        data_conf.pin_bit_mask |= (1ULL << data_gpios[i]);
    }
    gpio_config(&data_conf);
    
    // Configure address bus (A0-A7) as output
    gpio_config_t addr_conf = {
        .pin_bit_mask = 0,
        .mode = GPIO_MODE_OUTPUT,
        .pull_up_en = GPIO_PULLUP_DISABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    
    for (int i = 0; i < 8; i++) {
        addr_conf.pin_bit_mask |= (1ULL << addr_gpios[i]);
    }
    gpio_config(&addr_conf);
    
    // Configure control signals
    gpio_config_t ctrl_conf = {
        .pin_bit_mask = (1ULL << PARALLEL_WR_EN_GPIO) | (1ULL << PARALLEL_RD_EN_GPIO),
        .mode = GPIO_MODE_OUTPUT,
        .pull_up_en = GPIO_PULLUP_DISABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    gpio_config(&ctrl_conf);
    
    // Configure READY and IRQ as inputs
    gpio_config_t input_conf = {
        .pin_bit_mask = (1ULL << PARALLEL_READY_GPIO) | (1ULL << PARALLEL_IRQ_GPIO),
        .mode = GPIO_MODE_INPUT,
        .pull_up_en = GPIO_PULLUP_ENABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    gpio_config(&input_conf);
    
    // Initialize control signals (active low)
    gpio_set_level(PARALLEL_WR_EN_GPIO, 1);
    gpio_set_level(PARALLEL_RD_EN_GPIO, 1);
    
    // Initialize address bus to 0
    for (int i = 0; i < 8; i++) {
        gpio_set_level(addr_gpios[i], 0);
    }
    
    ESP_LOGI(TAG, "Parallel bus initialized successfully");
    ESP_LOGI(TAG, "  Data bus: GPIO %d-%d", data_gpios[0], data_gpios[7]);
    ESP_LOGI(TAG, "  Addr bus: GPIO %d-%d", addr_gpios[0], addr_gpios[7]);
    ESP_LOGI(TAG, "  WR_EN: GPIO %d", PARALLEL_WR_EN_GPIO);
    ESP_LOGI(TAG, "  RD_EN: GPIO %d", PARALLEL_RD_EN_GPIO);
    ESP_LOGI(TAG, "  READY: GPIO %d", PARALLEL_READY_GPIO);
    ESP_LOGI(TAG, "  IRQ: GPIO %d", PARALLEL_IRQ_GPIO);
    
    return ESP_OK;
}

static inline void set_address(uint8_t addr)
{
    for (int i = 0; i < 8; i++) {
        gpio_set_level(addr_gpios[i], (addr >> i) & 0x01);
    }
}

static inline void set_data_output(uint8_t data)
{
    for (int i = 0; i < 8; i++) {
        gpio_set_level(data_gpios[i], (data >> i) & 0x01);
    }
}

static inline uint8_t get_data_input(void)
{
    uint8_t data = 0;
    for (int i = 0; i < 8; i++) {
        if (gpio_get_level(data_gpios[i])) {
            data |= (1 << i);
        }
    }
    return data;
}

static inline void set_data_direction(bool output)
{
    gpio_config_t io_conf = {
        .pin_bit_mask = 0,
        .mode = output ? GPIO_MODE_OUTPUT : GPIO_MODE_INPUT,
        .pull_up_en = output ? GPIO_PULLUP_DISABLE : GPIO_PULLUP_ENABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    
    for (int i = 0; i < 8; i++) {
        io_conf.pin_bit_mask |= (1ULL << data_gpios[i]);
    }
    gpio_config(&io_conf);
}

esp_err_t fpga_parallel_wait_ready(uint32_t timeout_ms)
{
    uint32_t start = xTaskGetTickCount();
    uint32_t timeout_ticks = pdMS_TO_TICKS(timeout_ms);
    
    while ((xTaskGetTickCount() - start) < timeout_ticks) {
        if (gpio_get_level(PARALLEL_READY_GPIO) == 1) {
            return ESP_OK;
        }
        vTaskDelay(1);
    }
    
    ESP_LOGE(TAG, "Timeout waiting for READY signal");
    return ESP_ERR_TIMEOUT;
}

esp_err_t fpga_parallel_write_register(uint8_t addr, uint8_t data)
{
    // Wait for FPGA ready
    esp_err_t ret = fpga_parallel_wait_ready(100);
    if (ret != ESP_OK) return ret;
    
    // Set address
    set_address(addr);
    
    // Set data direction to output
    set_data_direction(true);
    
    // Put data on bus
    set_data_output(data);
    
    // Small delay for setup time
    esp_rom_delay_us(1);
    
    // Assert WR_EN (active low)
    gpio_set_level(PARALLEL_WR_EN_GPIO, 0);
    
    // Hold time
    esp_rom_delay_us(2);
    
    // Deassert WR_EN
    gpio_set_level(PARALLEL_WR_EN_GPIO, 1);
    
    // Recovery time
    esp_rom_delay_us(1);
    
    ESP_LOGD(TAG, "Write: addr=0x%02X, data=0x%02X", addr, data);
    
    return ESP_OK;
}

esp_err_t fpga_parallel_read_register(uint8_t addr, uint8_t *data)
{
    if (!data) return ESP_ERR_INVALID_ARG;
    
    // Wait for FPGA ready
    esp_err_t ret = fpga_parallel_wait_ready(100);
    if (ret != ESP_OK) return ret;
    
    // Set address
    set_address(addr);
    
    // Set data direction to input
    set_data_direction(false);
    
    // Small delay for setup time
    esp_rom_delay_us(1);
    
    // Assert RD_EN (active low)
    gpio_set_level(PARALLEL_RD_EN_GPIO, 0);
    
    // Access time
    esp_rom_delay_us(2);
    
    // Read data
    *data = get_data_input();
    
    // Deassert RD_EN
    gpio_set_level(PARALLEL_RD_EN_GPIO, 1);
    
    // Recovery time
    esp_rom_delay_us(1);
    
    ESP_LOGD(TAG, "Read: addr=0x%02X, data=0x%02X", addr, *data);
    
    return ESP_OK;
}

esp_err_t fpga_parallel_write_burst(uint8_t start_addr, const uint8_t *data, size_t len)
{
    if (!data || len == 0 || len > 256) return ESP_ERR_INVALID_ARG;
    
    ESP_LOGI(TAG, "Burst write: addr=0x%02X, len=%d", start_addr, len);
    
    for (size_t i = 0; i < len; i++) {
        esp_err_t ret = fpga_parallel_write_register(start_addr + i, data[i]);
        if (ret != ESP_OK) {
            ESP_LOGE(TAG, "Burst write failed at offset %d", i);
            return ret;
        }
    }
    
    return ESP_OK;
}

esp_err_t fpga_parallel_read_burst(uint8_t start_addr, uint8_t *data, size_t len)
{
    if (!data || len == 0 || len > 256) return ESP_ERR_INVALID_ARG;
    
    ESP_LOGI(TAG, "Burst read: addr=0x%02X, len=%d", start_addr, len);
    
    for (size_t i = 0; i < len; i++) {
        esp_err_t ret = fpga_parallel_read_register(start_addr + i, &data[i]);
        if (ret != ESP_OK) {
            ESP_LOGE(TAG, "Burst read failed at offset %d", i);
            return ret;
        }
    }
    
    return ESP_OK;
}

