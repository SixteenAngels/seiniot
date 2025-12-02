#ifndef FPGA_SERVICE_H
#define FPGA_SERVICE_H

// FreeRTOS headers - must include FreeRTOS.h before semphr.h and before any other headers
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"

#include "esp_err.h"
#include "fpga_interface.h"
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

// Service Configuration
#define FPGA_SERVICE_QUEUE_SIZE    10
#define FPGA_SERVICE_MAX_RETRIES   3
#define FPGA_SERVICE_BUSY_DELAY_MS 10
#define FPGA_SERVICE_TASK_STACK    4096
#define FPGA_SERVICE_TASK_PRIORITY 5

// Dual interface service configuration
typedef struct {
    bool enable_spi;
    bool enable_parallel;
    fpga_interface_t default_interface;
} fpga_service_config_t;

// Request Types
typedef enum {
    FPGA_REQ_HANDSHAKE,
    FPGA_REQ_PING,
    FPGA_REQ_STATUS,
    FPGA_REQ_FIR,
    FPGA_REQ_FFT,
    FPGA_REQ_LOAD_WEIGHTS,
    FPGA_REQ_READ_RESULT,
} fpga_req_type_t;

// Request Structure
typedef struct {
    fpga_req_type_t type;
    uint8_t *payload;
    size_t payload_len;
    uint8_t **resp;
    uint16_t *resp_len;  // Changed from size_t* to match function signatures
    SemaphoreHandle_t sem;
    esp_err_t result;
} fpga_request_t;

/**
 * @brief Start FPGA service (worker task) - legacy SPI-only
 */
void fpga_service_start(void);

/**
 * @brief Start FPGA service with dual interface support
 * @param config Service configuration
 */
void fpga_service_start_dual(fpga_service_config_t *config);

/**
 * @brief Switch active interface
 * @param interface Interface to switch to
 * @return ESP_OK on success
 */
esp_err_t fpga_switch_interface(fpga_interface_t interface);

/**
 * @brief Get current active interface
 * @return Current interface
 */
fpga_interface_t fpga_current_interface(void);

/**
 * @brief Perform handshake with FPGA
 * @return ESP_OK on success
 */
esp_err_t fpga_handshake(void);

/**
 * @brief Check if FPGA is authenticated
 * @return true if authenticated
 */
bool fpga_is_authenticated(void);

/**
 * @brief Ping FPGA
 * @return ESP_OK on success
 */
esp_err_t fpga_ping(void);

/**
 * @brief Read FPGA status
 * @param status_out Output status byte
 * @return ESP_OK on success
 */
esp_err_t fpga_status_read(uint8_t *status_out);

/**
 * @brief Run FIR filter on FPGA
 * @param data Input data
 * @param len Data length
 * @param resp Response buffer (allocated, caller must free)
 * @param resp_len Response length
 * @return ESP_OK on success
 */
esp_err_t fpga_fir_run(const uint8_t *data, uint16_t len,
                       uint8_t **resp, uint16_t *resp_len);

/**
 * @brief Run FFT on FPGA
 * @param data Input data
 * @param len Data length
 * @param resp Response buffer (allocated, caller must free)
 * @param resp_len Response length
 * @return ESP_OK on success
 */
esp_err_t fpga_fft_run(const uint8_t *data, uint16_t len,
                      uint8_t **resp, uint16_t *resp_len);

/**
 * @brief Load neural network weights
 * @param chunk Weight chunk data
 * @param len Chunk length
 * @param fragment Fragment number (0xFFFF for final)
 * @return ESP_OK on success
 */
esp_err_t fpga_load_weights(const uint8_t *chunk, uint16_t len, uint16_t fragment);

/**
 * @brief Read computation result from FPGA
 * @param resp Response buffer (allocated, caller must free)
 * @param resp_len Response length
 * @return ESP_OK on success
 */
esp_err_t fpga_read_result(uint8_t **resp, uint16_t *resp_len);

#endif // FPGA_SERVICE_H

