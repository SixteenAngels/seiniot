# SEIN-IoT: ESP32-S3 + FPGA Board Connection Tutorial

## 📋 Overview

This tutorial explains how to connect the **ESP32-S3** microcontroller board to your **FPGA board** for the SEIN-IoT platform. The platform supports **dual interface** communication: SPI (high-speed) and Parallel Bus (register-based control).

---

## 🔌 Connection Diagram

```
┌─────────────────────────────────────────────────────────┐
│                    ESP32-S3 Board                        │
│                                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  SPI Interface (High-Speed Data Transfer)       │   │
│  │  GPIO 34: CS   (Chip Select)                    │   │
│  │  GPIO 35: MOSI (Master Out Slave In)            │   │
│  │  GPIO 36: CLK  (Clock)                          │   │
│  │  GPIO 37: MISO (Master In Slave Out)            │   │
│  └─────────────────────────────────────────────────┘   │
│                                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  Parallel Bus (Register-Based Control)         │   │
│  │  GPIO 4-11:  Address Bus (A0-A7)               │   │
│  │  GPIO 16-23: Data Bus (D0-D7)                  │   │
│  │  GPIO 10:    WR_EN (Write Enable)              │   │
│  │  GPIO 11:    RD_EN (Read Enable)                │   │
│  │  GPIO 12:    READY (FPGA Ready Signal)          │   │
│  │  GPIO 13:    IRQ  (FPGA Interrupt)              │   │
│  └─────────────────────────────────────────────────┘   │
│                                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  Power & Ground                                │   │
│  │  3.3V: Power Supply                             │   │
│  │  GND:  Common Ground                            │   │
│  └─────────────────────────────────────────────────┘   │
└───────────────────────────────────────────────────────────┘
                            │
                            │ Wires
                            │
                            ▼
┌─────────────────────────────────────────────────────────┐
│                    FPGA Board                            │
│                                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  SPI Interface                                  │   │
│  │  CS, MOSI, CLK, MISO                            │   │
│  └─────────────────────────────────────────────────┘   │
│                                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  Parallel Bus Interface                         │   │
│  │  Address Lines (8-bit)                         │   │
│  │  Data Lines (8-bit, bidirectional)              │   │
│  │  Control Signals (WR_EN, RD_EN)                │   │
│  │  Status Signals (READY, IRQ)                   │   │
│  └─────────────────────────────────────────────────┘   │
│                                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  Power Supply                                   │   │
│  │  3.3V, GND                                      │   │
│  └─────────────────────────────────────────────────┘   │
└───────────────────────────────────────────────────────────┘
```

---

## 📍 Pin Connections

### 1. SPI Interface (High-Speed Data Transfer)

**Use for:** FFT operations, FIR filtering, AI inference, large data transfers

| ESP32-S3 GPIO | Signal Name | FPGA Board Pin | Description |
|---------------|-------------|----------------|-------------|
| **GPIO 34** | CS (Chip Select) | CS | Active low chip select |
| **GPIO 35** | MOSI | MOSI/SDI | Master Out Slave In (data to FPGA) |
| **GPIO 36** | CLK | CLK/SCK | Serial Clock (10 MHz) |
| **GPIO 37** | MISO | MISO/SDO | Master In Slave Out (data from FPGA) |

**Note:** SPI operates at **10 MHz** with **SPI Mode 0**.

---

### 2. Parallel Bus Interface (Register-Based Control)

**Use for:** Configuration, status polling, register access, control operations

#### Address Bus (8-bit addressing, 256 registers)
| ESP32-S3 GPIO | Signal Name | FPGA Board Pin | Description |
|---------------|-------------|----------------|-------------|
| **GPIO 4** | A0 | A0 | Address bit 0 (LSB) |
| **GPIO 5** | A1 | A1 | Address bit 1 |
| **GPIO 6** | A2 | A2 | Address bit 2 |
| **GPIO 7** | A3 | A3 | Address bit 3 |
| **GPIO 8** | A4 | A4 | Address bit 4 (⚠️ Also used for I2C SDA if ATECC608A present) |
| **GPIO 9** | A5 | A5 | Address bit 5 (⚠️ Also used for I2C SCL if ATECC608A present) |
| **GPIO 10** | A6 | A6 | Address bit 6 (⚠️ Also used for WR_EN control signal) |
| **GPIO 11** | A7 | A7 | Address bit 7 (MSB) (⚠️ Also used for RD_EN control signal) |

**⚠️ Note:** GPIO 8-11 are **multiplexed** (shared with other functions). The firmware automatically handles switching between address bus and control/I2C functions.

