# Dual Interface Guide: SPI + Parallel Bus

## Overview

The SEIN-IoT platform now supports **dual interface communication** with the FPGA:
- **SPI Interface**: High-speed data streaming (FFT, FIR, AI inference)
- **Parallel Bus**: Register-based control and configuration

## GPIO Pin Allocation

### Parallel Bus Interface
```
Data Bus (D0-D7):    GPIO 16-23  (8-bit bidirectional)
Address Bus (A0-A7): GPIO 4-11   (8-bit addressing, 256 registers)
WR_EN:               GPIO 10    (Write enable, active low)
RD_EN:               GPIO 11    (Read enable, active low)
READY:               GPIO 12    (FPGA ready signal, input)
IRQ:                 GPIO 13    (FPGA interrupt, input)
```

### SPI Interface (existing)
```
MOSI: GPIO 35
MISO: GPIO 37
CLK:  GPIO 36
CS:   GPIO 34
```

## FPGA Register Map

When using the parallel interface, the FPGA exposes a register map:

| Address | Register | Description |
|---------|----------|-------------|
| 0x00 | STATUS | FPGA status (READY, BUSY, ERROR, IRQ) |
| 0x01 | CONTROL | Control bits (RESET, START, IRQ_EN) |
| 0x02 | CMD | Command register |
| 0x03 | DATA_LEN | Input data length |
| 0x10 | DATA_FIFO | Input data FIFO (burst write) |
| 0x20 | RESULT_LEN | Output data length |
| 0x21 | RESULT_FIFO | Output data FIFO (burst read) |

## Usage Examples

### 1. Initialize Dual Interface

```c
// Configure both interfaces
fpga_service_config_t config = {
    .enable_spi = true,
    .enable_parallel = true,
    .default_interface = FPGA_INTERFACE_PARALLEL  // Start with parallel
};

fpga_service_start_dual(&config);

// Initialize FPGA configuration
fpga_config_init();
```

### 2. Use Parallel Interface for Control

```c
// Switch to parallel interface
fpga_switch_interface(FPGA_INTERFACE_PARALLEL);

// Read status register
uint8_t status;
fpga_config_get_status(&status);
ESP_LOGI("APP", "FPGA Status: 0x%02X", status);

// Reset FPGA
fpga_config_reset();

// Send command via parallel
uint8_t cmd_data[] = {0x01, 0x02, 0x03};
fpga_config_send_command(CMD_PING, cmd_data, 3);

// Read result
uint8_t result[256];
size_t result_len;
fpga_config_read_result(result, &result_len);
```

### 3. Use SPI for High-Speed Operations

```c
// Switch to SPI interface
fpga_switch_interface(FPGA_INTERFACE_SPI);

// High-speed FFT via SPI
uint8_t samples[128];
uint8_t *fft_output;
uint16_t fft_len;
fpga_fft_run(samples, 128, &fft_output, &fft_len);

// High-speed FIR filter
uint8_t *fir_output;
uint16_t fir_len;
fpga_fir_run(samples, 128, &fir_output, &fir_len);
```

### 4. Direct Register Access (Parallel)

```c
// Direct register read/write
uint8_t value;
fpga_parallel_read_register(FPGA_REG_STATUS, &value);

fpga_parallel_write_register(FPGA_REG_CONTROL, FPGA_CTRL_START);

// Burst transfer
uint8_t data[64];
fpga_parallel_write_burst(FPGA_REG_DATA_FIFO, data, 64);
fpga_parallel_read_burst(FPGA_REG_RESULT_FIFO, result, 64);
```

## When to Use Each Interface

### Use **Parallel Interface** for:
- ✅ Register configuration
- ✅ Status polling
- ✅ Low-speed control commands
- ✅ Direct memory-mapped access
- ✅ Debugging (easier to probe with logic analyzer)
- ✅ Simple FPGA designs

### Use **SPI Interface** for:
- ✅ High-speed data streaming
- ✅ Large data transfers (FFT, FIR)
- ✅ DMA-accelerated operations
- ✅ Neural network weight loading
- ✅ Real-time processing
- ✅ Continuous data acquisition

## Interface Switching

You can dynamically switch between interfaces at runtime:

```c
// Check current interface
fpga_interface_t current = fpga_current_interface();

// Switch interfaces
fpga_switch_interface(FPGA_INTERFACE_SPI);
// ... do SPI operations ...

fpga_switch_interface(FPGA_INTERFACE_PARALLEL);
// ... do parallel operations ...
```

## Timing Characteristics

### Parallel Bus
- **Write Cycle**: ~5-10 μs per byte
- **Read Cycle**: ~5-10 μs per byte
- **Burst Transfer**: Sequential, no DMA
- **Best for**: Control, configuration, status

### SPI Bus
- **Clock Speed**: 10 MHz
- **Theoretical Throughput**: ~1.25 MB/s
- **DMA Support**: Yes
- **Best for**: High-speed data streaming

## FPGA Implementation Requirements

Your FPGA must implement:

1. **Parallel Interface Module**:
   - 8-bit bidirectional data bus
   - 8-bit address decoder
   - WR_EN, RD_EN strobes
   - READY signal generation
   - Register bank (0x00-0xFF)

2. **SPI Slave Module**:
   - Existing SPI protocol
   - Frame parser with CRC

3. **Interface Arbitration**:
   - Priority between interfaces
   - Mutual exclusion if needed

## Backward Compatibility

The original SPI-only mode is still supported:

```c
// Legacy SPI-only initialization
fpga_service_start();  // Uses SPI only
```

All existing code using `fpga_service_start()` will continue to work.

## Example: Complete Workflow

```c
void app_main(void)
{
    // Initialize dual interface
    fpga_service_config_t config = {
        .enable_spi = true,
        .enable_parallel = true,
        .default_interface = FPGA_INTERFACE_PARALLEL
    };
    fpga_service_start_dual(&config);

    // Configure FPGA via parallel
    fpga_config_init();
    fpga_config_reset();
    
    uint8_t status;
    fpga_config_get_status(&status);
    ESP_LOGI("APP", "FPGA Status: 0x%02X", status);

    // Switch to SPI for data operations
    fpga_switch_interface(FPGA_INTERFACE_SPI);
    
    // High-speed FFT streaming
    uint8_t samples[128];
    uint8_t *fft_output;
    uint16_t fft_len;
    fpga_fft_run(samples, 128, &fft_output, &fft_len);

    // Switch back to parallel for status check
    fpga_switch_interface(FPGA_INTERFACE_PARALLEL);
    fpga_config_get_status(&status);
}
```

## Troubleshooting

### Parallel Interface Not Working
- Check GPIO pin connections
- Verify READY signal is asserted
- Check timing (may need to adjust delays)
- Use logic analyzer to debug bus transactions

### Interface Switching Issues
- Ensure both interfaces are enabled in config
- Check that FPGA supports both interfaces
- Verify no ongoing transactions when switching

### Performance Issues
- Use SPI for high-speed operations
- Use parallel only for control/status
- Minimize interface switching overhead

