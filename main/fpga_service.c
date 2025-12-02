#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "freertos/queue.h"
#include "freertos/semphr.h"
#include "fpga_service.h"
#include "fpga_spi.h"
#include "fpga_proto.h"
#include "fpga_interface.h"
#include "fpga_config.h"
#include "security.h"
#include "esp_log.h"
#include <string.h>
#include <stdbool.h>
#include <stdlib.h>
#include "esp_heap_caps.h"

static const char *TAG = "fpga_service";

static QueueHandle_t request_queue = NULL;
static SemaphoreHandle_t spi_mutex = NULL;
static bool authenticated = false;
static TaskHandle_t worker_task_handle = NULL;
static bool dual_interface_enabled = false;

static esp_err_t fpga_send_command(uint8_t cmd, const uint8_t *payload, size_t payload_len,
                                    uint8_t **resp_out, uint16_t *resp_len_out)
{
    if (spi_mutex == NULL) {
        return ESP_ERR_INVALID_STATE;
    }

    if (xSemaphoreTake(spi_mutex, pdMS_TO_TICKS(1000)) != pdTRUE) {
        ESP_LOGE(TAG, "Failed to take SPI mutex");
        return ESP_ERR_TIMEOUT;
    }

    esp_err_t ret = ESP_OK;

    // Build frame
    uint8_t *tx_frame = (uint8_t*)heap_caps_malloc(FPGA_FRAME_MAX_SIZE, MALLOC_CAP_DMA);
    if (tx_frame == NULL) {
        xSemaphoreGive(spi_mutex);
        return ESP_ERR_NO_MEM;
    }

    size_t tx_len = fpga_frame_build(cmd, payload, payload_len, tx_frame);

    // Allocate RX buffer
    uint8_t *rx_frame = (uint8_t*)heap_caps_malloc(FPGA_FRAME_MAX_SIZE, MALLOC_CAP_DMA);
    if (rx_frame == NULL) {
        free(tx_frame);
        xSemaphoreGive(spi_mutex);
        return ESP_ERR_NO_MEM;
    }

    // Perform SPI transaction
    ret = fpga_spi_txrx_dma(tx_frame, tx_len, rx_frame, FPGA_FRAME_MAX_SIZE);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "SPI transaction failed");
        free(tx_frame);
        free(rx_frame);
        xSemaphoreGive(spi_mutex);
        return ret;
    }

    // Verify CRC
    if (!fpga_frame_verify_crc(rx_frame, FPGA_FRAME_MAX_SIZE)) {
        ESP_LOGE(TAG, "Invalid CRC in response");
        free(tx_frame);
        free(rx_frame);
        xSemaphoreGive(spi_mutex);
        return ESP_ERR_INVALID_CRC;
    }

    // Extract payload
    uint16_t resp_payload_len = 0;
    uint8_t *resp_payload = (uint8_t*)malloc(FPGA_PAYLOAD_MAX_SIZE);
    if (resp_payload == NULL) {
        free(tx_frame);
        free(rx_frame);
        xSemaphoreGive(spi_mutex);
        return ESP_ERR_NO_MEM;
    }

    if (!fpga_frame_extract_payload(rx_frame, FPGA_FRAME_MAX_SIZE, resp_payload, &resp_payload_len)) {
        free(resp_payload);
        free(tx_frame);
        free(rx_frame);
        xSemaphoreGive(spi_mutex);
        return ESP_ERR_INVALID_RESPONSE;
    }

    // Check status
    uint8_t status = fpga_frame_get_status(rx_frame);
    if (status == FPGA_STATUS_BUSY) {
        free(resp_payload);
        free(tx_frame);
        free(rx_frame);
        xSemaphoreGive(spi_mutex);
        return ESP_ERR_INVALID_STATE;
    }

    if (status != FPGA_STATUS_OK) {
        ESP_LOGW(TAG, "FPGA returned error status: 0x%02X", status);
    }

    // Return response (skip status byte)
    if (resp_payload_len > 1) {
        *resp_out = (uint8_t*)malloc(resp_payload_len - 1);
        if (*resp_out != NULL) {
            memcpy(*resp_out, &resp_payload[1], resp_payload_len - 1);
            *resp_len_out = resp_payload_len - 1;
        } else {
            ret = ESP_ERR_NO_MEM;
        }
    } else {
        *resp_out = NULL;
        *resp_len_out = 0;
    }

    free(resp_payload);
    free(tx_frame);
    free(rx_frame);
    xSemaphoreGive(spi_mutex);

    return (status == FPGA_STATUS_OK) ? ESP_OK : ESP_FAIL;
}

