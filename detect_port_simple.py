#!/usr/bin/env python
"""
Auto-detect ESP32-S3 device and COM port
Uses esptool to identify ESP32 devices
"""
import sys
import os
import subprocess
import re

def get_com_ports():
    """Get available COM ports from Windows"""
    ports = []
    
    # Method 1: Try using pyserial
    try:
        import serial.tools.list_ports
        for port in serial.tools.list_ports.comports():
            ports.append(port.device)
    except:
        pass
    
    # Method 2: Try Windows registry
    if not ports:
        try:
            import winreg
            key = winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"HARDWARE\DEVICEMAP\SERIALCOMM")
            i = 0
            while True:
                try:
                    _, value, _ = winreg.EnumValue(key, i)
                    if 'COM' in value:
                        ports.append(value)
                    i += 1
                except WindowsError:
                    break
            winreg.CloseKey(key)
        except:
            pass
    
    # Method 3: Fallback to common ports
    if not ports:
        ports = [f"COM{i}" for i in range(1, 21)]
    
    # Sort ports by number
    def port_num(port):
        match = re.search(r'(\d+)', port)
        return int(match.group(1)) if match else 999
    
    return sorted(set(ports), key=port_num)

def detect_esp32_port():
    """Detect ESP32-S3 device using esptool"""
    print("Scanning for ESP32-S3 devices...")
    
    # Get COM ports
    ports = get_com_ports()
    
    if not ports:
        print("ERROR: No COM ports found")
        return None
    
    print(f"Found {len(ports)} COM port(s)")
    
    # ESP-IDF paths
    python_env = r'C:\Espressif\python_env\idf5.5_py3.14_env'
    python_exe = os.path.join(python_env, 'Scripts', 'python.exe')
    
    # Try each port with esptool
    for port in ports:
        print(f"  Checking {port}...", end=' ')
        
        try:
            # Try to read chip info (fastest method)
            cmd = [python_exe, '-m', 'esptool', '--port', port, 'chip_id']
            result = subprocess.run(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=3,
                text=True
            )
            
            output = (result.stdout + result.stderr).upper()
            
            # Check for ESP32-S3 specifically
            if 'ESP32-S3' in output or 'ESP32S3' in output:
                print(f"✓ ESP32-S3 detected!")
                return port
            
            # Check for any ESP32 (fallback)
            if 'ESP32' in output and ('CHIP' in output or 'ID' in output):
                print(f"✓ ESP32 device found")
                return port
                
            print("(not ESP32)")
            
        except subprocess.TimeoutExpired:
            print("(timeout)")
            continue
        except FileNotFoundError:
            print("(esptool not found)")
            # If esptool not found, can't detect - return first port
            break
        except Exception as e:
            print(f"(error: {str(e)[:20]})")
            continue
    
    # If detection failed, return first port with warning
    if ports:
        print(f"\n⚠ Could not auto-detect ESP32-S3")
        print(f"Using first available port: {ports[0]}")
        print("(Make sure ESP32-S3 is connected and try again)")
        return ports[0]
    
    return None

if __name__ == '__main__':
    port = detect_esp32_port()
    if port:
        # Output just the port name for script to capture
        sys.stdout.write(port)
        sys.exit(0)
    else:
        print("\n✗ No COM port available")
        sys.exit(1)
