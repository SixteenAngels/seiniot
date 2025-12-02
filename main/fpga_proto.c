#include "fpga_proto.h"
#include "esp_log.h"
#include <string.h>

static const char *TAG = "fpga_proto";

// CRC16-CCITT polynomial: 0x1021
#define CRC16_POLY 0x1021

uint16_t crc16_ccitt(const uint8_t *buf, size_t len)
{
    uint16_t crc = 0xFFFF;

    for (size_t i = 0; i < len; i++) {
        crc ^= (uint16_t)buf[i] << 8;
        for (int j = 0; j < 8; j++) {
            if (crc & 0x8000) {
                crc = (crc << 1) ^ CRC16_POLY;
            } else {
                crc <<= 1;
            }
        }
    }

    return crc;
}

size_t fpga_frame_build(uint8_t cmd, const uint8_t *payload,
                        uint16_t payload_len, uint8_t *out_frame)
{
    if (payload_len > FPGA_PAYLOAD_MAX_SIZE) {
        ESP_LOGE(TAG, "Payload too large: %d", payload_len);
        return 0;
    }

    // Build frame header
    out_frame[FPGA_FRAME_CMD_OFFSET] = cmd;
    out_frame[FPGA_FRAME_LEN_OFFSET] = (uint8_t)payload_len;

    // Copy payload
    if (payload != NULL && payload_len > 0) {
        memcpy(&out_frame[FPGA_FRAME_PAYLOAD_OFFSET], payload, payload_len);
    }

    // Calculate CRC over CMD + LEN + PAYLOAD
    uint16_t crc = crc16_ccitt(out_frame, FPGA_FRAME_PAYLOAD_OFFSET + payload_len);

    // Append CRC (big-endian)
    size_t crc_offset = FPGA_FRAME_PAYLOAD_OFFSET + payload_len;
    out_frame[crc_offset] = (uint8_t)(crc >> 8);
    out_frame[crc_offset + 1] = (uint8_t)(crc & 0xFF);

    return crc_offset + 2;  // Total frame length
}

bool fpga_frame_verify_crc(const uint8_t *frame, size_t frame_len)
{
    if (frame_len < 4) {  // Minimum: CMD + LEN + CRC(2)
        return false;
    }

    uint8_t len = frame[FPGA_FRAME_LEN_OFFSET];
    size_t expected_len = FPGA_FRAME_PAYLOAD_OFFSET + len + FPGA_CRC_SIZE;

    if (frame_len < expected_len) {
        ESP_LOGE(TAG, "Frame too short: got %d, expected %d", frame_len, expected_len);
        return false;
    }

    // Calculate CRC over CMD + LEN + PAYLOAD
    uint16_t calculated_crc = crc16_ccitt(frame, FPGA_FRAME_PAYLOAD_OFFSET + len);

    // Extract CRC from frame
    size_t crc_offset = FPGA_FRAME_PAYLOAD_OFFSET + len;
    uint16_t received_crc = ((uint16_t)frame[crc_offset] << 8) | frame[crc_offset + 1];

    bool valid = (calculated_crc == received_crc);
    if (!valid) {
        ESP_LOGW(TAG, "CRC mismatch: calc=0x%04X, recv=0x%04X", calculated_crc, received_crc);
    }

    return valid;
}

bool fpga_frame_extract_payload(const uint8_t *frame, size_t frame_len,
                                 uint8_t *payload_out, uint16_t *payload_len_out)
{
    if (!fpga_frame_verify_crc(frame, frame_len)) {
        return false;
    }

    uint8_t len = frame[FPGA_FRAME_LEN_OFFSET];
    if (payload_out != NULL && len > 0) {
        memcpy(payload_out, &frame[FPGA_FRAME_PAYLOAD_OFFSET], len);
    }
    if (payload_len_out != NULL) {
        *payload_len_out = len;
    }

    return true;
}

uint8_t fpga_frame_get_status(const uint8_t *frame)
{
    if (frame == NULL || frame[FPGA_FRAME_LEN_OFFSET] == 0) {
        return FPGA_STATUS_ERROR;
    }
    // Status is typically first byte of payload
    return frame[FPGA_FRAME_PAYLOAD_OFFSET];
}

