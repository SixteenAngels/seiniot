# ESP-IDF Build System Explained

## How ESP-IDF Builds Firmware

### Important: Bootloader and Partition Table are SEPARATE files!

**ESP-IDF does NOT combine bootloader and partition table into the application .bin file by default.**

Instead, ESP-IDF builds **three separate binary files**:

1. **Bootloader**: `build/bootloader/bootloader.bin` (flashed at address 0x0)
2. **Partition Table**: `build/partition_table/partition-table.bin` (flashed at address 0x8000)
3. **Application**: `build/sein-iot.bin` (flashed at address 0x10000)

## Why Separate Files?

This is by design in ESP-IDF:

- **Bootloader** is independent and rarely changes
- **Partition Table** defines memory layout (can change)
- **Application** is your actual firmware (changes frequently)

Separating them allows:
- Faster development (only flash app during development)
- Independent updates
- Different flash addresses
- Better organization

## Flash Addresses

```
Flash Memory Layout:
┌─────────────────┐
│   0x0           │  Bootloader (~28KB)
├─────────────────┤
│   0x8000        │  Partition Table (4KB)
├─────────────────┤
│   0x10000       │  Application (your firmware)
│                 │  (can be several MB)
└─────────────────┘
```

## How `idf.py flash` Works

When you run:
```cmd
idf.py -p COM9 flash
```

ESP-IDF automatically:
1. Reads the flash arguments file (`build/flash_args`)
2. Flashes bootloader at 0x0
3. Flashes partition table at 0x8000
4. Flashes application at 0x10000

**You don't need to specify addresses manually!**

## When to Flash What

### Development (Fast Iteration)
```cmd
# Only flash application (fastest)
idf.py -p COM9 flash
# Or just the app binary
python -m esptool --chip esp32s3 --port COM9 write_flash 0x10000 build\sein-iot.bin
```

### First Time / After Erase
```cmd
# Flash everything
idf.py -p COM9 flash
# This automatically flashes all three components
```

### Manual Flash (if needed)
```cmd
# Flash all three separately
python -m esptool --chip esp32s3 --port COM9 ^
  write_flash 0x0 build\bootloader\bootloader.bin ^
  write_flash 0x8000 build\partition_table\partition-table.bin ^
  write_flash 0x10000 build\sein-iot.bin
```

## Can You Create a Combined Binary?

Yes, but it's not standard. ESP-IDF doesn't do this by default because:

1. **Different addresses** - Bootloader at 0x0, app at 0x10000
2. **Different purposes** - Bootloader rarely changes
3. **Flexibility** - Update app without touching bootloader

However, you CAN create a combined binary if needed:

```cmd
# Using esptool to merge (not recommended)
# This is complex and not standard practice
```

**Better approach**: Use `idf.py flash` which handles everything automatically.

## What About the SHA-256 Error?

The SHA-256 error you saw happens when:
- Only the application was flashed (missing bootloader/partition table)
- Flash was incomplete or corrupted
- Bootloader expects a different hash

**Solution**: Flash all three components:
```cmd
idf.py -p COM9 erase-flash flash
```

## Verification

Check what files exist after build:

```cmd
dir build\bootloader\bootloader.bin
dir build\partition_table\partition-table.bin
dir build\sein-iot.bin
```

All three should exist after a successful build.

## Summary

| Component | File | Address | Size |
|-----------|------|---------|------|
| Bootloader | `build/bootloader/bootloader.bin` | 0x0 | ~28KB |
| Partition Table | `build/partition_table/partition-table.bin` | 0x8000 | 4KB |
| Application | `build/sein-iot.bin` | 0x10000 | Variable |

**Key Point**: They are **separate files** that need to be flashed at **different addresses**.

**Best Practice**: Use `idf.py flash` which handles all three automatically!

## Why Your SHA-256 Error Occurred

If you only flashed `build\sein-iot.bin` at address 0x10000, you skipped:
- Bootloader (needed at 0x0)
- Partition table (needed at 0x8000)

The bootloader checks the SHA-256 hash of the application, but if the bootloader itself is missing or wrong, you get the error.

**Fix**: Flash all three components using `idf.py flash`.

