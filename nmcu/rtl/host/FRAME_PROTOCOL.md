# Experimental V13 framed byte stream

This is a new versioned V13 protocol for the synchronous `nmcu_mmio` register bus. It is **not** claimed compatible with the legacy `main/fpga_proto` framing or any SPI interface described in an earlier manuscript. `nmcu_stream_top` combines the frame parser and MMIO accelerator; it exposes ready/valid **bytes in one clock domain**, not SPI pins. An MCU/FPGA SPI or UART physical adapter, clock-domain crossing, timing constraints and actual hardware tests remain necessary. Treat this as a lab interface, not an authenticated or production protocol.

The host sends one 16-byte request and consumes one 16-byte response before sending the next request. The adapter must respect `rx_ready` and keep `rx_data` stable until accepted; `tx_data` remains stable while `tx_valid` is high and `tx_ready` is low. The parser does not accept another request while executing or returning a response. Partial requests are discarded after `TIMEOUT` core-clock cycles without a byte (default 4096). Resynchronization ignores bytes until the request marker. Reset aborts the frame and any operation. A response may be delayed while the register bus operates; the transport must implement a bounded wait.

| Byte | Request | Response |
| --- | --- | --- |
| 0 | `0xA5` marker | `0x5A` marker |
| 1 | version `0x01` | version `0x01` |
| 2 | opcode: `0x01` read, `0x02` write | status: `0x00` success, `0x01` malformed frame, `0x02` rejected register request |
| 3 | 8-bit sequence | echoed sequence |
| 4–5 | 16-bit byte address, big endian | high two data bytes |
| 6–7 | high two write-data bytes | low two data bytes |
| 8–9 | low two write-data bytes | reserved zero |
| 10–13 | reserved zero | reserved zero |
| 14–15 | CRC, high byte then low byte | CRC, high byte then low byte |

The read request data field must be zero. CRC is CRC-16/CCITT-FALSE over bytes 0–13: polynomial `0x1021`, initial `0xFFFF`, no reflection and no final XOR. The `123456789` check value is `0x29B1`. Invalid version, opcode, reserved fields, read data or CRC produces status `0x01` without issuing a register request. Register errors produce status `0x02`.

The 8-bit sequence helps detect a mismatched response. **It is not replay protection or deduplication.** CRC detects accidental corruption; it does not authenticate a command. If the response to a write or start command is lost or corrupt, the command may have executed: do not blindly retry. No secure boot, signed configuration, encrypted transport or persistent rollback protection is implemented by this protocol.

`nmcu_frame.c` implements the framing layer using a host-provided, synchronous `exchange` callback and plugs into `nmcu_host` through its read/write callbacks. The callback must send and receive exactly one frame, respect the transport's flow-control mechanism, serialize callers and enforce its own timeout. Its physical implementation is intentionally not supplied.

The test suite includes a CRC reference vector and malformed-response unit tests, plus Verilator co-simulation of the C host, C framing layer, RTL frame parser, MMIO, DMA and accelerator. Those tests demonstrate behavior only in a simulated synchronous byte stream. They do not demonstrate an ESP-IDF build, signal integrity, clock-domain behavior or an MCU connected to an FPGA.
