# Serial Monitor Guide - Correct Commands

## Issue Explanation

**`esptool` does NOT have a `monitor` command!**

- **`esptool`** = Flashing tool only
- **`idf_monitor`** or **`idf.py monitor`** = Serial monitor tool

These are **two different tools**.

---

## Correct Commands for COM9

### 1. Flash Only (using esptool)

```cmd
python -m esptool --chip esp32s3 --port COM9 write_flash 0x10000 build\sein-iot.bin
```

### 2. Monitor Only (using idf_monitor)

```cmd
python -m idf_monitor --port COM9
```

Or using idf.py:
```cmd
idf.py -p COM9 monitor
```

### 3. Flash + Monitor (using idf.py - Recommended)

```cmd
idf.py -p COM9 flash monitor
```

This does both: flashes first, then starts monitor automatically.

---

## Using ESP-IDF Python Environment

If you're using ESP-IDF, use the Python from ESP-IDF environment:

```cmd
REM Set environment
set IDF_PATH=C:\Espressif\frameworks\esp-idf-v5.5.1
set IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.14_env
set PYTHON=%IDF_PYTHON_ENV_PATH%\Scripts\python.exe

REM Monitor
%PYTHON% -m idf_monitor --port COM9

REM Or use idf.py
%PYTHON% C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM9 monitor
```

---

## Alternative: Using idf_wrapper.py

```cmd
python idf_wrapper.py -p COM9 flash monitor
```

This will:
1. Flash the firmware
2. Start the monitor automatically

---

## Quick Reference

| Task | Command |
|------|---------|
| **Flash only** | `python -m esptool --chip esp32s3 --port COM9 write_flash 0x10000 build\sein-iot.bin` |
| **Monitor only** | `python -m idf_monitor --port COM9` |
| **Flash + Monitor** | `idf.py -p COM9 flash monitor` |
| **Monitor (idf.py)** | `idf.py -p COM9 monitor` |

---

## Exit Monitor

Press **`Ctrl+]`** to exit the monitor.

---

## Troubleshooting

### Error: "No module named 'idf_monitor'"

**Solution**: Use `idf.py monitor` instead:
```cmd
idf.py -p COM9 monitor
```

Or activate ESP-IDF environment first:
```cmd
C:\Espressif\frameworks\esp-idf-v5.5.1\export.bat
idf.py -p COM9 monitor
```

### Error: "idf.py not found"

**Solution**: Activate ESP-IDF environment or use full path:
```cmd
C:\Espressif\python_env\idf5.5_py3.14_env\Scripts\python.exe C:\Espressif\frameworks\esp-idf-v5.5.1\tools\idf.py -p COM9 monitor
```

---

## Summary

**For COM9:**

1. **Flash**: `python -m esptool --chip esp32s3 --port COM9 write_flash 0x10000 build\sein-iot.bin`
2. **Monitor**: `idf.py -p COM9 monitor`
3. **Both**: `idf.py -p COM9 flash monitor` ⭐ (Recommended)