static void fpga_worker_task(void *pvParameters)
{
    fpga_request_t req;

    ESP_LOGI(TAG, "FPGA worker task started");

    while (1) {
        if (xQueueReceive(request_queue, &req, portMAX_DELAY) == pdTRUE) {
            esp_err_t ret = ESP_FAIL;
            int retries = 0;

            while (retries < FPGA_SERVICE_MAX_RETRIES) {
                switch (req.type) {
                    case FPGA_REQ_HANDSHAKE: {
                        uint8_t challenge[32];
                        if (security_get_random(challenge, 32) != ESP_OK) {
                            ret = ESP_FAIL;
                            break;
                        }

                        // Build handshake payload: magic(4) + version(1) + challenge(32)
                        uint8_t handshake_payload[37];
                        handshake_payload[0] = (HANDSHAKE_MAGIC >> 24) & 0xFF;
                        handshake_payload[1] = (HANDSHAKE_MAGIC >> 16) & 0xFF;
                        handshake_payload[2] = (HANDSHAKE_MAGIC >> 8) & 0xFF;
                        handshake_payload[3] = HANDSHAKE_MAGIC & 0xFF;
                        handshake_payload[4] = HANDSHAKE_VERSION;
                        memcpy(&handshake_payload[5], challenge, 32);

                        uint8_t *resp = NULL;
                        uint16_t resp_len = 0;
                        ret = fpga_send_command(CMD_HANDSHAKE, handshake_payload, 37, &resp, &resp_len);

                        if (ret == ESP_OK && resp_len >= 32) {
                            // Verify HMAC
                            uint8_t expected_hmac[32];
                            if (security_compute_hmac(challenge, 32, expected_hmac) == ESP_OK) {
                                if (memcmp(resp, expected_hmac, 32) == 0) {
                                    authenticated = true;
                                    ESP_LOGI(TAG, "FPGA handshake successful");
                                } else {
                                    ESP_LOGE(TAG, "HMAC verification failed");
                                    ret = ESP_ERR_INVALID_RESPONSE;
                                }
                            }
                        }

                        if (resp) free(resp);
                        break;
                    }

                    case FPGA_REQ_PING:
                        ret = fpga_send_command(CMD_PING, NULL, 0, NULL, NULL);
                        break;

                    case FPGA_REQ_STATUS: {
                        uint8_t *resp = NULL;
                        uint16_t resp_len = 0;
                        ret = fpga_send_command(CMD_STATUS_READ, NULL, 0, &resp, &resp_len);
                        if (ret == ESP_OK && resp != NULL && resp_len > 0 && req.payload != NULL) {
                            *req.payload = resp[0];
                        }
                        if (resp) free(resp);
                        break;
                    }

                    case FPGA_REQ_FIR:
                        ret = fpga_send_command(CMD_FIR_RUN, req.payload, req.payload_len,
                                                req.resp, req.resp_len);
                        break;

                    case FPGA_REQ_FFT:
                        ret = fpga_send_command(CMD_FFT_RUN, req.payload, req.payload_len,
                                                req.resp, req.resp_len);
                        break;

                    case FPGA_REQ_LOAD_WEIGHTS: {
                        // Payload: fragment(2) + data
                        uint8_t *weight_payload = (uint8_t*)malloc(req.payload_len + 2);
                        if (weight_payload) {
                            weight_payload[0] = (req.payload_len >> 8) & 0xFF;  // fragment high
                            weight_payload[1] = req.payload_len & 0xFF;          // fragment low
                            memcpy(&weight_payload[2], req.payload, req.payload_len);
                            ret = fpga_send_command(CMD_LOAD_WEIGHTS, weight_payload, req.payload_len + 2, NULL, NULL);
                            free(weight_payload);
                        }
                        break;
                    }

                    case FPGA_REQ_READ_RESULT:
                        ret = fpga_send_command(CMD_READ_RESULT, NULL, 0, req.resp, req.resp_len);
                        break;

                    default:
                        ret = ESP_ERR_NOT_SUPPORTED;
                        break;
                }

                if (ret == ESP_OK || ret != ESP_ERR_INVALID_STATE) {
                    break;  // Success or non-retryable error
                }

                // BUSY - retry after delay
                retries++;
                vTaskDelay(pdMS_TO_TICKS(FPGA_SERVICE_BUSY_DELAY_MS));
            }

            req.result = ret;
            if (req.sem != NULL) {
                xSemaphoreGive(req.sem);
            }
        }
    }
}

void fpga_service_start(void)
{
    if (request_queue != NULL) {
        return;  // Already started
    }

    // Legacy: Initialize SPI only
    fpga_spi_init();

    request_queue = xQueueCreate(FPGA_SERVICE_QUEUE_SIZE, sizeof(fpga_request_t));
    spi_mutex = xSemaphoreCreateMutex();

    xTaskCreatePinnedToCore(fpga_worker_task, "fpga_worker", FPGA_SERVICE_TASK_STACK,
                            NULL, FPGA_SERVICE_TASK_PRIORITY, &worker_task_handle, 1);

    ESP_LOGI(TAG, "FPGA service started (SPI-only mode)");
}

