// =============================================================================
// FILE: fpga_interface.c
// Unified interface layer supporting both SPI and parallel
// =============================================================================
#include "fpga_interface.h"
#include "fpga_spi.h"
#include "fpga_parallel.h"
#include "esp_log.h"

static const char *TAG = "FPGA_INTERFACE";

static fpga_interface_t s_active_interface = FPGA_INTERFACE_SPI;
static bool s_spi_enabled = false;
static bool s_parallel_enabled = false;

esp_err_t fpga_interface_init(fpga_config_t *config)
{
    ESP_LOGI(TAG, "Initializing FPGA interfaces");
    
    if (!config) {
        ESP_LOGE(TAG, "NULL config provided");
        return ESP_ERR_INVALID_ARG;
    }
    
    esp_err_t ret = ESP_OK;
    
    // Initialize SPI if enabled
    if (config->enable_spi) {
        ret = fpga_spi_init();
        if (ret == ESP_OK) {
            s_spi_enabled = true;
            ESP_LOGI(TAG, "✓ SPI interface initialized");
        } else {
            ESP_LOGE(TAG, "✗ SPI initialization failed");
            return ret;
        }
    }
    
    // Initialize parallel bus if enabled
    if (config->enable_parallel) {
        ret = fpga_parallel_init();
        if (ret == ESP_OK) {
            s_parallel_enabled = true;
            ESP_LOGI(TAG, "✓ Parallel interface initialized");
        } else {
            ESP_LOGE(TAG, "✗ Parallel initialization failed");
            return ret;
        }
    }
    
    // Set default active interface
    s_active_interface = config->interface;
    
    ESP_LOGI(TAG, "Active interface: %s", 
             s_active_interface == FPGA_INTERFACE_SPI ? "SPI" : "PARALLEL");
    
    return ESP_OK;
}

esp_err_t fpga_set_interface(fpga_interface_t interface)
{
    if (interface == FPGA_INTERFACE_SPI && !s_spi_enabled) {
        ESP_LOGE(TAG, "SPI interface not enabled");
        return ESP_ERR_INVALID_STATE;
    }
    
    if (interface == FPGA_INTERFACE_PARALLEL && !s_parallel_enabled) {
        ESP_LOGE(TAG, "Parallel interface not enabled");
        return ESP_ERR_INVALID_STATE;
    }
    
    s_active_interface = interface;
    ESP_LOGI(TAG, "Switched to %s interface", 
             interface == FPGA_INTERFACE_SPI ? "SPI" : "PARALLEL");
    
    return ESP_OK;
}

fpga_interface_t fpga_get_interface(void)
{
    return s_active_interface;
}

esp_err_t fpga_transfer(const uint8_t *txbuf, size_t txlen, 
                        uint8_t *rxbuf, size_t rxlen)
{
    if (s_active_interface == FPGA_INTERFACE_SPI) {
        if (!s_spi_enabled) {
            ESP_LOGE(TAG, "SPI not enabled");
            return ESP_ERR_INVALID_STATE;
        }
        return fpga_spi_txrx_dma(txbuf, txlen, rxbuf, rxlen);
    } else {
        if (!s_parallel_enabled) {
            ESP_LOGE(TAG, "Parallel bus not enabled");
            return ESP_ERR_INVALID_STATE;
        }
        
        // For parallel, we need to write then read
        esp_err_t ret = ESP_OK;
        
        if (txbuf && txlen > 0) {
            ret = fpga_parallel_write_burst(0x00, txbuf, txlen);
            if (ret != ESP_OK) return ret;
        }
        
        if (rxbuf && rxlen > 0) {
            ret = fpga_parallel_read_burst(0x00, rxbuf, rxlen);
        }
        
        return ret;
    }
}

