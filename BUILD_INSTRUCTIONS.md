# Build Instructions

## Prerequisites

1. **ESP-IDF v5.0+** installed and configured
2. **Python 3.8+** with pip
3. **ESP32-S3** development board
4. **USB cable** for flashing

## Setup ESP-IDF

```bash
# Clone ESP-IDF (if not already installed)
git clone --recursive https://github.com/espressif/esp-idf.git
cd esp-idf
./install.sh esp32s3

# Activate ESP-IDF environment
. ./export.sh
```

## Build the Project

```bash
# Navigate to project directory
cd sein-iot

# Set target to ESP32-S3
idf.py set-target esp32s3

# Configure (optional - to customize settings)
idf.py menuconfig

# Build the project
idf.py build
```

## Flash and Monitor

```bash
# Flash to device
idf.py flash

# Monitor serial output
idf.py monitor

# Or both at once
idf.py flash monitor
```

## Configuration Before Building

### 1. WiFi Configuration

Edit `main/wifi_manager.c`:
```c
#define WIFI_SSID "YourWiFiSSID"
#define WIFI_PASS "YourWiFiPassword"
```

### 2. MQTT Broker (Optional)

Edit `main/mqtt_client.c`:
```c
#define MQTT_BROKER_URI "mqtt://192.168.1.100:1883"
#define MQTT_DEVICE_ID  "device001"
```

### 3. Pin Configuration

Edit `main/fpga_spi.h` for SPI pins:
```c
#define PIN_MOSI 35
#define PIN_MISO 37
#define PIN_CLK  36
#define PIN_CS   34
```

Edit `main/security.h` for I2C pins:
```c
#define PIN_SDA  8
#define PIN_SCL  9
```

## Troubleshooting

### Build Errors

- Ensure ESP-IDF is properly installed and activated
- Check that all dependencies are installed: `idf.py install`
- Clean build: `idf.py fullclean && idf.py build`

### Flash Errors

- Check USB cable connection
- Press BOOT button while flashing
- Check COM port: `idf.py flash --port COM3` (Windows) or `/dev/ttyUSB0` (Linux)

### Runtime Errors

- Check serial monitor for error messages
- Verify WiFi credentials are correct
- Ensure FPGA is connected and powered
- Check pin connections match configuration

## Next Steps

1. Flash the firmware
2. Connect to WiFi (check serial monitor for IP address)
3. Open web browser: `http://<device-ip>/`
4. Use the dashboard to interact with the platform

