// =============================================================================
// FILE: fpga_config.h
// FPGA configuration and register definitions
// =============================================================================
#pragma once

#include <stdint.h>
#include <stddef.h>
#include "esp_err.h"

// FPGA Register Map (for parallel interface)
#define FPGA_REG_STATUS           0x00  // Status register
#define FPGA_REG_CONTROL          0x01  // Control register
#define FPGA_REG_CMD              0x02  // Command register
#define FPGA_REG_DATA_LEN         0x03  // Data length
#define FPGA_REG_DATA_FIFO        0x10  // Data FIFO (burst access)
#define FPGA_REG_RESULT_LEN       0x20  // Result length
#define FPGA_REG_RESULT_FIFO      0x21  // Result FIFO (burst access)

// Control bits
#define FPGA_CTRL_RESET           (1 << 0)
#define FPGA_CTRL_START           (1 << 1)
#define FPGA_CTRL_IRQ_EN          (1 << 2)

// Status bits (parallel interface register)
#define FPGA_REG_STATUS_READY     (1 << 0)
#define FPGA_REG_STATUS_BUSY      (1 << 1)
#define FPGA_REG_STATUS_ERROR     (1 << 2)
#define FPGA_REG_STATUS_IRQ       (1 << 3)

// FPGA configuration functions
esp_err_t fpga_config_init(void);
esp_err_t fpga_config_reset(void);
esp_err_t fpga_config_get_status(uint8_t *status);
esp_err_t fpga_config_send_command(uint8_t cmd, const uint8_t *data, size_t len);
esp_err_t fpga_config_read_result(uint8_t *data, size_t *len);