#### Data Bus (8-bit bidirectional)
| ESP32-S3 GPIO | Signal Name | FPGA Board Pin | Description |
|---------------|-------------|----------------|-------------|
| **GPIO 16** | D0 | D0 | Data bit 0 (LSB) |
| **GPIO 17** | D1 | D1 | Data bit 1 |
| **GPIO 18** | D2 | D2 | Data bit 2 |
| **GPIO 19** | D3 | D3 | Data bit 3 |
| **GPIO 20** | D4 | D4 | Data bit 4 |
| **GPIO 21** | D5 | D5 | Data bit 5 |
| **GPIO 22** | D6 | D6 | Data bit 6 |
| **GPIO 23** | D7 | D7 | Data bit 7 (MSB) |

#### Control Signals
| ESP32-S3 GPIO | Signal Name | FPGA Board Pin | Description |
|---------------|-------------|----------------|-------------|
| **GPIO 10** | WR_EN | WR_EN | Write Enable (active low) ⚠️ Multiplexed with A6 |
| **GPIO 11** | RD_EN | RD_EN | Read Enable (active low) ⚠️ Multiplexed with A7 |

#### Status Signals
| ESP32-S3 GPIO | Signal Name | FPGA Board Pin | Description |
|---------------|-------------|----------------|-------------|
| **GPIO 12** | READY | READY | FPGA Ready signal (input, pull-up) |
| **GPIO 13** | IRQ | IRQ | FPGA Interrupt signal (input, pull-up) |

**Note:** 
- Control signals are **active low** (0 = active, 1 = inactive)
- READY and IRQ have **internal pull-up resistors** enabled
- Data bus is **bidirectional** (can be input or output)

---

### 3. Power Connections

| ESP32-S3 Pin | FPGA Board Pin | Description |
|--------------|----------------|-------------|
| **3.3V** | VCC/3.3V | Power supply (3.3V) |
| **GND** | GND | Common ground |

**⚠️ Important:**
- Ensure both boards share a **common ground**
- Use appropriate power supply (check FPGA board requirements)
- Verify voltage levels match (3.3V logic)

---

## 🔧 Step-by-Step Connection Guide

### Step 1: Power Off Both Boards
- Disconnect power from ESP32-S3
- Disconnect power from FPGA board
- **Always connect wires when boards are powered off**

### Step 2: Connect Ground (GND)
- Connect **ESP32-S3 GND** to **FPGA board GND**
- This is the most important connection - ensures proper signal levels

### Step 3: Connect SPI Interface (Optional but Recommended)
1. Connect **GPIO 34 (CS)** → FPGA **CS**
2. Connect **GPIO 35 (MOSI)** → FPGA **MOSI/SDI**
3. Connect **GPIO 36 (CLK)** → FPGA **CLK/SCK**
4. Connect **GPIO 37 (MISO)** → FPGA **MISO/SDO**

**Note:** SPI is used for high-speed data transfer (FFT, FIR, AI inference)

### Step 4: Connect Parallel Bus Interface
1. **Address Bus (8 lines):**
   - GPIO 4 → FPGA A0
   - GPIO 5 → FPGA A1
   - GPIO 6 → FPGA A2
   - GPIO 7 → FPGA A3
   - GPIO 8 → FPGA A4
   - GPIO 9 → FPGA A5
   - GPIO 10 → FPGA A6
   - GPIO 11 → FPGA A7

2. **Data Bus (8 lines):**
   - GPIO 16 → FPGA D0
   - GPIO 17 → FPGA D1
   - GPIO 18 → FPGA D2
   - GPIO 19 → FPGA D3
   - GPIO 20 → FPGA D4
   - GPIO 21 → FPGA D5
   - GPIO 22 → FPGA D6
   - GPIO 23 → FPGA D7

3. **Control Signals:**
   - GPIO 10 → FPGA WR_EN (Write Enable) ⚠️ Shared with A6
   - GPIO 11 → FPGA RD_EN (Read Enable) ⚠️ Shared with A7

4. **Status Signals:**
   - GPIO 12 → FPGA READY (FPGA Ready signal)
   - GPIO 13 → FPGA IRQ (FPGA Interrupt)

**⚠️ Note:** GPIO 10 and 11 are used for both Address bits (A6, A7) AND control signals (WR_EN, RD_EN). This is a **multiplexed design** - the firmware handles the switching automatically.

### Step 5: Connect Power
- Connect **ESP32-S3 3.3V** → FPGA **VCC/3.3V** (if FPGA uses 3.3V)
- **OR** use separate power supply for FPGA (ensure common GND)

### Step 6: Verify Connections
- Double-check all connections
- Ensure no loose wires
- Verify ground connection is solid

---

## ⚡ Power-On Sequence

1. **Power on FPGA board first** (if using separate supply)
2. **Wait 1-2 seconds** for FPGA to initialize
3. **Power on ESP32-S3**
4. **Monitor serial output** (115200 baud) to verify connection

---

## 🔍 Verification Steps

