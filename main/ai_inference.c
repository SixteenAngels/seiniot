#include "ai_inference.h"
#include "fpga_service.h"
#include "esp_log.h"
#include "esp_heap_caps.h"
#include <string.h>
#include <math.h>
#include <stdlib.h>

static const char *TAG = "ai_inference";

#define WEIGHT_CHUNK_SIZE 64

static ai_model_info_t current_model = {0};
static bool initialized = false;

esp_err_t ai_init(void)
{
    if (initialized) {
        return ESP_OK;
    }

    memset(&current_model, 0, sizeof(current_model));
    initialized = true;
    ESP_LOGI(TAG, "AI inference module initialized");
    return ESP_OK;
}

esp_err_t ai_load_model(ai_model_type_t type, const uint8_t *weights, size_t weight_size)
{
    if (weights == NULL || weight_size == 0) {
        return ESP_ERR_INVALID_ARG;
    }

    // Set model info based on type
    current_model.type = type;
    current_model.weight_size = weight_size;
    current_model.loaded = false;

    switch (type) {
        case AI_MODEL_MNIST:
            current_model.input_size = 28 * 28;  // 784
            current_model.output_size = 10;
            break;
        case AI_MODEL_CIFAR10:
            current_model.input_size = 32 * 32 * 3;  // 3072
            current_model.output_size = 10;
            break;
        default:
            current_model.input_size = 0;
            current_model.output_size = 0;
            break;
    }

    ESP_LOGI(TAG, "Loading model type %d, weights: %d bytes", type, weight_size);

    // Load weights in chunks
    size_t chunks = (weight_size + WEIGHT_CHUNK_SIZE - 1) / WEIGHT_CHUNK_SIZE;
    uint16_t fragment = 0;

    for (size_t i = 0; i < chunks; i++) {
        size_t chunk_size = (i == chunks - 1) ? 
                           (weight_size - i * WEIGHT_CHUNK_SIZE) : 
                           WEIGHT_CHUNK_SIZE;
        const uint8_t *chunk = &weights[i * WEIGHT_CHUNK_SIZE];

        esp_err_t ret = fpga_load_weights(chunk, chunk_size, fragment++);
        if (ret != ESP_OK) {
            ESP_LOGE(TAG, "Failed to load weight chunk %d: %s", i, esp_err_to_name(ret));
            return ret;
        }
    }

    // Send final marker
    fpga_load_weights(NULL, 0, 0xFFFF);

    current_model.loaded = true;
    ESP_LOGI(TAG, "Model loaded successfully");
    return ESP_OK;
}

static void softmax(float *output, size_t len)
{
    float max_val = output[0];
    for (size_t i = 1; i < len; i++) {
        if (output[i] > max_val) {
            max_val = output[i];
        }
    }

    float sum = 0.0f;
    for (size_t i = 0; i < len; i++) {
        output[i] = expf(output[i] - max_val);
        sum += output[i];
    }

    for (size_t i = 0; i < len; i++) {
        output[i] /= sum;
    }
}

esp_err_t ai_inference(const uint8_t *input, size_t input_len,
                       float **output, size_t *output_len)
{
    if (!current_model.loaded) {
        ESP_LOGE(TAG, "No model loaded");
        return ESP_ERR_INVALID_STATE;
    }

    if (input == NULL || input_len != current_model.input_size) {
        ESP_LOGE(TAG, "Invalid input: expected %d, got %d", current_model.input_size, input_len);
        return ESP_ERR_INVALID_ARG;
    }

    // Send input to FPGA (using a custom command or FFT as placeholder)
    // In a real implementation, you'd have a dedicated CMD_AI_INFERENCE command
    uint8_t *raw_output = NULL;
    uint16_t raw_output_len = 0;

    // For now, we'll use a placeholder - in reality, you'd send input via FPGA protocol
    // and retrieve results via CMD_READ_RESULT
    esp_err_t ret = fpga_read_result(&raw_output, &raw_output_len);

    if (ret != ESP_OK || raw_output == NULL) {
        ESP_LOGE(TAG, "FPGA inference failed: %s", esp_err_to_name(ret));
        return ret;
    }

    if (raw_output_len < current_model.output_size) {
        ESP_LOGE(TAG, "Invalid output size: expected %d, got %d", 
                 current_model.output_size, raw_output_len);
        free(raw_output);
        return ESP_ERR_INVALID_SIZE;
    }

    // Allocate output buffer
    *output = (float*)malloc(current_model.output_size * sizeof(float));
    if (*output == NULL) {
        free(raw_output);
        return ESP_ERR_NO_MEM;
    }

    // Convert raw output to float
    for (size_t i = 0; i < current_model.output_size; i++) {
        (*output)[i] = (float)raw_output[i];
    }

    free(raw_output);

    // Apply softmax normalization
    softmax(*output, current_model.output_size);

    *output_len = current_model.output_size;
    return ESP_OK;
}

cJSON *ai_get_model_info(void)
{
    cJSON *json = cJSON_CreateObject();
    if (json == NULL) {
        return NULL;
    }

    if (!current_model.loaded) {
        cJSON_AddStringToObject(json, "status", "no_model_loaded");
        return json;
    }

    cJSON_AddStringToObject(json, "status", "loaded");
    cJSON_AddNumberToObject(json, "type", current_model.type);
    cJSON_AddNumberToObject(json, "input_size", current_model.input_size);
    cJSON_AddNumberToObject(json, "output_size", current_model.output_size);
    cJSON_AddNumberToObject(json, "weight_size", current_model.weight_size);

    const char *type_str = "unknown";
    switch (current_model.type) {
        case AI_MODEL_MNIST:
            type_str = "MNIST";
            break;
        case AI_MODEL_CIFAR10:
            type_str = "CIFAR-10";
            break;
        case AI_MODEL_CUSTOM:
            type_str = "Custom";
            break;
    }
    cJSON_AddStringToObject(json, "type_name", type_str);

    return json;
}

void ai_print_predictions(const float *output, size_t len, int top_k)
{
    if (output == NULL || len == 0) {
        return;
    }

    if (top_k > (int)len) {
        top_k = len;
    }

    // Create index array
    int *indices = (int*)malloc(len * sizeof(int));
    if (indices == NULL) {
        return;
    }

    for (size_t i = 0; i < len; i++) {
        indices[i] = i;
    }

    // Sort by probability (descending)
    for (int i = 0; i < (int)len - 1; i++) {
        for (int j = i + 1; j < (int)len; j++) {
            if (output[indices[j]] > output[indices[i]]) {
                int temp = indices[i];
                indices[i] = indices[j];
                indices[j] = temp;
            }
        }
    }

    ESP_LOGI(TAG, "Top-%d predictions:", top_k);
    for (int i = 0; i < top_k; i++) {
        int idx = indices[i];
        ESP_LOGI(TAG, "  Class %d: %.2f%%", idx, output[idx] * 100.0f);
    }

    free(indices);
}

