# RTL cycle benchmark

`tb_conv_cycles.sv` measures accepted convolution start to completion in clock cycles for deterministic signed INT8, single-channel valid 1D cross-correlation. It independently checks every output before printing a `BENCH` row. Each simulated configuration uses four 64-word banks, no activation, multiplier 1 and shift/zero point 0. The benchmark covers 32 input samples with kernels of 3 and 16 taps and lane counts 1, 2, 4 and 8. It does not use physical sensors or an actual ESP32, FPGA or host transport.

The timed interval includes descriptor validation, banked-memory reads, computation, requantization and output writes. It excludes input setup, host link transfer, configuration, output readback, clock selection and power. Counts are from RTL simulation; they are not physical measurements, actual latency, throughput, energy or a complete system performance benchmark. The sequential memory gathering in this design limits the benefit of additional MAC lanes.

The GitHub Actions workflow uploads the output as `v13-rtl-cycles/latency.csv`, with columns `lanes,samples,taps,cycles,outputs`. A result is valid only if the workflow passed for its exact commit. Use the artifact and commit identity when citing data; don't combine these measurements with a different hardware configuration.

## Recorded simulation example

GitHub Actions run 52930204947 at commit f9ad123 verified each output and produced:

| Lanes | Samples | Taps | Cycles | Outputs |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 32 | 3 | 723 | 30 |
| 2 | 32 | 3 | 723 | 30 |
| 4 | 32 | 3 | 723 | 30 |
| 8 | 32 | 3 | 723 | 30 |
| 1 | 32 | 16 | 1,516 | 17 |
| 2 | 32 | 16 | 1,516 | 17 |
| 4 | 32 | 16 | 1,516 | 17 |
| 8 | 32 | 16 | 1,516 | 17 |

For these particular vectors, the sequential gathering of operands makes the end-to-end core cycle count identical despite changing lanes. These data do not establish that every workload is memory-bound. The eight-lane configuration exceeds the candidate FPGA's available DSP blocks and is included only as a simulation result. See [the run and CSV artifact](https://github.com/SixteenAngels/seiniot/actions/runs/52930204947).
