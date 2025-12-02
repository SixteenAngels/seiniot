// =============================================================================
// FILE: fpga_interface.h
// Dual interface support: SPI + 8-bit parallel bus
// =============================================================================
#pragma once

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include "esp_err.h"

// Interface selection
typedef enum {
    FPGA_INTERFACE_SPI,
    FPGA_INTERFACE_PARALLEL
} fpga_interface_t;

// Configuration structure
typedef struct {
    fpga_interface_t interface;
    bool enable_spi;
    bool enable_parallel;
} fpga_config_t;

// Initialize both interfaces
esp_err_t fpga_interface_init(fpga_config_t *config);

// Select active interface
esp_err_t fpga_set_interface(fpga_interface_t interface);
fpga_interface_t fpga_get_interface(void);

// Generic transfer (auto-routes to active interface)
esp_err_t fpga_transfer(const uint8_t *txbuf, size_t txlen, 
                        uint8_t *rxbuf, size_t rxlen);

