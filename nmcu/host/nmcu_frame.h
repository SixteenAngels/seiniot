#ifndef SEINIOT_NMCU_FRAME_H
#define SEINIOT_NMCU_FRAME_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
#define NMCU_FRAME_SIZE 16u
/* exchange sends one complete request and receives one complete response.
 * It returns 0 on success and nonzero on any transport/timeout failure.
 * It must honor byte-ready/backpressure, serialize access and bound its wait. */
typedef int (*nmcu_exchange_fn)(void *context,const uint8_t request[NMCU_FRAME_SIZE],uint8_t response[NMCU_FRAME_SIZE]);
typedef struct {void *context;nmcu_exchange_fn exchange;uint8_t next_sequence;} nmcu_frame_transport;
uint16_t nmcu_frame_crc16(const uint8_t *data,unsigned length);
/* Compatible with nmcu_bus.read32 / write32. 0=OK, 1=device rejection,
 * -1=transport/protocol error; after -1 a write's outcome may be unknown. */
int nmcu_frame_read32(void *context,uint16_t address,uint32_t *value);
int nmcu_frame_write32(void *context,uint16_t address,uint32_t value);
#ifdef __cplusplus
}
#endif
#endif
