# V13 synchronous host register interface

`nmcu_mmio` connects a generic, synchronous 32-bit request/response bus to the banked convolution accelerator and DMA. It is a laboratory digital interface, not an ESP-IDF driver, SPI slave, CDC circuit, configuration authentication layer or physical FPGA pinout. The bus and accelerator must share `clk`. An ESP32-S3, STM32, simulator or other host can use it only through a separately implemented, verified transport adapter.

The host submits one request by holding `req_valid`, `req_write`, `req_addr` and `req_wdata` stable until a rising edge with `req_ready`. A response follows on `rsp_valid`; data and `rsp_error` remain stable until a rising edge with `rsp_ready`. Only one transaction can be outstanding. All accesses are 32-bit aligned; byte writes are unsupported. Invalid addresses, unaligned accesses, writes to read-only registers and memory accesses while an engine is active return `rsp_error`. Reset aborts any transaction and operation, clears status and configuration, and does not clear scratchpad memory. Discard any partial output after reset.

## Registers

All addresses are byte addresses. A successful response to a start command means the request was submitted; poll the completion/error status to determine the operation result. Full-word writes only.

| Address | Name | Access and meaning |
| --- | --- | --- |
| `0x0000` | ID | Read-only `0x5345494E` (SEIN). |
| `0x0004` | status | Read-only: bit 0 convolution busy; 1 DMA busy; 2 convolution done; 3 convolution failed; 4 DMA done; 5 DMA failed. Completion and failure bits are sticky. |
| `0x0008` | command | Write-only: bit 0 starts convolution; bit 1 starts DMA; bit 2 clears convolution completion/error; bit 3 clears DMA completion/error. Reserved bits and concurrent starts return an error. A start while either engine is active or completing returns an error. |
| `0x0010` | input base | Read/write scratchpad word address. |
| `0x0014` | weight base | Read/write scratchpad word address. |
| `0x0018` | output base | Read/write scratchpad word address. |
| `0x001C` | samples | Read/write input sample count. |
| `0x0020` | taps | Read/write kernel length. |
| `0x0024` | multiplier | Read/write signed INT32 quantization multiplier. |
| `0x0028` | format | Read/write: shift bits 5:0, signed INT8 output zero point bits 15:8, ReLU enable bit 16. Other bits must be zero. |
| `0x002C` | DMA source | Read/write scratchpad word address. |
| `0x0030` | DMA destination | Read/write scratchpad word address. |
| `0x0034` | DMA count | Read/write 32-bit-word count. |
| `0x1000 + 4*i` | scratchpad | Word `i`, where `0 <= i < BANKS*DEPTH`. Each INT8 input or weight occupies the low byte; output INT8 values are sign-extended in each 32-bit word. |

Descriptor writes are rejected while either engine is active. Base values outside the scratchpad and counts larger than its capacity are rejected immediately, rather than truncated. Convolution geometry, memory overlap and DMA range errors are reported through sticky completion/error bits after starting. Starting a new job clears that engine's previous completion/error flags. `irq` is the OR of both sticky completion bits; clearing either flag does not clear the other. A completion event wins over a simultaneous clear.

The accelerator performs single-channel valid 1D cross-correlation, not general 2D convolution. Quantization uses signed multiplication, arithmetic right shift (floor for negative values), output zero-point addition, optional ReLU and INT8 saturation. It does not implement bias, input/weight zero-point compensation, round-to-nearest or guaranteed TFLite compatibility.

The current underlying design requires `BANKS >= 3` and an address space that fits in this 16-bit byte-addressed register map. Use a reviewed board, protocol timing, voltage levels, pin assignments and clock-domain crossing implementation before hardware testing. The interface is not authenticated and is suitable only for controlled experimentation.
\nThe portable C host library and mock-based software tests are in [`nmcu/host`](../../host/README.md). They require a separately implemented transport.\n