### 1. Check Serial Monitor
After powering on, check the serial monitor for:
```
I (xxxx) FPGA_INTERFACE: Initializing FPGA interfaces
I (xxxx) fpga_spi: FPGA SPI initialized (10 MHz)
I (xxxx) FPGA_PARALLEL: Parallel bus initialized successfully
I (xxxx) FPGA_CONFIG: Initializing FPGA configuration
I (xxxx) FPGA_CONFIG: Resetting FPGA
I (xxxx) app_main: FPGA handshake successful
I (xxxx) app_main: FPGA is ready! FPGA features are now available via web interface.
```

### 2. Check Web Interface
1. Connect to WiFi (either AP mode or STA mode)
2. Open web dashboard: `http://<device-ip>/`
3. Check FPGA status - should show "FPGA authenticated: Yes"

### 3. Test FPGA Communication
Use the web interface to:
- Perform FPGA handshake
- Run FPGA ping
- Execute FFT operation
- Check FPGA status

---

## ⚠️ Troubleshooting

### Problem: "FPGA service not initialized"
**Solution:**
- Check SPI connections (GPIO 34, 35, 36, 37)
- Verify FPGA board is powered on
- Check serial monitor for initialization errors

### Problem: "SPI DMA channel error"
**Solution:**
- This is a known ESP32-S3 limitation
- The firmware will attempt to use auto-allocated DMA channel
- If error persists, check SPI pin connections

### Problem: "FPGA handshake failed"
**Solution:**
- Verify all parallel bus connections (GPIO 4-23)
- Check READY signal (GPIO 12) - FPGA must assert READY
- Ensure FPGA board is properly powered
- Check FPGA firmware is loaded

### Problem: "Timeout waiting for READY signal"
**Solution:**
- Verify GPIO 12 (READY) connection
- Check FPGA board is powered and initialized
- Ensure FPGA firmware is running

### Problem: No FPGA features in web interface
**Solution:**
- FPGA must complete handshake successfully
- Check serial monitor for handshake status
- Verify FPGA board is connected and powered

---

## 📊 Signal Timing

### SPI Interface
- **Clock Speed:** 10 MHz
- **Mode:** SPI Mode 0 (CPOL=0, CPHA=0)
- **DMA:** Enabled for high-speed transfers

### Parallel Bus
- **Address Setup Time:** ~100ns
- **Data Valid Time:** ~50ns
- **Control Signal Pulse Width:** ~200ns
- **READY Timeout:** 100ms

---

## 🔐 Security (Optional)

If using ATECC608A security chip:
- **I2C Interface:** GPIO 8 (SDA), GPIO 9 (SCL)
- **I2C Address:** 0x60
- **I2C Speed:** 100 kHz
- **⚠️ Note:** GPIO 8 and 9 are **multiplexed** with parallel bus address (A4, A5)
- The firmware automatically handles switching between I2C and parallel bus functions
- **Connection:** Connect ATECC608A SDA to GPIO 8, SCL to GPIO 9 (same pins as A4, A5)

---

## 📝 Connection Checklist

- [ ] Ground (GND) connected
- [ ] SPI interface connected (4 wires: CS, MOSI, CLK, MISO)
- [ ] Parallel address bus connected (8 wires: A0-A7)
- [ ] Parallel data bus connected (8 wires: D0-D7)
- [ ] Control signals connected (WR_EN, RD_EN)
- [ ] Status signals connected (READY, IRQ)
- [ ] Power supply connected (3.3V, GND)
- [ ] All connections verified
- [ ] FPGA board powered on
- [ ] ESP32-S3 powered on
- [ ] Serial monitor shows successful initialization

---

## 🎯 Quick Reference

### Pin Summary
- **SPI:** GPIO 34 (CS), 35 (MOSI), 36 (CLK), 37 (MISO)
- **Parallel Address:** GPIO 4-11 (A0-A7)
- **Parallel Data:** GPIO 16-23 (D0-D7)
- **Control:** GPIO 10 (WR_EN), GPIO 11 (RD_EN)
- **Status:** GPIO 12 (READY), GPIO 13 (IRQ)
- **Power:** 3.3V, GND

### Interface Usage
- **SPI:** Use for FFT, FIR, AI inference, large data transfers
- **Parallel:** Use for configuration, status, register access, control

---

## 📚 Additional Resources

- **Project Documentation:** See `DOCUMENTATION.md`
- **Dual Interface Guide:** See `DUAL_INTERFACE_GUIDE.md`
- **Build Instructions:** See `BUILD_INSTRUCTIONS.md`
- **Web Dashboard:** Access at `http://<device-ip>/` after connection

---

## ✅ Success Indicators

When everything is connected correctly, you should see:
1. ✅ Serial monitor shows "FPGA handshake successful"
2. ✅ Web interface shows "FPGA authenticated: Yes"
3. ✅ FPGA operations (FFT, FIR) work via web interface
4. ✅ No timeout or connection errors in serial monitor

---

**Happy Connecting! 🚀**

