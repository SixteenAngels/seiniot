# SEIN-IoT v2: NMCU experimental platform

## Research question
Can a microcontroller-class platform with a configurable neural accelerator provide a measurable latency, energy and flexibility advantage over a fixed MCU-only implementation, while preserving correctness and verifiable configuration integrity?

## Architecture decision
The ESP32-S3 remains the experimental base and host. It handles sensor acquisition, experiment scheduling, wireless communication, reference inference, bitstream loading and measurements. The FPGA is a programmable research fabric, not a replacement for the ESP32 at this stage. The long-term NMCU concept may integrate a soft CPU, memory-mapped peripherals and a configurable neural accelerator. The final CPU ISA and FPGA board are not yet selected. The iCE40UP5K from the prior research is a candidate, subject to synthesis/resource results; do not assume an entire MCU and NPU fit.

## Controlled experiments
1. A: ESP32-S3-only signed INT8 dot product and activation.
2. B: ESP32-S3 with FPGA offload, same vectors, weights and quantization.
3. C: FPGA accelerator with alternative datapath configurations; compare resource use, latency and energy.
4. D: FPGA soft-core + accelerator with the ESP32 remaining as supervisor.
Separate kernel latency from end-to-end host/transport latency. Report throughput, numerical agreement, power, energy per inference, LUT/DSP/RAM usage and configuration overhead. Report simulation, synthesis and physical measurements separately; never report synthetic vectors as sensor data.

## Initial implementation
The first accelerator implements signed INT8 dot product with signed INT32 accumulation, optional ReLU, and runtime vector length from 1 to 65535. Runtime-selectable length and activation are not FPGA partial reconfiguration. To study hardware reconfiguration, build separate full bitstreams initially (e.g. serial MAC and parallel MAC); verify the selected device's capabilities before promising partial reconfiguration. No soft core, DMA or physical transport is implemented by this initial kernel.

## Integration sequence
- Validate the reference C kernel and RTL with the same vectors.
- Choose the actual board, clock, reset, GPIO and electrical levels; build and verify FPGA constraints.
- Build an SPI mailbox with explicit lengths, status, timeout, protocol version and end-to-end data validation. Do not assume the legacy SPI protocol matches the new fabric.
- Integrate into ESP-IDF as an experiment application, with transport serialization and separate reference/offload timing.
- Implement signed configuration manifests and verify each bitstream before loading; until then, laboratory use only.
- Add quantized dense/convolution layers, memory and a soft-core CPU; then characterize alternative hardware configurations.

## Status
Original main branch is preserved. New experimental code is isolated under nmcu/. This is a development baseline, not a completed, validated or production-secure NMCU.
