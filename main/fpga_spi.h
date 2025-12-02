#ifndef FPGA_SPI_H
#define FPGA_SPI_H

#include <stdint.h>
#include <stddef.h>
#include "esp_err.h"

// SPI Pin Configuration
#define PIN_MOSI 35
#define PIN_MISO 37
#define PIN_CLK  36
#define PIN_CS   34

// SPI Settings
#define FPGA_SPI_CLOCK_SPEED_HZ  10000000  // 10 MHz
#define FPGA_SPI_MODE             0
#define FPGA_SPI_DMA_CHANNEL      1

/**
 * @brief Initialize FPGA SPI interface
 * @return ESP_OK on success
 */
esp_err_t fpga_spi_init(void);

/**
 * @brief Perform SPI transaction with DMA
 * @param txbuf Transmit buffer (must be DMA-capable)
 * @param txlen Transmit length
 * @param rxbuf Receive buffer (must be DMA-capable)
 * @param rxlen Receive length
 * @return ESP_OK on success
 */
esp_err_t fpga_spi_txrx_dma(const uint8_t *txbuf, size_t txlen,
                             uint8_t *rxbuf, size_t rxlen);

/**
 * @brief Deinitialize SPI interface
 */
void fpga_spi_deinit(void);

#endif // FPGA_SPI_H

