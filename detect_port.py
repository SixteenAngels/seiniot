#!/usr/bin/env python
"""
Detect ESP32-S3 device and COM port automatically
"""
import sys
import os
import serial.tools.list_ports
import subprocess

def detect_esp32_port():
    """Detect ESP32-S3 device and return COM port"""
    print("Scanning for ESP32-S3 devices...")
    
    # Get all COM ports
    ports = list(serial.tools.list_ports.comports())
    
    if not ports:
        print("ERROR: No COM ports found")
        return None
    
    print(f"Found {len(ports)} COM port(s):")
    for port in ports:
        print(f"  - {port.device}: {port.description}")
    
    # Try to detect ESP32 using esptool
    idf_path = r'C:\Espressif\frameworks\esp-idf-v5.5.1'
    python_env = r'C:\Espressif\python_env\idf5.5_py3.14_env'
    python_exe = os.path.join(python_env, 'Scripts', 'python.exe')
    esptool = os.path.join(python_env, 'Scripts', 'esptool.py')
    
    if not os.path.exists(esptool):
        # Try alternative location
        esptool = os.path.join(python_env, 'Lib', 'site-packages', 'esptool', '__main__.py')
    
    for port in ports:
        port_name = port.device
        print(f"\nChecking {port_name}...")
        
        try:
            # Try to read chip info using esptool
            cmd = [python_exe, esptool, '--port', port_name, 'chip_id']
            result = subprocess.run(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=3,
                text=True
            )
            
            if result.returncode == 0 or 'ESP32' in result.stdout or 'ESP32' in result.stderr:
                print(f"✓ Found ESP32 device on {port_name}")
                return port_name
            
            # Also check for ESP32-S3 specifically
            cmd = [python_exe, esptool, '--port', port_name, 'flash_id']
            result = subprocess.run(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=3,
                text=True
            )
            
            if 'ESP32-S3' in result.stdout or 'ESP32-S3' in result.stderr:
                print(f"✓ Found ESP32-S3 device on {port_name}")
                return port_name
                
        except subprocess.TimeoutExpired:
            print(f"  Timeout checking {port_name}")
            continue
        except Exception as e:
            # Port might be in use or not accessible
            continue
    
    # If no ESP32 detected, return first available port or ask user
    print("\n⚠ Could not auto-detect ESP32-S3")
    print("Available ports:")
    for i, port in enumerate(ports, 1):
        print(f"  {i}. {port.device} - {port.description}")
    
    # Return first port as fallback
    if ports:
        print(f"\nUsing first available port: {ports[0].device}")
        return ports[0].device
    
    return None

if __name__ == '__main__':
    port = detect_esp32_port()
    if port:
        print(f"\n✓ Selected port: {port}")
        sys.stdout.write(port)  # Output port for script to capture
        sys.exit(0)
    else:
        print("\n✗ No COM port found")
        sys.exit(1)

