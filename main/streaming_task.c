#include "streaming_task.h"
#include "fpga_service.h"
#include "web_server.h"
#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include <string.h>
#include <stdlib.h>
#include <stdbool.h>
#include <stdint.h>
#include <math.h>

static const char *TAG = "streaming_task";

#define STREAMING_TASK_STACK    4096
#define STREAMING_TASK_PRIORITY 3
#define STREAMING_PERIOD_MS     100  // 10 Hz
#define SIGNAL_SAMPLES          128

static TaskHandle_t streaming_task_handle = NULL;
static bool streaming_active = false;

static void generate_signal(uint8_t *output, size_t len, uint32_t tick)
{
    // Composite signal: fundamental + harmonics + noise
    float fundamental_freq = 1000.0f + 500.0f * sin(tick * 0.01f);  // Frequency sweep
    float sample_rate = 8000.0f;

    for (size_t i = 0; i < len; i++) {
        float t = (float)i / sample_rate;
        float value = 0;

        // Fundamental
        value += sin(2.0f * M_PI * fundamental_freq * t);

        // Second harmonic
        value += 0.3f * sin(2.0f * M_PI * fundamental_freq * 2.0f * t);

        // Third harmonic
        value += 0.2f * sin(2.0f * M_PI * fundamental_freq * 3.0f * t);

        // Noise
        value += 0.1f * ((float)rand() / RAND_MAX - 0.5f);

        // Normalize to 0-255
        output[i] = (uint8_t)((value + 1.0f) * 127.5f);
    }
}

// Find peak frequency bin (for future use)
__attribute__((unused)) static int find_peak_bin(const uint8_t *fft_data, size_t len)
{
    int peak_idx = 0;
    uint8_t peak_val = 0;

    for (size_t i = 0; i < len; i++) {
        if (fft_data[i] > peak_val) {
            peak_val = fft_data[i];
            peak_idx = i;
        }
    }

    return peak_idx;
}

static void streaming_worker_task(void *pvParameters)
{
    uint32_t tick = 0;
    uint8_t *signal = (uint8_t*)malloc(SIGNAL_SAMPLES);
    if (signal == NULL) {
        ESP_LOGE(TAG, "Failed to allocate signal buffer");
        vTaskDelete(NULL);
        return;
    }

    ESP_LOGI(TAG, "Streaming task started");

    while (streaming_active) {
        // Generate test signal
        generate_signal(signal, SIGNAL_SAMPLES, tick++);

        // Send to FPGA for FFT
        uint8_t *fft_result = NULL;
        uint16_t fft_len = 0;
        esp_err_t ret = fpga_fft_run(signal, SIGNAL_SAMPLES, &fft_result, &fft_len);

        if (ret == ESP_OK && fft_result != NULL) {
            // Find peak frequency bin (for future use)
            // int peak_bin = find_peak_bin(fft_result, fft_len);

            // Broadcast via WebSocket
            websocket_broadcast_data("fft", fft_result, fft_len);

            // Also broadcast with peak info
            // (In a real implementation, you'd include peak_bin in the JSON)

            free(fft_result);
        } else {
            ESP_LOGW(TAG, "FFT failed: %s", esp_err_to_name(ret));
        }

        vTaskDelay(pdMS_TO_TICKS(STREAMING_PERIOD_MS));
    }

    free(signal);
    streaming_task_handle = NULL;
    ESP_LOGI(TAG, "Streaming task stopped");
    vTaskDelete(NULL);
}

void streaming_task_start(void)
{
    if (streaming_active) {
        return;
    }

    streaming_active = true;
    xTaskCreatePinnedToCore(streaming_worker_task, "stream_worker",
                           STREAMING_TASK_STACK, NULL,
                           STREAMING_TASK_PRIORITY, &streaming_task_handle, 1);
    ESP_LOGI(TAG, "Streaming task started");
}

void streaming_task_stop(void)
{
    streaming_active = false;
    // Task will clean up and delete itself
    ESP_LOGI(TAG, "Streaming task stop requested");
}

bool streaming_task_is_active(void)
{
    return streaming_active;
}

