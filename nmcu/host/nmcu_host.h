#ifndef SEINIOT_NMCU_HOST_H
#define SEINIOT_NMCU_HOST_H
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Callbacks are synchronous register transactions, implemented by the adapter.
 * Return 0 on success, +1 for a device-rejected transaction, -1 for transport
 * failure. In particular, a transport failure may leave command outcome unknown. */
typedef int (*nmcu_read32_fn)(void *context, uint16_t address, uint32_t *value);
typedef int (*nmcu_write32_fn)(void *context, uint16_t address, uint32_t value);
/* Optional callback may sleep or yield between polls; it is not a timer. */
typedef void (*nmcu_poll_wait_fn)(void *context);
typedef struct { void *context; nmcu_read32_fn read32; nmcu_write32_fn write32; nmcu_poll_wait_fn poll_wait; } nmcu_bus;
typedef struct { nmcu_bus bus; uint32_t words; } nmcu_host;
typedef enum { NMCU_OK=0, NMCU_EINVAL=-1, NMCU_EIO=-2, NMCU_EDEVICE=-3,
               NMCU_ETIMEOUT=-4, NMCU_EBUSY=-5, NMCU_EIDENTITY=-6 } nmcu_result;
typedef enum { NMCU_CONV=0, NMCU_DMA=1 } nmcu_engine;
enum { NMCU_CONV_BUSY=1u<<0, NMCU_DMA_BUSY=1u<<1,
       NMCU_CONV_DONE=1u<<2, NMCU_CONV_ERROR=1u<<3,
       NMCU_DMA_DONE=1u<<4, NMCU_DMA_ERROR=1u<<5 };
typedef struct {
 uint32_t input_base,weight_base,output_base,samples,taps;
 int32_t multiplier; uint8_t shift; int8_t output_zero_point; bool relu;
} nmcu_conv_job;

nmcu_result nmcu_host_init(nmcu_host *host, nmcu_bus bus, uint32_t scratch_words);
nmcu_result nmcu_probe(nmcu_host *host);
nmcu_result nmcu_status(nmcu_host *host, uint32_t *status);
nmcu_result nmcu_scratch_read(nmcu_host *host, uint32_t index, uint32_t *value);
nmcu_result nmcu_scratch_write(nmcu_host *host, uint32_t index, uint32_t value);
nmcu_result nmcu_start_copy(nmcu_host *host, uint32_t source, uint32_t destination, uint32_t words);
nmcu_result nmcu_start_convolution(nmcu_host *host, const nmcu_conv_job *job);
nmcu_result nmcu_wait(nmcu_host *host, nmcu_engine engine, uint32_t max_polls, uint32_t *last_status);
nmcu_result nmcu_clear(nmcu_host *host, bool convolution, bool dma);
#ifdef __cplusplus
}
#endif
#endif
