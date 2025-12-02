#ifndef SECURITY_H
#define SECURITY_H

#include "esp_err.h"
#include <stdint.h>
#include <stddef.h>

// I2C Configuration for ATECC608A
#define PIN_SDA  8
#define PIN_SCL  9
#define ATECC608A_I2C_ADDR  0x60
#define ATECC608A_I2C_FREQ  100000

/**
 * @brief Initialize security module (ATECC608A)
 * @return ESP_OK on success
 */
esp_err_t security_init(void);

/**
 * @brief Get random bytes from hardware RNG
 * @param out Output buffer
 * @param len Number of bytes
 * @return ESP_OK on success
 */
esp_err_t security_get_random(uint8_t *out, size_t len);

/**
 * @brief Compute HMAC-SHA256
 * @param data Input data
 * @param len Data length
 * @param hmac_out Output HMAC (32 bytes)
 * @return ESP_OK on success
 */
esp_err_t security_compute_hmac(const uint8_t *data, size_t len, uint8_t *hmac_out);

/**
 * @brief Generate ECDSA signature (future)
 * @param data Input data
 * @param len Data length
 * @param sig_out Output signature
 * @return ESP_OK on success
 */
esp_err_t security_sign_data(const uint8_t *data, size_t len, uint8_t *sig_out);

/**
 * @brief Verify ECDSA signature (future)
 * @param data Input data
 * @param len Data length
 * @param sig Signature to verify
 * @return ESP_OK if valid
 */
esp_err_t security_verify_signature(const uint8_t *data, size_t len, const uint8_t *sig);

#endif // SECURITY_H

