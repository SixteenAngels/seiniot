# v14 SoC status

The v14 branch builds on the experimental v13 accelerator. `nmcu_soc` adds a synchronous, single-master, single-outstanding request/response fabric connecting the v13 accelerator/DMA register interface and an interval timer. It is an experimental integration shell: there is no CPU, boot ROM, system RAM, interrupt controller, firmware execution or physical host adapter yet. An ESP32, another MCU or a future custom CPU would need a suitable bus or transport adapter; no board interoperability is claimed.

| Byte address | Device |
| --- | --- |
| `0x0000..0xEFFF` | Existing accelerator/DMA registers and scratchpad window; unmapped offsets return an error. |
| `0xF000` | Timer control/status. |
| `0xF004` | Timer count. |
| `0xF008` | Timer compare. |
| Other `0xF000..0xFFFF` offsets | Error. |

The top-level request is accepted on `req_valid && req_ready`; a single response is held stable on `rsp_valid` until `rsp_ready`. All devices use the same clock. Timer writes support byte strobes; accelerator writes require all four strobes and otherwise fail without issuing a request. Read strobes are ignored. Unaligned or unmapped accesses return errors. The top exposes separate timer and accelerator interrupt outputs; it does not arbitrate or acknowledge interrupts. Reset aborts in-flight operations and clears control/status, but does not clear accelerator scratchpad memory. Use `BANKS >= 3`, `LANES >= 1`, and `BANKS*DEPTH <= 14336` so the accelerator memory window stays below the timer region.

Timer control bits 0 and 1 enable counting and interrupt delivery. Bit 2 reads pending and is write-one-to-clear. Count increments every enabled clock; pending latches when the pre-increment count equals compare. Clearing pending wins over a simultaneous match. Writes to count override the increment on the written bytes. There is no interrupt claim/complete controller or timer prescaler.

The v14 workflow tests the timer and integrated bus, DMA, convolution, interrupt separation, backpressure, invalid accesses and reset, then performs generic reduced-memory synthesis. The inherited v13 simulation workflow also runs on this branch. A passing workflow must be checked for the exact commit. These checks do not establish integrated FPGA fit, timing, power, CPU ISA compliance or physical hardware correctness; the latest standalone v13 results are documented in `V13_INTEGRATION.md`.
