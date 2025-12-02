#ifndef FPGA_PROTO_H
#define FPGA_PROTO_H

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

// Protocol Constants
#define FPGA_FRAME_MAX_SIZE    516  // 1 + 1 + 512 + 2
#define FPGA_PAYLOAD_MAX_SIZE  512
#define FPGA_CRC_SIZE          2

// Frame Structure: [CMD 1B][LEN 1B][PAYLOAD 0-512B][CRC_H 1B][CRC_L 1B]
#define FPGA_FRAME_CMD_OFFSET    0
#define FPGA_FRAME_LEN_OFFSET    1
#define FPGA_FRAME_PAYLOAD_OFFSET 2

// Commands
#define CMD_HANDSHAKE      0x00
#define CMD_PING           0x01
#define CMD_STATUS_READ    0x02
#define CMD_FIR_RUN        0x10
#define CMD_FFT_RUN        0x11
#define CMD_LOAD_WEIGHTS   0x20
#define CMD_READ_RESULT    0x30

// Handshake Magic Number
#define HANDSHAKE_MAGIC    0x5E1A10C
#define HANDSHAKE_VERSION  0x01

// Response Status
#define FPGA_STATUS_OK         0x00
#define FPGA_STATUS_ERROR      0x01
#define FPGA_STATUS_BUSY       0x02
#define FPGA_STATUS_AUTH_FAIL  0x03

/**
 * @brief Calculate CRC16-CCITT
 * @param buf Data buffer
 * @param len Data length
 * @return CRC16 value
 */
uint16_t crc16_ccitt(const uint8_t *buf, size_t len);

/**
 * @brief Build FPGA frame with CRC
 * @param cmd Command byte
 * @param payload Payload data (can be NULL)
 * @param payload_len Payload length (0-512)
 * @param out_frame Output frame buffer (must be at least payload_len + 4)
 * @return Frame length
 */
size_t fpga_frame_build(uint8_t cmd, const uint8_t *payload,
                        uint16_t payload_len, uint8_t *out_frame);

/**
 * @brief Verify frame CRC
 * @param frame Frame buffer
 * @param frame_len Frame length
 * @return true if CRC is valid
 */
bool fpga_frame_verify_crc(const uint8_t *frame, size_t frame_len);

/**
 * @brief Extract payload from frame
 * @param frame Frame buffer
 * @param frame_len Frame length
 * @param payload_out Output buffer
 * @param payload_len_out Output length
 * @return true on success
 */
bool fpga_frame_extract_payload(const uint8_t *frame, size_t frame_len,
                                 uint8_t *payload_out, uint16_t *payload_len_out);

/**
 * @brief Get response status from frame
 * @param frame Frame buffer
 * @return Status byte (0x00 = OK)
 */
uint8_t fpga_frame_get_status(const uint8_t *frame);

#endif // FPGA_PROTO_H