void fpga_service_start_dual(fpga_service_config_t *config)
{
    if (request_queue != NULL) {
        return;  // Already started
    }

    if (!config) {
        ESP_LOGE(TAG, "NULL config provided");
        return;
    }

    // Initialize dual interface
    fpga_config_t if_config = {
        .interface = config->default_interface,
        .enable_spi = config->enable_spi,
        .enable_parallel = config->enable_parallel,
    };

    esp_err_t ret = fpga_interface_init(&if_config);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to initialize dual interface");
        return;
    }

    // Initialize FPGA configuration (parallel interface)
    if (config->enable_parallel) {
        fpga_config_init();
    }

    dual_interface_enabled = true;

    request_queue = xQueueCreate(FPGA_SERVICE_QUEUE_SIZE, sizeof(fpga_request_t));
    spi_mutex = xSemaphoreCreateMutex();

    xTaskCreatePinnedToCore(fpga_worker_task, "fpga_worker", FPGA_SERVICE_TASK_STACK,
                            NULL, FPGA_SERVICE_TASK_PRIORITY, &worker_task_handle, 1);

    ESP_LOGI(TAG, "FPGA service started (dual interface mode)");
    ESP_LOGI(TAG, "  SPI: %s", config->enable_spi ? "enabled" : "disabled");
    ESP_LOGI(TAG, "  Parallel: %s", config->enable_parallel ? "enabled" : "disabled");
    ESP_LOGI(TAG, "  Default: %s", config->default_interface == FPGA_INTERFACE_SPI ? "SPI" : "PARALLEL");
}

esp_err_t fpga_switch_interface(fpga_interface_t interface)
{
    if (!dual_interface_enabled) {
        ESP_LOGW(TAG, "Dual interface not enabled, using SPI");
        return ESP_ERR_INVALID_STATE;
    }

    return fpga_set_interface(interface);
}

fpga_interface_t fpga_current_interface(void)
{
    if (!dual_interface_enabled) {
        return FPGA_INTERFACE_SPI;  // Default to SPI for legacy mode
    }

    return fpga_get_interface();
}

esp_err_t fpga_handshake(void)
{
    if (request_queue == NULL) {
        ESP_LOGW(TAG, "FPGA service not initialized, skipping handshake");
        return ESP_ERR_INVALID_STATE;
    }

    fpga_request_t req = {
        .type = FPGA_REQ_HANDSHAKE,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

bool fpga_is_authenticated(void)
{
    return authenticated;
}

esp_err_t fpga_ping(void)
{
    fpga_request_t req = {
        .type = FPGA_REQ_PING,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

esp_err_t fpga_status_read(uint8_t *status_out)
{
    if (request_queue == NULL) {
        ESP_LOGW(TAG, "FPGA service not initialized, skipping status read");
        return ESP_ERR_INVALID_STATE;
    }

    fpga_request_t req = {
        .type = FPGA_REQ_STATUS,
        .payload = status_out,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

esp_err_t fpga_fir_run(const uint8_t *data, uint16_t len,
                       uint8_t **resp, uint16_t *resp_len)
{
    if (request_queue == NULL) {
        ESP_LOGW(TAG, "FPGA service not initialized, skipping FIR");
        return ESP_ERR_INVALID_STATE;
    }

    fpga_request_t req = {
        .type = FPGA_REQ_FIR,
        .payload = (uint8_t*)data,
        .payload_len = len,
        .resp = resp,
        .resp_len = resp_len,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

esp_err_t fpga_fft_run(const uint8_t *data, uint16_t len,
                      uint8_t **resp, uint16_t *resp_len)
{
    if (request_queue == NULL) {
        ESP_LOGW(TAG, "FPGA service not initialized, skipping FFT");
        return ESP_ERR_INVALID_STATE;
    }

    fpga_request_t req = {
        .type = FPGA_REQ_FFT,
        .payload = (uint8_t*)data,
        .resp = resp,
        .payload_len = len,
        .resp_len = resp_len,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

esp_err_t fpga_load_weights(const uint8_t *chunk, uint16_t len, uint16_t fragment)
{
    fpga_request_t req = {
        .type = FPGA_REQ_LOAD_WEIGHTS,
        .payload = (uint8_t*)chunk,
        .payload_len = len,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

esp_err_t fpga_read_result(uint8_t **resp, uint16_t *resp_len)
{
    fpga_request_t req = {
        .type = FPGA_REQ_READ_RESULT,
        .resp = resp,
        .resp_len = resp_len,
        .sem = xSemaphoreCreateBinary(),
    };

    if (xQueueSend(request_queue, &req, pdMS_TO_TICKS(1000)) != pdTRUE) {
        vSemaphoreDelete(req.sem);
        return ESP_ERR_TIMEOUT;
    }

    xSemaphoreTake(req.sem, portMAX_DELAY);
    vSemaphoreDelete(req.sem);

    return req.result;
}

