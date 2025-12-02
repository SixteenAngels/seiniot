#ifndef AI_INFERENCE_H
#define AI_INFERENCE_H

#include "esp_err.h"
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include "cJSON.h"

// Model Types
typedef enum {
    AI_MODEL_MNIST,
    AI_MODEL_CIFAR10,
    AI_MODEL_CUSTOM,
} ai_model_type_t;

// Model Info
typedef struct {
    ai_model_type_t type;
    size_t input_size;
    size_t output_size;
    size_t weight_size;
    bool loaded;
} ai_model_info_t;

/**
 * @brief Initialize AI inference module
 * @return ESP_OK on success
 */
esp_err_t ai_init(void);

/**
 * @brief Load neural network model weights
 * @param type Model type
 * @param weights Weight data
 * @param weight_size Weight data size
 * @return ESP_OK on success
 */
esp_err_t ai_load_model(ai_model_type_t type, const uint8_t *weights, size_t weight_size);

/**
 * @brief Run inference
 * @param input Input data
 * @param input_len Input length
 * @param output Output probabilities (allocated, caller must free)
 * @param output_len Output length
 * @return ESP_OK on success
 */
esp_err_t ai_inference(const uint8_t *input, size_t input_len,
                       float **output, size_t *output_len);

/**
 * @brief Get model information as JSON
 * @return JSON object (caller must free with cJSON_Delete)
 */
cJSON *ai_get_model_info(void);

/**
 * @brief Print top-K predictions
 * @param output Output probabilities
 * @param len Output length
 * @param top_k Number of top predictions to print
 */
void ai_print_predictions(const float *output, size_t len, int top_k);

#endif // AI_INFERENCE_H

