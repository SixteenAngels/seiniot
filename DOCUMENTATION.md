# SEIN-IoT Platform - Complete Documentation

## Table of Contents

1. [Project Overview](#project-overview)
2. [Architecture](#architecture)
3. [Hardware Requirements](#hardware-requirements)
4. [Installation & Setup](#installation--setup)
5. [Configuration](#configuration)
6. [Hardware Connections](#hardware-connections)
7. [API Reference](#api-reference)
8. [Web Interface](#web-interface)
9. [Usage Examples](#usage-examples)
10. [Security](#security)
11. [Troubleshooting](#troubleshooting)
12. [Development Guide](#development-guide)
13. [Performance & Optimization](#performance--optimization)

---

## Project Overview

**SEIN-IoT** is a comprehensive embedded IoT platform that combines the **ESP32-S3 microcontroller** with an **FPGA** for hardware-accelerated signal processing and AI inference. The platform provides real-time data streaming, web-based control, and secure communication, all built using the **ESP-IDF framework v5.0+**.

### Key Features

- **Dual Interface Support**: Both **SPI** (high-speed) and **8-bit parallel bus** (register-based control) for flexible FPGA communication
- **Real-time Processing**: Hardware-accelerated FFT, FIR filtering, and AI inference
- **Web Dashboard**: Interactive web interface with live data visualization
- **IoT Connectivity**: WiFi (Station/AP modes), WebSocket streaming
- **Security**: HMAC-SHA256 authentication, hardware crypto chip support (ATECC608A)
- **Modular Architecture**: Clean separation of concerns, easy to extend

### Use Cases

- Real-time signal processing and analysis
- AI/ML inference at the edge
- IoT sensor data collection and streaming
- Industrial monitoring and control
- Research and development platforms

---

## Architecture

### System Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    ESP32-S3 Platform                    │
├─────────────────────────────────────────────────────────┤
│                                                           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │   WiFi       │  │   Web        │  │  Streaming   │  │
│  │   Manager    │  │   Server     │  │   Task       │  │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  │
│         │                  │                  │          │
│  ┌──────▼──────────────────▼──────────────────▼───────┐  │
│  │           FPGA Service Layer (Dual Interface)       │  │
│  │  ┌──────────────┐         ┌──────────────┐        │  │
│  │  │ SPI Interface │         │   Parallel   │        │  │
│  │  │  (High-Speed) │         │   Bus (Ctrl)│        │  │
│  │  └──────┬───────┘         └──────┬───────┘        │  │
│  └─────────┼─────────────────────────┼───────────────┘  │
│            │                          │                  │
│  ┌─────────▼──────────────────────────▼───────────────┐  │
│  │         FPGA Protocol Layer (HMAC Auth)            │  │
│  └───────────────────────────────────────────────────┘  │
│                                                           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │   Security   │  │      AI      │  │   FPGA       │  │
│  │   Module     │  │  Inference   │  │   Config     │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└───────────────────────────────────────────────────────────┘
                            │
                            ▼
                    ┌──────────────┐
                    │     FPGA     │
                    │   Hardware   │
                    └──────────────┘
```

### Software Layers

1. **Application Layer** (`app_main.c`)
   - System initialization
   - Task management
   - High-level orchestration

2. **Service Layer** (`fpga_service.c`, `web_server.c`, `wifi_manager.c`)
   - FPGA service with dual interface support
   - Web server (HTTP + WebSocket)
   - WiFi management (Station/AP modes)

3. **Interface Layer** (`fpga_interface.c`, `fpga_spi.c`, `fpga_parallel.c`)
   - Unified interface router
   - SPI driver (high-speed)
   - Parallel bus driver (register-based)

4. **Protocol Layer** (`fpga_proto.c`)
   - HMAC-SHA256 authentication
   - CRC16-CCITT integrity checking
   - Frame-based communication

5. **Hardware Layer**
   - ESP-IDF drivers
   - GPIO, SPI, I2C control

### Task Architecture

The platform runs multiple FreeRTOS tasks:

- **FPGA Processing Task** (Priority 3, Core 1)
  - Periodic FPGA operations
  - Signal generation and processing

- **WebSocket Status Task** (Priority 1, Core 1)
  - Broadcasts system status every 2 seconds

- **Health Monitor Task** (Priority 1, Core 0)
  - Logs system health every 60 seconds

- **Streaming Task** (Priority 2)
  - Real-time FFT streaming at 10 Hz
  - WebSocket data broadcasting

- **FPGA Service Worker** (Priority 5)
  - Handles FPGA communication requests
  - Manages interface switching

---

## Hardware Requirements

### Required Components

1. **ESP32-S3 Development Board**
   - Minimum: ESP32-S3-DevKitC-1
   - Flash: 8MB minimum
   - RAM: 512KB minimum

2. **FPGA Board**
   - Compatible with SPI and/or parallel bus interface
   - Supports HMAC-SHA256 authentication
   - FFT, FIR, and AI inference capabilities

3. **USB Cable**
   - For programming and debugging
   - USB-C or micro-USB depending on board

### Optional Components

1. **ATECC608A Security Chip**
   - Hardware cryptographic operations
   - Secure key storage
   - I2C interface

2. **External Antenna** (for better WiFi range)

---

## Installation & Setup

### Prerequisites

1. **ESP-IDF v5.0 or later**
   ```bash
   # Install ESP-IDF (see official documentation)
   git clone --recursive https://github.com/espressif/esp-idf.git
   cd esp-idf
   ./install.sh esp32s3
   . ./export.sh
   ```

2. **Python 3.8+**
   - Required for ESP-IDF tools
   - Python 3.11 or 3.12 recommended

3. **CMake 3.16+**
   - Usually installed with ESP-IDF

4. **Git**
   - For cloning the repository

### Installation Steps

#### Windows

1. **Install ESP-IDF**
   ```cmd
   # Use ESP-IDF installer or manual installation
   # See: https://docs.espressif.com/projects/esp-idf/en/latest/esp32s3/get-started/windows-setup.html
   ```

2. **Clone Repository**
   ```cmd
   git clone <repository-url>
   cd seiniot
   ```

3. **Set Target**
   ```cmd
   idf.py set-target esp32s3
   ```

4. **Build**
   ```cmd
   idf.py build
   ```

#### Linux/macOS

1. **Install ESP-IDF**
   ```bash
   git clone --recursive https://github.com/espressif/esp-idf.git
   cd esp-idf
   ./install.sh esp32s3
   . ./export.sh
   ```

2. **Clone and Build**
   ```bash
   git clone <repository-url>
   cd seiniot
   idf.py set-target esp32s3
   idf.py build
   ```

### Quick Build Scripts

The project includes several helper scripts:

- **`BUILD_BIN.cmd`** - Builds firmware and copies binary to `seiniot_bin/`
- **`FIX_AND_BUILD.cmd`** - Fixes Python environment and builds
- **`build.bat`** - Standard build script (requires ESP-IDF environment)

---

## Configuration

### WiFi Configuration

#### Method 1: Web Interface (Recommended)

1. Flash the firmware
2. Connect to WiFi AP: `SEIN-IoT-Config` (Password: `sein12345`)
3. Open browser: `http://192.168.4.1/`
4. Configure WiFi credentials via web interface

#### Method 2: Code Configuration

Edit `main/wifi_manager.c`:

```c
// For direct compilation (not recommended for production)
#define WIFI_SSID "YOUR_SSID"
#define WIFI_PASS "YOUR_PASSWORD"
```

#### Method 3: NVS Storage

WiFi credentials are automatically saved to NVS after web configuration.

### Pin Configuration

#### SPI Interface Pins

Edit `main/fpga_spi.h`:

```c
#define PIN_CS   34  // Chip Select
#define PIN_MOSI 35  // Master Out Slave In
#define PIN_CLK  36  // Clock
#define PIN_MISO 37  // Master In Slave Out
```

#### Parallel Bus Pins

Edit `main/fpga_parallel.h`:

```c
// Data Bus (GPIO 16-23)
#define PIN_DATA_BASE 16
#define PIN_DATA_COUNT 8

// Address Bus (GPIO 4-11)
#define PIN_ADDR_BASE 4
#define PIN_ADDR_COUNT 8

// Control Signals (GPIO 10-13)
#define PIN_CS    10  // Chip Select
#define PIN_RD    11  // Read Enable
#define PIN_WR    12  // Write Enable
#define PIN_RDY   13  // Ready Signal
```

#### I2C Security Chip Pins

Edit `main/security.h`:

```c
#define PIN_SDA  8  // I2C Data
#define PIN_SCL  9  // I2C Clock
```

### Interface Configuration

Configure dual interface in `main/app_main.c`:

```c
fpga_service_config_t fpga_config = {
    .enable_spi = true,                    // Enable SPI interface
    .enable_parallel = true,               // Enable parallel bus
    .default_interface = FPGA_INTERFACE_PARALLEL  // Default interface
};

fpga_service_start_dual(&fpga_config);
```

### Build Configuration

Use `idf.py menuconfig` to configure:

- Partition table
- WiFi settings
- Log level
- FreeRTOS settings
- Memory optimization

---

## Hardware Connections

### SPI Interface Connections

```
ESP32-S3          FPGA
--------          ----
GPIO 34 (CS)  --> CS
GPIO 35 (MOSI) --> MOSI
GPIO 36 (CLK)  --> CLK
GPIO 37 (MISO) <-- MISO
GND           --> GND
3.3V           --> VCC (if needed)
```

### Parallel Bus Connections

```
ESP32-S3              FPGA
--------              ----
GPIO 16-23 (Data)  --> D0-D7
GPIO 4-11 (Addr)   --> A0-A7
GPIO 10 (CS)       --> CS
GPIO 11 (RD)       --> RD
GPIO 12 (WR)       --> WR
GPIO 13 (RDY)      <-- RDY
GND                --> GND
3.3V               --> VCC
```

### I2C Security Chip Connections

```
ESP32-S3          ATECC608A
--------          ---------
GPIO 8 (SDA)  --> SDA
GPIO 9 (SCL)  --> SCL
GND           --> GND
3.3V          --> VCC
```

### Power Requirements

- **ESP32-S3**: 3.3V, ~200-500mA (depending on WiFi usage)
- **FPGA**: Check FPGA board specifications
- **ATECC608A**: 3.3V, ~10mA

**Note**: Ensure proper power supply and decoupling capacitors.

---

## API Reference

### FPGA Service API

#### Initialization

```c
// Start FPGA service with dual interface
fpga_service_config_t config = {
    .enable_spi = true,
    .enable_parallel = true,
    .default_interface = FPGA_INTERFACE_PARALLEL
};
fpga_service_start_dual(&config);
```

#### Interface Management

```c
// Switch to SPI interface
esp_err_t fpga_switch_interface(FPGA_INTERFACE_SPI);

// Switch to parallel interface
esp_err_t fpga_switch_interface(FPGA_INTERFACE_PARALLEL);

// Get current interface
fpga_interface_t current = fpga_current_interface();
```

#### Authentication

```c
// Perform handshake
esp_err_t ret = fpga_handshake();
if (ret == ESP_OK) {
    // Handshake successful
}

// Check authentication status
bool authenticated = fpga_is_authenticated();
```

#### Basic Operations

```c
// Ping FPGA
esp_err_t fpga_ping(void);

// Read status
uint8_t status;
esp_err_t ret = fpga_status_read(&status);
```

#### Signal Processing

```c
// Run FIR filter
uint8_t *result = NULL;
uint16_t result_len = 0;
esp_err_t ret = fpga_fir_run(input_data, input_len, &result, &result_len);
if (ret == ESP_OK && result != NULL) {
    // Process result
    free(result);  // Don't forget to free!
}

// Run FFT
uint8_t *fft_result = NULL;
uint16_t fft_len = 0;
esp_err_t ret = fpga_fft_run(input_data, input_len, &fft_result, &fft_len);
if (ret == ESP_OK && fft_result != NULL) {
    // Process FFT result
    free(fft_result);
}
```

#### AI/ML Operations

```c
// Load neural network weights
esp_err_t fpga_load_weights(const uint8_t *chunk, uint16_t len, uint16_t fragment);

// Read computation result
uint8_t *result = NULL;
uint16_t result_len = 0;
esp_err_t ret = fpga_read_result(&result, &result_len);
if (ret == ESP_OK && result != NULL) {
    free(result);
}
```

### WiFi Manager API

#### Initialization

```c
// Initialize WiFi manager (starts in AP mode)
wifi_manager_init();
```

#### Connection Management

```c
// Check connection status
bool connected = wifi_is_connected();
bool ap_mode = wifi_is_ap_mode();

// Connect to network
esp_err_t ret = wifi_connect("SSID", "password");

// Wait for connection (blocking)
wifi_wait_connected();
```

#### Network Scanning

```c
wifi_ap_record_t *ap_list = NULL;
uint16_t ap_count = 0;
esp_err_t ret = wifi_scan(&ap_list, &ap_count);
if (ret == ESP_OK) {
    for (int i = 0; i < ap_count; i++) {
        ESP_LOGI(TAG, "Found: %s (RSSI: %d)", ap_list[i].ssid, ap_list[i].rssi);
    }
    free(ap_list);
}
```

#### Credential Management

```c
// Save credentials
wifi_save_credentials("SSID", "password");

// Load credentials
char ssid[32], password[64];
esp_err_t ret = wifi_load_credentials(ssid, sizeof(ssid), password, sizeof(password));
```

### Web Server API

#### Initialization

```c
// Start web server
web_server_start();
```

#### WebSocket Broadcasting

```c
// Broadcast data to all clients
websocket_broadcast_data("fft", fft_data, fft_len);

// Broadcast status update
websocket_broadcast_status();
```

### AI Inference API

#### Initialization

```c
// Initialize AI module
esp_err_t ret = ai_init();
```

#### Model Management

```c
// Load model weights
esp_err_t ret = ai_load_model(AI_MODEL_MNIST, weights, weight_size);

// Get model info
cJSON *info = ai_get_model_info();
if (info != NULL) {
    // Use info
    cJSON_Delete(info);
}
```

#### Inference

```c
// Run inference
float *output = NULL;
size_t output_len = 0;
esp_err_t ret = ai_inference(input_data, input_len, &output, &output_len);
if (ret == ESP_OK && output != NULL) {
    // Process output probabilities
    ai_print_predictions(output, output_len, 5);  // Top 5
    free(output);
}
```

### Security API

```c
// Initialize security module
security_init();

// Generate HMAC (used internally by FPGA protocol)
// See security.h for available functions
```

---

## Web Interface

### Accessing the Dashboard

1. **In AP Mode**: `http://192.168.4.1/`
2. **In Station Mode**: `http://<device-ip>/` (check serial monitor for IP)

### WebSocket Connection

```javascript
const ws = new WebSocket('ws://<device-ip>/ws');

ws.onmessage = (event) => {
    const data = JSON.parse(event.data);
    console.log('Received:', data);
};
```

### API Endpoints

#### HTTP Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/` | Web dashboard |
| GET | `/api/status` | System status (JSON) |
| GET | `/api/metrics` | System metrics (JSON) |
| POST | `/api/handshake` | Trigger FPGA handshake |
| POST | `/api/ping` | Ping FPGA |
| POST | `/api/fir` | Run FIR filter (JSON body: `{"data": [1,2,3,...]}`) |
| POST | `/api/fft` | Run FFT (JSON body: `{"data": [1,2,3,...]}`) |
| POST | `/api/weights` | Load NN weights (JSON body: `{"chunk": [...], "fragment": 0}`) |
| GET | `/api/ai/info` | Get AI model info (JSON) |
| POST | `/api/ai/load` | Load AI model (JSON body: `{"type": "mnist", "weights": [...]}`) |
| POST | `/api/ai/inference` | Run inference (JSON body: `{"input": [...]}`) |

#### WebSocket Endpoints

| Endpoint | Description |
|----------|-------------|
| `/ws` | WebSocket streaming (receives real-time data) |

### WebSocket Message Format

```json
{
    "type": "fft|status|metrics",
    "data": [...],
    "timestamp": 1234567890
}
```

### Example API Usage

#### Run FFT via HTTP

```bash
curl -X POST http://192.168.1.100/api/fft \
  -H "Content-Type: application/json" \
  -d '{"data": [128, 129, 130, ...]}'
```

#### Get Status

```bash
curl http://192.168.1.100/api/status
```

---

## Usage Examples

### Example 1: Basic FPGA Communication

```c
#include "fpga_service.h"

void example_basic_communication(void) {
    // Initialize
    fpga_service_config_t config = {
        .enable_spi = true,
        .enable_parallel = true,
        .default_interface = FPGA_INTERFACE_PARALLEL
    };
    fpga_service_start_dual(&config);
    
    // Handshake
    if (fpga_handshake() == ESP_OK) {
        ESP_LOGI(TAG, "FPGA authenticated");
        
        // Ping
        if (fpga_ping() == ESP_OK) {
            ESP_LOGI(TAG, "FPGA responding");
        }
    }
}
```

### Example 2: Signal Processing

```c
#include "fpga_service.h"

void example_signal_processing(void) {
    // Generate test signal
    uint8_t signal[128];
    for (int i = 0; i < 128; i++) {
        signal[i] = (uint8_t)(127.5 * (1.0 + sin(2.0 * M_PI * i / 128.0)));
    }
    
    // Switch to SPI for high-speed processing
    fpga_switch_interface(FPGA_INTERFACE_SPI);
    
    // Run FFT
    uint8_t *fft_result = NULL;
    uint16_t fft_len = 0;
    if (fpga_fft_run(signal, 128, &fft_result, &fft_len) == ESP_OK) {
        ESP_LOGI(TAG, "FFT result: %d bytes", fft_len);
        // Process fft_result...
        free(fft_result);
    }
}
```

### Example 3: AI Inference

```c
#include "ai_inference.h"

void example_ai_inference(void) {
    // Initialize
    ai_init();
    
    // Load model (weights should be prepared)
    uint8_t weights[1024];  // Example weights
    // ... load weights from file or network ...
    ai_load_model(AI_MODEL_MNIST, weights, sizeof(weights));
    
    // Run inference
    uint8_t input[784];  // 28x28 MNIST image
    // ... prepare input ...
    
    float *output = NULL;
    size_t output_len = 0;
    if (ai_inference(input, sizeof(input), &output, &output_len) == ESP_OK) {
        ai_print_predictions(output, output_len, 5);
        free(output);
    }
}
```

### Example 4: WebSocket Client (JavaScript)

```javascript
// Connect to WebSocket
const ws = new WebSocket('ws://192.168.1.100/ws');

ws.onopen = () => {
    console.log('Connected to SEIN-IoT');
};

ws.onmessage = (event) => {
    const msg = JSON.parse(event.data);
    
    switch(msg.type) {
        case 'fft':
            // Update FFT visualization
            updateFFTChart(msg.data);
            break;
        case 'status':
            // Update status display
            updateStatus(msg.data);
            break;
    }
};

// Send command via HTTP
async function runFFT(data) {
    const response = await fetch('http://192.168.1.100/api/fft', {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({data: data})
    });
    return await response.json();
}
```

---

## Security

### Authentication Protocol

The platform uses **HMAC-SHA256** for FPGA authentication:

1. **Challenge-Response Handshake**
   - ESP32 generates random challenge
   - FPGA computes HMAC-SHA256(challenge, shared_key)
   - ESP32 verifies response

2. **Data Integrity**
   - All frames include CRC16-CCITT checksum
   - Frames are rejected if checksum fails

3. **Shared Key**
   - Default: Hardcoded in `fpga_proto.c`
   - Production: Should use ATECC608A for secure storage

### ATECC608A Integration

The security module provides:

- Secure key storage
- Hardware cryptographic operations
- Tamper detection (if configured)

**Note**: ATECC608A is optional. The system works without it using software HMAC.

### Security Best Practices

1. **Change Default Keys**: Modify shared key in production
2. **Use ATECC608A**: For production deployments
3. **Enable HTTPS**: For web interface (requires additional configuration)
4. **WiFi Security**: Use WPA2/WPA3 for WiFi networks
5. **Regular Updates**: Keep firmware updated

---

## Troubleshooting

### Build Issues

#### Error: "idf.py not found"

**Solution**: Activate ESP-IDF environment
```bash
# Windows
C:\Espressif\frameworks\esp-idf-v5.5.1\export.bat

# Linux/macOS
. $HOME/esp/esp-idf/export.sh
```

#### Error: "CMake not found"

**Solution**: Install CMake or ensure it's in PATH
```bash
# Windows: Use ESP-IDF installer
# Linux: sudo apt-get install cmake
# macOS: brew install cmake
```

#### Error: Python dependency issues

**Solution**: Reinstall ESP-IDF Python environment
```bash
cd $IDF_PATH
./install.sh esp32s3
```

### Runtime Issues

#### FPGA Handshake Fails

**Possible Causes**:
1. FPGA not powered or connected
2. Wrong pin configuration
3. Incorrect shared key
4. Interface mismatch

**Solutions**:
1. Check power and connections
2. Verify pin definitions in headers
3. Ensure shared key matches FPGA
4. Check interface selection (SPI vs Parallel)

#### WiFi Connection Fails

**Possible Causes**:
1. Wrong credentials
2. Network not in range
3. WiFi driver issues

**Solutions**:
1. Use web interface to reconfigure
2. Check signal strength
3. Check serial monitor for error messages

#### Web Server Not Accessible

**Possible Causes**:
1. WiFi not connected
2. Wrong IP address
3. Firewall blocking

**Solutions**:
1. Check WiFi connection status
2. Get IP from serial monitor
3. Check network settings

### Debugging

#### Enable Debug Logging

Edit `sdkconfig` or use `idf.py menuconfig`:
```
Component config → Log output → Default log verbosity → Debug
```

#### Serial Monitor

```bash
idf.py monitor
# Or with specific port
idf.py -p COM3 monitor
```

#### Common Log Messages

- `FPGA handshake successful` - Authentication OK
- `WiFi connected` - Station mode connected
- `Web server started` - HTTP server ready
- `Streaming task started` - FFT streaming active

---

## Development Guide

### Project Structure

```
seiniot/
├── CMakeLists.txt              # Root CMake config
├── sdkconfig.defaults          # Default ESP-IDF config
├── main/
│   ├── CMakeLists.txt          # Component registration
│   ├── app_main.c              # Application entry
│   ├── fpga_*.c/h              # FPGA communication
│   ├── wifi_manager.c/h        # WiFi management
│   ├── web_server.c/h          # Web interface
│   ├── streaming_task.c/h     # Real-time streaming
│   ├── ai_inference.c/h        # AI/ML inference
│   └── security.c/h           # Security module
└── build/                      # Build output
```

### Adding New Features

#### 1. Add New FPGA Command

Edit `main/fpga_service.h`:
```c
typedef enum {
    // ... existing commands ...
    FPGA_REQ_NEW_COMMAND,
} fpga_req_type_t;
```

Edit `main/fpga_service.c`:
```c
esp_err_t fpga_new_command(const uint8_t *data, size_t len) {
    // Implementation
}
```

#### 2. Add New API Endpoint

Edit `main/web_server.c`:
```c
static esp_err_t api_new_endpoint_handler(httpd_req_t *req) {
    // Handle request
    return ESP_OK;
}

// Register in URI handlers
{
    .uri = "/api/new",
    .method = HTTP_POST,
    .handler = api_new_endpoint_handler,
}
```

#### 3. Add New Task

In `app_main.c`:
```c
void new_task(void *pvParameters) {
    while (1) {
        // Task logic
        vTaskDelay(pdMS_TO_TICKS(1000));
    }
}

// In app_main():
xTaskCreate(new_task, "new_task", 4096, NULL, 5, NULL);
```

### Code Style

Follow ESP-IDF coding standards:

- Use `ESP_LOGI`, `ESP_LOGW`, `ESP_LOGE` for logging
- Return `esp_err_t` for error codes
- Use FreeRTOS types (`TickType_t`, `TaskHandle_t`, etc.)
- Document functions with Doxygen-style comments

### Testing

#### Unit Testing

Create test files in `test/` directory:
```c
#include "unity.h"
#include "fpga_service.h"

void test_fpga_handshake(void) {
    TEST_ASSERT_EQUAL(ESP_OK, fpga_handshake());
}
```

#### Integration Testing

1. Flash firmware
2. Connect hardware
3. Run test scripts
4. Verify via web interface

---

## Performance & Optimization

### Memory Optimization

- **Heap Usage**: Monitor with `esp_get_free_heap_size()`
- **Stack Sizes**: Adjust task stack sizes based on usage
- **Buffer Sizes**: Optimize buffer sizes for your use case

### Speed Optimization

- **SPI Speed**: Increase SPI clock if FPGA supports it
- **DMA**: Already enabled for SPI transfers
- **Task Priorities**: Adjust based on real-time requirements
- **Interface Selection**: Use SPI for data, parallel for control

### Power Optimization

- **WiFi Power Save**: Enable in `menuconfig`
- **CPU Frequency**: Reduce if not needed
- **Sleep Modes**: Implement deep sleep for battery operation

### Monitoring

Use health monitor task output:
```
=== System Health ===
Free heap: 234567 bytes
Min free heap: 123456 bytes
Uptime: 3600 seconds
FPGA authenticated: Yes
WiFi connected: Yes
```

---

## Appendix

### GPIO Pin Summary

| Function | GPIO Pins | Notes |
|----------|-----------|-------|
| SPI CS | 34 | Chip Select |
| SPI MOSI | 35 | Master Out |
| SPI CLK | 36 | Clock |
| SPI MISO | 37 | Master In |
| Parallel Data | 16-23 | 8-bit data bus |
| Parallel Address | 4-11 | 8-bit address bus |
| Parallel CS | 10 | Chip Select |
| Parallel RD | 11 | Read Enable |
| Parallel WR | 12 | Write Enable |
| Parallel RDY | 13 | Ready Signal |
| I2C SDA | 8 | Security chip |
| I2C SCL | 9 | Security chip |

### Error Codes

Common `esp_err_t` values:

- `ESP_OK` (0) - Success
- `ESP_ERR_INVALID_ARG` - Invalid argument
- `ESP_ERR_INVALID_STATE` - Invalid state
- `ESP_ERR_NOT_FOUND` - Not found
- `ESP_ERR_TIMEOUT` - Operation timeout
- `ESP_FAIL` - Generic failure

### Resources

- **ESP-IDF Documentation**: https://docs.espressif.com/projects/esp-idf/
- **ESP32-S3 Datasheet**: https://www.espressif.com/sites/default/files/documentation/
- **FreeRTOS Documentation**: https://www.freertos.org/

### Support

For issues and questions:
1. Check this documentation
2. Review serial monitor logs
3. Check ESP-IDF documentation
4. Review code comments

---

**Document Version**: 1.0  
**Last Updated**: 2025-11-29  
**Platform Version**: ESP-IDF v5.5.1


