# RTL cycle benchmark

`tb_conv_cycles.sv` measures accepted convolution start to completion in clock cycles for deterministic signed INT8, single-channel valid 1D cross-correlation. It independently checks every output before printing a `BENCH` row. Each simulated configuration uses four 64-word banks, no activation, multiplier 1 and shift/zero point 0. The benchmark covers 32 input samples with kernels of 3 and 16 taps and lane counts 1, 2, 4 and 8. It does not use physical sensors or an actual ESP32, FPGA or host transport.

The timed interval includes descriptor validation, banked-memory reads, computation, requantization and output writes. It excludes input setup, host link transfer, configuration, output readback, clock selection and power. Counts are from RTL simulation; they are not physical measurements, actual latency, throughput, energy or a complete system performance benchmark. The original sequential-gather implementation showed no improvement from added MAC lanes on these vectors; the later parallel-gather results below change that trade-off.

The GitHub Actions workflow uploads the output as `v13-rtl-cycles/latency.csv`, with columns `lanes,samples,taps,cycles,outputs`. A result is valid only if the workflow passed for its exact commit. Use the artifact and commit identity when citing data; don't combine these measurements with a different hardware configuration.

## Sequential-gather baseline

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

## Batched parallel-gather simulation

GitHub Actions [run 52932161232](https://github.com/SixteenAngels/seiniot/actions/runs/52932161232) at commit `d60a9b2` independently checked each result and produced the following counts using the same benchmark configuration and timing boundary as the baseline:

| Lanes | Samples | Taps | Cycles | Outputs |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 32 | 3 | 813 | 30 |
| 2 | 32 | 3 | 633 | 30 |
| 4 | 32 | 3 | 453 | 30 |
| 8 | 32 | 3 | 453 | 30 |
| 1 | 32 | 16 | 1,788 | 17 |
| 2 | 32 | 16 | 972 | 17 |
| 4 | 32 | 16 | 564 | 17 |
| 8 | 32 | 16 | 530 | 17 |

Compared with the sequential-gather baseline at four lanes, these two vectors use 37.3% and 62.8% fewer cycles, respectively. The one-lane configuration instead takes 12.4% and 17.9% more cycles because the new read preparation adds staging; this is a workload-specific trade-off, not an across-the-board speedup. The eight-lane case is simulation only and exceeds the candidate FPGA's DSP budget. Counts do not include host transfer, actual clock frequency, physical latency or power.
