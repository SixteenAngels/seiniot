# v14 SoC status

The v14 branch starts from the experimental v13 branch. The interval timer is
a standalone MMIO peripheral, not yet connected to a CPU or system bus.
The CPU, interrupt controller, RAM, boot ROM, DMA/NPU integration and
firmware-driven system simulation remain open.

Timer register offsets: control/status 0x0, count 0x4, compare 0x8.
Control bits 0 and 1 enable counting and interrupt delivery. Bit 2 reads
pending and is write-one-to-clear. Count increments every enabled clock;
pending latches when the pre-increment count equals compare. Clearing pending
wins over a simultaneous match. Reset is synchronous. Writes to count and
compare support byte strobes. Writes to count override the increment on the
written bytes. Invalid or unaligned accesses complete with error. There is no
interrupt claim/complete controller or timer prescaler.

Run the v14 timer workflow for RTL simulation and generic synthesis. Neither
result establishes FPGA timing, hardware power, ISA compliance, or system
correctness. The inherited v13 subsystem is experimental and unverified here.
