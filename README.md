# SEIN-IoT: ESP32-S3 + FPGA IoT Platform with AI Inference

## 📋 Project Overview

**SEIN-IoT** is a complete embedded IoT platform that combines the **ESP32-S3 microcontroller** with an **FPGA** for hardware-accelerated signal processing and AI inference. The platform provides real-time data streaming, web-based control, and secure communication, all built using the **ESP-IDF framework**.

### 🎯 Key Features

- **Dual Interface Support**: Both **SPI** (high-speed) and **8-bit parallel bus** (register-based control) for flexible FPGA communication
- **Real-time Processing**: Hardware-accelerated FFT, FIR filtering, and AI inference
- **Web Dashboard**: Interactive web interface with live data visualization
- **IoT Connectivity**: WiFi, MQTT telemetry, and WebSocket streaming
- **Security**: HMAC authentication, hardware crypto chip support

## 🚀 Quick Start

### Prerequisites

- ESP-IDF v5.0 or later
- ESP32-S3 development board
- FPGA board (connected via SPI and/or parallel bus)
- ATECC608A security chip (optional, for hardware security)

### Build and Flash

```bash
# Set target
idf.py set-target esp32s3

# Configure (optional)
idf.py menuconfig

# Build
idf.py build

# Flash and monitor
idf.py flash monitor
```

### Configuration

1. **WiFi Settings**: Edit `main/wifi_manager.c` and set your SSID and password:
   ```c
   #define WIFI_SSID "YOUR_SSID"
   #define WIFI_PASS "YOUR_PASSWORD"
   ```

2. **MQTT Broker**: Edit `main/mqtt_client.c` and set your broker URI:
   ```c
   #define MQTT_BROKER_URI "mqtt://192.168.1.100:1883"
   ```

3. **Pin Configuration**: Edit pin definitions in:
   - `main/fpga_spi.h` - SPI pins for FPGA (MOSI, MISO, CLK, CS)
   - `main/fpga_parallel.h` - Parallel bus pins (Data, Address, Control signals)
   - `main/security.h` - I2C pins for ATECC608A

4. **Interface Selection**: Configure dual interface in `main/app_main.c`:
   ```c
   fpga_service_config_t config = {
       .enable_spi = true,           // Enable SPI interface
       .enable_parallel = true,       // Enable parallel bus
       .default_interface = FPGA_INTERFACE_PARALLEL  // Default interface
   };
   ```

## 📁 Project Structure

```
sein-iot/
├── CMakeLists.txt              # Root project config
├── sdkconfig.defaults          # Default ESP-IDF configuration
├── README.md                   # This file
├── BUILD_INSTRUCTIONS.md       # Build and flash guide
├── DUAL_INTERFACE_GUIDE.md    # Dual interface usage guide
├── main/
│   ├── CMakeLists.txt          # Component registration
│   ├── app_main.c              # Application entry point
│   ├── fpga_spi.h/c            # SPI driver for FPGA
│   ├── fpga_parallel.h/c       # 8-bit parallel bus driver
│   ├── fpga_interface.h/c      # Unified interface router
│   ├── fpga_config.h/c         # FPGA configuration (parallel)
│   ├── fpga_proto.h/c          # FPGA protocol layer
│   ├── fpga_service.h/c        # FPGA service layer (dual interface)
│   ├── security.h/c            # ATECC608A security module
│   ├── wifi_manager.h/c        # WiFi station mode
│   ├── mqtt_client.h/c         # MQTT telemetry
│   ├── web_server.h/c          # HTTP + WebSocket server
│   ├── streaming_task.h/c      # Real-time FFT streaming
│   ├── ai_inference.h/c        # AI/ML inference
│   └── dashboard_html.h        # Embedded web dashboard
└── .gitignore
```

## 🌐 Web Dashboard

After flashing and connecting to WiFi, access the web dashboard at:
- **HTTP**: `http://<device-ip>/`
- **WebSocket**: `ws://<device-ip>/ws`

The dashboard provides:
- Real-time FFT visualization
- Signal processing controls
- AI inference interface
- System metrics and status
- Live data streaming

## 📡 API Endpoints

- `GET /` - Web dashboard
- `GET /api/status` - System status
- `POST /api/handshake` - FPGA handshake
- `POST /api/ping` - Ping FPGA
- `POST /api/fir` - Run FIR filter
- `POST /api/fft` - Run FFT analysis
- `POST /api/weights` - Load NN weights
- `GET /api/metrics` - System metrics
- `POST /api/ai/load` - Load AI model
- `POST /api/ai/inference` - Run inference
- `GET /api/ai/info` - Get model info
- `WS /ws` - WebSocket streaming

## 🔧 Features

### Communication Interfaces
- ✅ **Dual Interface Support**: SPI (high-speed) + Parallel bus (register-based)
- ✅ **Dynamic Interface Switching**: Switch between SPI and parallel at runtime
- ✅ **SPI Interface**: 10 MHz, DMA-accelerated, best for data streaming
- ✅ **Parallel Bus**: 8-bit data/address, register map, best for control

### Core Functionality
- ✅ Secure FPGA communication (HMAC authentication)
- ✅ Real-time FFT streaming (10 Hz)
- ✅ Web-based control interface
- ✅ MQTT telemetry
- ✅ AI/ML inference support
- ✅ Hardware security (ATECC608A)
- ✅ Robust error handling
- ✅ Modular architecture

### GPIO Pin Allocation
- **SPI**: GPIO 34-37 (CS, MOSI, CLK, MISO)
- **Parallel Bus**: GPIO 4-23 (Address, Data, Control)
- **I2C (Security)**: GPIO 8-9 (SDA, SCL)

## 📚 Documentation

- **README.md** (this file) - Project overview and quick start
- **DOCUMENTATION.md** - **Complete comprehensive documentation** (architecture, API reference, examples, troubleshooting)
- **QUICK_REFERENCE.md** - Quick reference guide for common commands and code snippets
- **BUILD_INSTRUCTIONS.md** - Detailed build and flash instructions
- **DUAL_INTERFACE_GUIDE.md** - Complete guide for dual interface usage

For detailed architecture, API reference, usage examples, and troubleshooting, see **DOCUMENTATION.md**.

## 🔐 Security

The platform uses:
- **HMAC-SHA256** for FPGA authentication
- **CRC16-CCITT** for data integrity
- **ATECC608A** hardware crypto chip (optional)
- **Challenge-response** handshake protocol

## 🔌 Dual Interface Architecture

The platform supports **two communication interfaces** with the FPGA:

### SPI Interface (High-Speed)
- **Use for**: FFT, FIR filtering, AI inference, large data transfers
- **Speed**: 10 MHz clock, ~1.25 MB/s theoretical throughput
- **Features**: DMA support, frame-based protocol with CRC

### Parallel Bus (Register-Based)
- **Use for**: Configuration, status polling, register access, control
- **Features**: 8-bit data bus, 8-bit address (256 registers), direct register access
- **GPIO**: Data (16-23), Address (4-11), Control (10-13)

### Interface Selection
```c
// Use parallel for control
fpga_switch_interface(FPGA_INTERFACE_PARALLEL);
fpga_config_get_status(&status);

// Switch to SPI for high-speed data
fpga_switch_interface(FPGA_INTERFACE_SPI);
fpga_fft_run(samples, 128, &output, &len);
```

See **DUAL_INTERFACE_GUIDE.md** for complete usage examples.

## 📝 License

This project is provided as-is for educational and development purposes.

## 🤝 Contributing

Contributions are welcome! Please ensure code follows ESP-IDF coding standards and includes appropriate documentation.

