// =============================================================================
// FILE: fpga_parallel.h
// 8-bit parallel bus driver with address lines
// =============================================================================
#pragma once

#include <stdint.h>
#include <stddef.h>
#include "esp_err.h"

// Parallel bus configuration
#define PARALLEL_DATA_GPIO_BASE  16  // D0-D7: GPIO 16-23
#define PARALLEL_WR_EN_GPIO      10  // Write enable
#define PARALLEL_RD_EN_GPIO      11  // Read enable
#define PARALLEL_READY_GPIO      12  // FPGA ready signal
#define PARALLEL_IRQ_GPIO        13  // FPGA interrupt

// Address lines for register access
#define PARALLEL_ADDR_GPIO_BASE  4   // A0-A7: GPIO 4-11 (8-bit addressing)
#define PARALLEL_MAX_TRANSFER    520

esp_err_t fpga_parallel_init(void);

esp_err_t fpga_parallel_write_register(uint8_t addr, uint8_t data);
esp_err_t fpga_parallel_read_register(uint8_t addr, uint8_t *data);

esp_err_t fpga_parallel_write_burst(uint8_t start_addr, const uint8_t *data, size_t len);
esp_err_t fpga_parallel_read_burst(uint8_t start_addr, uint8_t *data, size_t len);

esp_err_t fpga_parallel_wait_ready(uint32_t timeout_ms);

