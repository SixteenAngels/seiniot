#include "fpga_spi.h"
#include "driver/spi_master.h"
#include "esp_heap_caps.h"
#include "esp_log.h"
#include <string.h>
#include <stdlib.h>

static const char *TAG = "fpga_spi";
static spi_device_handle_t spi_handle = NULL;

esp_err_t fpga_spi_init(void)
{
    esp_err_t ret;

    // Configure SPI bus
    spi_bus_config_t bus_cfg = {
        .mosi_io_num = PIN_MOSI,
        .miso_io_num = PIN_MISO,
        .sclk_io_num = PIN_CLK,
        .quadwp_io_num = -1,
        .quadhd_io_num = -1,
        .max_transfer_sz = 1024,
    };

    ret = spi_bus_initialize(SPI2_HOST, &bus_cfg, FPGA_SPI_DMA_CHANNEL);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to initialize SPI bus: %s", esp_err_to_name(ret));
        return ret;
    }

    // Configure SPI device
    spi_device_interface_config_t dev_cfg = {
        .clock_speed_hz = FPGA_SPI_CLOCK_SPEED_HZ,
        .mode = FPGA_SPI_MODE,
        .spics_io_num = PIN_CS,
        .queue_size = 1,
        .flags = 0,
        .pre_cb = NULL,
    };

    ret = spi_bus_add_device(SPI2_HOST, &dev_cfg, &spi_handle);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to add SPI device: %s", esp_err_to_name(ret));
        spi_bus_free(SPI2_HOST);
        return ret;
    }

    ESP_LOGI(TAG, "FPGA SPI initialized (10 MHz)");
    return ESP_OK;
}

esp_err_t fpga_spi_txrx_dma(const uint8_t *txbuf, size_t txlen,
                             uint8_t *rxbuf, size_t rxlen)
{
    if (spi_handle == NULL) {
        ESP_LOGE(TAG, "SPI not initialized");
        return ESP_ERR_INVALID_STATE;
    }

    // Allocate DMA-capable buffers if needed
    uint8_t *tx_dma = NULL;
    uint8_t *rx_dma = NULL;
    bool tx_allocated = false;
    bool rx_allocated = false;

    // Check if txbuf is DMA-capable
    if (txbuf != NULL && txlen > 0) {
        if (!esp_ptr_dma_capable((void*)txbuf)) {
            tx_dma = (uint8_t*)heap_caps_malloc(txlen, MALLOC_CAP_DMA);
            if (tx_dma == NULL) {
                ESP_LOGE(TAG, "Failed to allocate DMA buffer for TX");
                return ESP_ERR_NO_MEM;
            }
            memcpy(tx_dma, txbuf, txlen);
            tx_allocated = true;
        } else {
            tx_dma = (uint8_t*)txbuf;
        }
    }

    // Check if rxbuf is DMA-capable
    if (rxbuf != NULL && rxlen > 0) {
        if (!esp_ptr_dma_capable((void*)rxbuf)) {
            rx_dma = (uint8_t*)heap_caps_malloc(rxlen, MALLOC_CAP_DMA);
            if (rx_dma == NULL) {
                ESP_LOGE(TAG, "Failed to allocate DMA buffer for RX");
                if (tx_allocated) free(tx_dma);
                return ESP_ERR_NO_MEM;
            }
            rx_allocated = true;
        } else {
            rx_dma = rxbuf;
        }
    }

    // Prepare transaction
    spi_transaction_t trans = {
        .length = (txlen > rxlen) ? txlen * 8 : rxlen * 8,
        .tx_buffer = tx_dma,
        .rx_buffer = rx_dma,
    };

    esp_err_t ret = spi_device_transmit(spi_handle, &trans);

    // Copy back if we allocated RX buffer
    if (rx_allocated && rxbuf != NULL) {
        memcpy((void*)rxbuf, rx_dma, rxlen);
        free(rx_dma);
    }

    // Free TX buffer if allocated
    if (tx_allocated) {
        free(tx_dma);
    }

    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "SPI transaction failed: %s", esp_err_to_name(ret));
    }

    return ret;
}

void fpga_spi_deinit(void)
{
    if (spi_handle != NULL) {
        spi_bus_remove_device(spi_handle);
        spi_bus_free(SPI2_HOST);
        spi_handle = NULL;
        ESP_LOGI(TAG, "FPGA SPI deinitialized");
    }
}

