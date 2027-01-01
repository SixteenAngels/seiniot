# Portable V13 host library

This C11 library operates the `nmcu_mmio` register interface through application-provided synchronous `read32` and `write32` callbacks. It is independent of ESP-IDF and may be compiled for an ESP32-S3 or another MCU. **It is not an SPI, parallel-bus or ESP-IDF transport implementation.** A transport adapter must bridge the MCU to the synchronous fabric interface, perform clock-domain crossing as required, propagate transaction rejection and meet the selected hardware's electrical/timing constraints.

The callbacks return `0` for success, `+1` for an explicit device rejection and `-1` for a transport failure. The optional `poll_wait` callback can yield or sleep between status polls. `nmcu_wait` uses a maximum **poll count**, not a time duration; each transport callback must itself have a bounded timeout. Check all return values. The host-supplied scratchpad capacity must match the configured RTL instance; the current ID register does not discover it.

Initialize with `nmcu_host_init`, check `nmcu_probe`, write input/weight words with `nmcu_scratch_write`, and submit either `nmcu_start_copy` or `nmcu_start_convolution`. The APIs validate ranges and destructive overlap before writing descriptors. Use `nmcu_wait` with a nonzero polling bound, inspect operation results only after completion, then acknowledge sticky completion using `nmcu_clear`. Software must serialize all clients and leave DMA/convolution buffers untouched while operations are active.

Commands are not retried automatically. **If a start command returns a transport error, its outcome is unknown:** the device may have accepted it. Reconnect and inspect status before deciding how to recover; do not blindly resubmit. A reset cancels in-flight work and may leave partial output. The interface is experimental and provides neither authentication nor a safety boundary.

To run the software tests independently of a board:

```sh
cc -std=c11 -Wall -Wextra -Werror -pedantic -I. nmcu_host.c tests/test_nmcu_host.c -o /tmp/test_nmcu_host
/tmp/test_nmcu_host
```

The unit tests exercise the C library using a mock register transport. The GitHub workflow also includes a Verilator co-simulation that links this C library to the actual MMIO RTL through a simulated synchronous bus, including DMA and convolution. These tests do not demonstrate MCU firmware compilation, real SPI communication or MCU-to-FPGA electrical behavior.

The optional `nmcu_frame` layer implements a new versioned CRC-protected frame protocol over an application-provided exchange callback. See `nmcu/rtl/host/FRAME_PROTOCOL.md`; no SPI physical adapter is included.

The framed C adapter has also been co-simulated with the RTL frame parser and accelerator, including CRC faults, response corruption and partial-frame timeout. This remains a simulated synchronous byte stream; no physical SPI adapter or ESP-IDF build has been verified.
