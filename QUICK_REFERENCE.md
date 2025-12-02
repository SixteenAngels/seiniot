# SEIN-IoT Quick Reference Guide

## Quick Commands

### Build
```bash
idf.py build
# Or use wrapper
python idf_wrapper.py build
```

### Flash
```bash
idf.py flash
# With port
idf.py -p COM4 flash
```

### Monitor
```bash
idf.py monitor
# With port
idf.py -p COM4 monitor
```

### Flash + Monitor
```bash
idf.py flash monitor
```

## WiFi Configuration

### AP Mode (Default)
- **SSID**: `SEIN-IoT-Config`
- **Password**: `sein12345`
- **IP**: `192.168.4.1`
- **URL**: `http://192.168.4.1/`

### Station Mode
- Check serial monitor for IP address
- Access via: `http://<device-ip>/`

## API Quick Reference

### HTTP Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/` | Dashboard |
| GET | `/api/status` | System status |
| GET | `/api/metrics` | Metrics |
| POST | `/api/handshake` | FPGA handshake |
| POST | `/api/ping` | Ping FPGA |
| POST | `/api/fft` | Run FFT |
| POST | `/api/fir` | Run FIR |
| POST | `/api/ai/inference` | AI inference |

### WebSocket
- **URL**: `ws://<device-ip>/ws`
- **Format**: JSON messages with `type` and `data` fields

## Code Snippets

### Basic FPGA Usage
```c
// Initialize
fpga_service_config_t config = {
    .enable_spi = true,
    .enable_parallel = true,
    .default_interface = FPGA_INTERFACE_PARALLEL
};
fpga_service_start_dual(&config);

// Handshake
fpga_handshake();

// Run FFT
uint8_t *result = NULL;
uint16_t len = 0;
fpga_fft_run(data, 128, &result, &len);
free(result);
```

### WiFi Connection
```c
wifi_manager_init();
wifi_connect("SSID", "password");
wifi_wait_connected();
```

### WebSocket Broadcast
```c
websocket_broadcast_data("fft", data, len);
websocket_broadcast_status();
```

## GPIO Pin Reference

| Function | GPIO |
|----------|------|
| SPI CS | 34 |
| SPI MOSI | 35 |
| SPI CLK | 36 |
| SPI MISO | 37 |
| Parallel Data | 16-23 |
| Parallel Address | 4-11 |
| Parallel CS | 10 |
| Parallel RD | 11 |
| Parallel WR | 12 |
| Parallel RDY | 13 |
| I2C SDA | 8 |
| I2C SCL | 9 |

## Common Issues

### Build Fails
- Check ESP-IDF environment is activated
- Verify Python version (3.8+)
- Run `idf.py fullclean` and rebuild

### Flash Fails
- Check USB cable
- Press BOOT button during flash
- Verify COM port: `idf.py -p COM4 flash`

### WiFi Won't Connect
- Use web interface to reconfigure
- Check serial monitor for errors
- Verify credentials are correct

### FPGA Handshake Fails
- Check power and connections
- Verify pin configuration
- Check shared key matches

## File Locations

| File | Purpose |
|------|---------|
| `main/app_main.c` | Application entry |
| `main/fpga_service.c` | FPGA communication |
| `main/wifi_manager.c` | WiFi management |
| `main/web_server.c` | Web interface |
| `main/fpga_spi.h` | SPI pin config |
| `main/fpga_parallel.h` | Parallel pin config |
| `main/security.h` | I2C pin config |

## Log Levels

- `ESP_LOGI` - Information
- `ESP_LOGW` - Warning
- `ESP_LOGE` - Error
- `ESP_LOGD` - Debug

## Useful Commands

```bash
# Clean build
idf.py fullclean
idf.py build

# Set target
idf.py set-target esp32s3

# Menuconfig
idf.py menuconfig

# Size analysis
idf.py size
idf.py size-components
idf.py size-files
```

## Web Interface URLs

- Dashboard: `http://<ip>/`
- Status API: `http://<ip>/api/status`
- Metrics API: `http://<ip>/api/metrics`
- WebSocket: `ws://<ip>/ws`

## Task Priorities

- FPGA Service: 5 (highest)
- FPGA Processing: 3
- Streaming: 2
- Status/Health: 1 (lowest)

## Memory Info

- **Free Heap**: `esp_get_free_heap_size()`
- **Min Free**: `esp_get_minimum_free_heap_size()`
- **Largest Block**: `heap_caps_get_largest_free_block(MALLOC_CAP_DEFAULT)`

## Error Codes

- `ESP_OK` (0) - Success
- `ESP_ERR_INVALID_ARG` - Invalid argument
- `ESP_ERR_TIMEOUT` - Timeout
- `ESP_FAIL` - Generic failure

---

For detailed documentation, see **DOCUMENTATION.md**


