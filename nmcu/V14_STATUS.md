# v14 SoC status

The v14 branch builds on the experimental v13 accelerator. `nmcu_soc` provides a synchronous, single-master, single-outstanding request/response fabric connecting the accelerator/DMA registers and scratchpad, a separate system RAM, a read-only boot image and an interval timer. There is no CPU, interrupt controller, firmware execution or physical host adapter yet. An ESP32, another MCU or a future custom CPU would need a suitable bus or transport adapter; no board interoperability is claimed.

| Byte address | Device |
| --- | --- |
| `0x0000..0xBFFF` | Existing accelerator/DMA registers and scratchpad; unmapped offsets return an error. |
| `0xC000..0xDFFF` | System RAM window, limited to the configured number of words. |
| `0xE000..0xEFFF` | Boot ROM window, limited to the configured number of words; writes fail. |
| `0xF000` | Timer control/status. |
| `0xF004` | Timer count. |
| `0xF008` | Timer compare. |
| Other `0xF000..0xFFFF` offsets | Error. |

The request is accepted on `req_valid && req_ready`; one response is held stable on `rsp_valid` until `rsp_ready`. All devices use the same clock. RAM and timer writes support byte strobes; accelerator writes require all four strobes and otherwise fail without issuing a request. Read strobes are ignored. Unaligned, out-of-range or unmapped accesses return errors. The top exposes separate timer and accelerator interrupt outputs; it does not arbitrate or acknowledge interrupts.

System RAM and boot ROM each default to 64 32-bit words. Set `SYS_RAM_WORDS` from 1 to 2048 and `BOOT_ROM_WORDS` from 1 to 1024; accesses beyond the configured size fail. RAM has unspecified contents until written and is not erased by reset. ROM defaults to zero; `BOOT_ROM_FILE` can name a hexadecimal initialization image for simulation or a compatible synthesis flow. The test image is not firmware or secure boot. Reset aborts in-flight operations and clears control/status, but does not clear either RAM or the NPU scratchpad. Use `BANKS >= 3`, `LANES >= 1`, and `BANKS*DEPTH <= 11264` so the accelerator scratchpad stays below the system RAM window.

Timer control bits 0 and 1 enable counting and interrupt delivery. Bit 2 reads pending and is write-one-to-clear. Count increments every enabled clock; pending latches when the pre-increment count equals compare. Clearing pending wins over a simultaneous match. Writes to count override the increment on the written bytes. There is no interrupt claim/complete controller or timer prescaler.

The v14 workflow exercises system RAM and ROM access, the timer and integrated bus, DMA, convolution, interrupt separation, backpressure, invalid accesses and reset, then performs generic reduced-memory synthesis. The inherited v13 simulation workflow also runs on this branch. Check the workflow for the exact commit. These checks do not establish integrated FPGA fit, timing, power, CPU ISA compliance or physical hardware correctness; the latest standalone v13 results are in `V13_INTEGRATION.md`.
