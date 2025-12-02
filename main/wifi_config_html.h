#ifndef WIFI_CONFIG_HTML_H
#define WIFI_CONFIG_HTML_H

// Embedded WiFi Configuration HTML page
static const char wifi_config_html[] = R"DELIM(
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SEIN-IoT WiFi Configuration</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: #333;
            padding: 20px;
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .container {
            max-width: 600px;
            width: 100%;
            background: white;
            border-radius: 10px;
            padding: 40px;
            box-shadow: 0 10px 30px rgba(0,0,0,0.2);
        }
        h1 {
            text-align: center;
            color: #667eea;
            margin-bottom: 10px;
        }
        .subtitle {
            text-align: center;
            color: #666;
            margin-bottom: 30px;
            font-size: 14px;
        }
        .status {
            padding: 15px;
            border-radius: 5px;
            margin-bottom: 20px;
            text-align: center;
            font-weight: bold;
        }
        .status.info {
            background: #d1ecf1;
            color: #0c5460;
        }
        .status.success {
            background: #d4edda;
            color: #155724;
        }
        .status.error {
            background: #f8d7da;
            color: #721c24;
        }
        .form-group {
            margin-bottom: 20px;
        }
        label {
            display: block;
            margin-bottom: 8px;
            color: #333;
            font-weight: 500;
        }
        input, select {
            width: 100%;
            padding: 12px;
            border: 2px solid #ddd;
            border-radius: 5px;
            font-size: 14px;
            transition: border-color 0.3s;
        }
        input:focus, select:focus {
            outline: none;
            border-color: #667eea;
        }
        button {
            width: 100%;
            background: #667eea;
            color: white;
            border: none;
            padding: 14px;
            border-radius: 5px;
            cursor: pointer;
            font-size: 16px;
            font-weight: bold;
            margin-top: 10px;
            transition: background 0.3s;
        }
        button:hover {
            background: #5568d3;
        }
        button:disabled {
            background: #ccc;
            cursor: not-allowed;
        }
        .network-list {
            max-height: 300px;
            overflow-y: auto;
            border: 2px solid #ddd;
            border-radius: 5px;
            margin-bottom: 20px;
        }
        .network-item {
            padding: 12px;
            border-bottom: 1px solid #eee;
            cursor: pointer;
            transition: background 0.2s;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }
        .network-item:hover {
            background: #f5f5f5;
        }
        .network-item.selected {
            background: #e3f2fd;
            border-left: 4px solid #667eea;
        }
        .network-item:last-child {
            border-bottom: none;
        }
        .network-name {
            font-weight: 500;
            color: #333;
        }
        .network-info {
            font-size: 12px;
            color: #666;
            display: flex;
            gap: 15px;
        }
        .rssi {
            color: #4caf50;
        }
        .rssi.weak {
            color: #ff9800;
        }
        .rssi.very-weak {
            color: #f44336;
        }
        .loading {
            text-align: center;
            padding: 20px;
            color: #666;
        }
        .spinner {
            border: 3px solid #f3f3f3;
            border-top: 3px solid #667eea;
            border-radius: 50%;
            width: 30px;
            height: 30px;
            animation: spin 1s linear infinite;
            margin: 0 auto 10px;
        }
        @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
        }
        .password-group {
            position: relative;
        }
        .toggle-password {
            position: absolute;
            right: 10px;
            top: 50%;
            transform: translateY(-50%);
            background: none;
            border: none;
            color: #667eea;
            cursor: pointer;
            font-size: 12px;
            padding: 5px;
            width: auto;
            margin: 0;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>🔧 SEIN-IoT WiFi Setup</h1>
        <p class="subtitle">Connect to your WiFi network</p>
        
        <div id="status" class="status info" style="display: none;"></div>
        
        <div class="form-group">
            <button onclick="scanNetworks()" id="scanBtn">🔍 Scan for Networks</button>
        </div>
        
        <div id="networkList" class="network-list" style="display: none;">
            <div class="loading">
                <div class="spinner"></div>
                Scanning for networks...
            </div>
        </div>
        
        <form id="wifiForm" style="display: none;">
            <div class="form-group">
                <label for="ssid">Network Name (SSID)</label>
                <input type="text" id="ssid" name="ssid" required readonly>
            </div>
            
            <div class="form-group">
                <label for="password">Password</label>
                <div class="password-group">
                    <input type="password" id="password" name="password" placeholder="Enter WiFi password">
                    <button type="button" class="toggle-password" onclick="togglePassword()">👁️</button>
                </div>
            </div>
            
            <button type="submit" id="connectBtn">Connect to WiFi</button>
        </form>
    </div>

    <script>
        let selectedNetwork = null;

        function showStatus(message, type) {
            const statusEl = document.getElementById('status');
            statusEl.textContent = message;
            statusEl.className = 'status ' + type;
            statusEl.style.display = 'block';
        }

        function hideStatus() {
            document.getElementById('status').style.display = 'none';
        }

        function getRssiClass(rssi) {
            if (rssi >= -50) return 'rssi';
            if (rssi >= -70) return 'rssi weak';
            return 'rssi very-weak';
        }

        function getRssiBars(rssi) {
            if (rssi >= -50) return '████';
            if (rssi >= -60) return '███';
            if (rssi >= -70) return '██';
            return '█';
        }

        async function scanNetworks() {
            const scanBtn = document.getElementById('scanBtn');
            const networkList = document.getElementById('networkList');
            
            scanBtn.disabled = true;
            scanBtn.textContent = 'Scanning...';
            networkList.style.display = 'block';
            networkList.innerHTML = '<div class="loading"><div class="spinner"></div>Scanning for networks...</div>';
            
            try {
                const response = await fetch('/api/wifi/scan');
                const data = await response.json();
                
                if (data.success && data.networks && data.networks.length > 0) {
                    displayNetworks(data.networks);
                } else {
                    networkList.innerHTML = '<div class="loading">No networks found. Try again.</div>';
                }
            } catch (error) {
                networkList.innerHTML = '<div class="loading" style="color: #f44336;">Error scanning networks: ' + error + '</div>';
            } finally {
                scanBtn.disabled = false;
                scanBtn.textContent = '🔍 Scan for Networks';
            }
        }

        function displayNetworks(networks) {
            const networkList = document.getElementById('networkList');
            networkList.innerHTML = '';
            
            // Sort by RSSI (strongest first)
            networks.sort((a, b) => b.rssi - a.rssi);
            
            networks.forEach(network => {
                const item = document.createElement('div');
                item.className = 'network-item';
                item.innerHTML = `
                    <div>
                        <div class="network-name">${network.ssid || '(Hidden)'}</div>
                        <div class="network-info">
                            <span class="${getRssiClass(network.rssi)}">${getRssiBars(network.rssi)} ${network.rssi} dBm</span>
                            <span>Ch ${network.channel}</span>
                            <span>${network.auth}</span>
                        </div>
                    </div>
                `;
                
                item.onclick = () => selectNetwork(network);
                networkList.appendChild(item);
            });
        }

        function selectNetwork(network) {
            selectedNetwork = network;
            
            // Update UI
            document.querySelectorAll('.network-item').forEach(item => {
                item.classList.remove('selected');
            });
            event.currentTarget.classList.add('selected');
            
            // Show form
            document.getElementById('ssid').value = network.ssid;
            document.getElementById('wifiForm').style.display = 'block';
            
            // Focus password if not open network
            if (network.auth !== 'Open') {
                document.getElementById('password').focus();
            }
        }

        function togglePassword() {
            const passwordInput = document.getElementById('password');
            passwordInput.type = passwordInput.type === 'password' ? 'text' : 'password';
        }

        document.getElementById('wifiForm').addEventListener('submit', async (e) => {
            e.preventDefault();
            
            const ssid = document.getElementById('ssid').value;
            const password = document.getElementById('password').value;
            const connectBtn = document.getElementById('connectBtn');
            
            connectBtn.disabled = true;
            connectBtn.textContent = 'Connecting...';
            hideStatus();
            
            try {
                const response = await fetch('/api/wifi/connect', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ ssid: ssid, password: password })
                });
                
                const data = await response.json();
                
                if (data.success) {
                    showStatus('WiFi credentials saved! Device will reboot in 3 seconds to complete setup. After reboot, connect to your WiFi network and find the device IP address.', 'success');
                    
                    // Show countdown
                    let countdown = 3;
                    const countdownInterval = setInterval(() => {
                        countdown--;
                        if (countdown > 0) {
                            showStatus('WiFi credentials saved! Device will reboot in ' + countdown + ' seconds...', 'success');
                        } else {
                            clearInterval(countdownInterval);
                            showStatus('Device is rebooting... Please wait 10-15 seconds, then connect to your WiFi network and find the device IP address.', 'info');
                        }
                    }, 1000);
                } else {
                    showStatus('Connection failed: ' + (data.error || 'Unknown error'), 'error');
                    connectBtn.disabled = false;
                    connectBtn.textContent = 'Connect to WiFi';
                }
            } catch (error) {
                showStatus('Error: ' + error, 'error');
                connectBtn.disabled = false;
                connectBtn.textContent = 'Connect to WiFi';
            }
        });

        // Auto-scan on load
        window.addEventListener('load', () => {
            scanNetworks();
        });
    </script>
</body>
</html>
)DELIM";

#endif // WIFI_CONFIG_HTML_H

