#include "security.h"
#include "driver/i2c_master.h"
#include "esp_log.h"
#include "esp_random.h"
#include "mbedtls/md.h"
#include <string.h>

static const char *TAG = "security";
static i2c_master_bus_handle_t i2c_bus_handle = NULL;
static i2c_master_dev_handle_t atec_handle = NULL;
static bool initialized = false;

// Shared secret key (in production, this should be stored securely in ATECC608A)
static const uint8_t shared_secret[32] = {
    0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
    0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10,
    0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18,
    0x19, 0x1A, 0x1B, 0x1C, 0x1D, 0x1E, 0x1F, 0x20
};

esp_err_t security_init(void)
{
    if (initialized) {
        return ESP_OK;
    }

    esp_err_t ret;

    // Configure I2C bus
    i2c_master_bus_config_t i2c_bus_config = {
        .i2c_port = I2C_NUM_0,
        .sda_io_num = PIN_SDA,
        .scl_io_num = PIN_SCL,
        .clk_source = I2C_CLK_SRC_DEFAULT,
        .glitch_ignore_cnt = 7,
        .flags = {
            .enable_internal_pullup = true,
        },
    };

    ret = i2c_new_master_bus(&i2c_bus_config, &i2c_bus_handle);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to create I2C bus: %s", esp_err_to_name(ret));
        return ret;
    }

    // Add ATECC608A device
    i2c_device_config_t dev_cfg = {
        .dev_addr_length = I2C_ADDR_BIT_7,
        .device_address = ATECC608A_I2C_ADDR,
        .scl_speed_hz = ATECC608A_I2C_FREQ,
    };

    ret = i2c_master_bus_add_device(i2c_bus_handle, &dev_cfg, &atec_handle);
    if (ret != ESP_OK) {
        ESP_LOGE(TAG, "Failed to add ATECC608A device: %s", esp_err_to_name(ret));
        i2c_del_master_bus(i2c_bus_handle);
        i2c_bus_handle = NULL;
        return ret;
    }

    initialized = true;
    ESP_LOGI(TAG, "Security module initialized (ATECC608A)");
    return ESP_OK;
}

esp_err_t security_get_random(uint8_t *out, size_t len)
{
    if (!initialized) {
        // Fallback to ESP32 hardware RNG if ATECC608A not available
        for (size_t i = 0; i < len; i++) {
            out[i] = (uint8_t)esp_random();
        }
        return ESP_OK;
    }

    // In a real implementation, read from ATECC608A RNG
    // For now, use ESP32 hardware RNG as fallback
    for (size_t i = 0; i < len; i++) {
        out[i] = (uint8_t)esp_random();
    }

    return ESP_OK;
}

esp_err_t security_compute_hmac(const uint8_t *data, size_t len, uint8_t *hmac_out)
{
    if (data == NULL || hmac_out == NULL) {
        return ESP_ERR_INVALID_ARG;
    }

    // Compute HMAC-SHA256 using shared secret
    const mbedtls_md_info_t *md_info = mbedtls_md_info_from_type(MBEDTLS_MD_SHA256);
    if (md_info == NULL) {
        ESP_LOGE(TAG, "Failed to get MD info");
        return ESP_FAIL;
    }

    mbedtls_md_context_t ctx;
    mbedtls_md_init(&ctx);

    if (mbedtls_md_setup(&ctx, md_info, 1) != 0) {  // 1 = HMAC mode
        ESP_LOGE(TAG, "Failed to setup MD context");
        mbedtls_md_free(&ctx);
        return ESP_FAIL;
    }

    if (mbedtls_md_hmac_starts(&ctx, shared_secret, sizeof(shared_secret)) != 0 ||
        mbedtls_md_hmac_update(&ctx, data, len) != 0 ||
        mbedtls_md_hmac_finish(&ctx, hmac_out) != 0) {
        ESP_LOGE(TAG, "HMAC computation failed");
        mbedtls_md_free(&ctx);
        return ESP_FAIL;
    }

    mbedtls_md_free(&ctx);
    return ESP_OK;
}

esp_err_t security_sign_data(const uint8_t *data, size_t len, uint8_t *sig_out)
{
    // TODO: Implement ECDSA signing using ATECC608A
    ESP_LOGW(TAG, "ECDSA signing not yet implemented");
    return ESP_ERR_NOT_SUPPORTED;
}

esp_err_t security_verify_signature(const uint8_t *data, size_t len, const uint8_t *sig)
{
    // TODO: Implement ECDSA verification using ATECC608A
    ESP_LOGW(TAG, "ECDSA verification not yet implemented");
    return ESP_ERR_NOT_SUPPORTED;
}

