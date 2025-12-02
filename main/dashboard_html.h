#ifndef DASHBOARD_HTML_H
#define DASHBOARD_HTML_H

// Embedded HTML dashboard
static const char dashboard_html[] = R"DELIM(
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SEIN-IoT Dashboard</title>
    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: #333;
            padding: 20px;
        }
        .container {
            max-width: 1400px;
            margin: 0 auto;
            background: white;
            border-radius: 10px;
            padding: 30px;
            box-shadow: 0 10px 30px rgba(0,0,0,0.2);
        }
        h1 {
            text-align: center;
            color: #667eea;
            margin-bottom: 30px;
        }
        .grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
            gap: 20px;
            margin-bottom: 20px;
        }
        .card {
            background: #f8f9fa;
            border-radius: 8px;
            padding: 20px;
            box-shadow: 0 2px 10px rgba(0,0,0,0.1);
        }
        .card h2 {
            color: #667eea;
            margin-bottom: 15px;
            font-size: 1.2em;
        }
        button {
            background: #667eea;
            color: white;
            border: none;
            padding: 10px 20px;
            border-radius: 5px;
            cursor: pointer;
            margin: 5px;
            font-size: 14px;
        }
        button:hover { background: #5568d3; }
        button:disabled { background: #ccc; cursor: not-allowed; }
        input, select {
            padding: 8px;
            border: 1px solid #ddd;
            border-radius: 4px;
            margin: 5px;
            width: 100%;
        }
        .chart-container {
            position: relative;
            height: 300px;
            margin: 10px 0;
        }
        .status {
            padding: 10px;
            border-radius: 5px;
            margin: 10px 0;
        }
        .status.online { background: #d4edda; color: #155724; }
        .status.offline { background: #f8d7da; color: #721c24; }
        .log {
            background: #1e1e1e;
            color: #0f0;
            padding: 15px;
            border-radius: 5px;
            height: 200px;
            overflow-y: auto;
            font-family: 'Courier New', monospace;
            font-size: 12px;
        }
        .metrics {
            display: flex;
            justify-content: space-around;
            flex-wrap: wrap;
        }
        .metric {
            text-align: center;
            padding: 10px;
        }
        .metric-value {
            font-size: 24px;
            font-weight: bold;
            color: #667eea;
        }
        .metric-label {
            font-size: 12px;
            color: #666;
            margin-top: 5px;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>🚀 SEIN-IoT Dashboard</h1>
        
        <div class="grid">
            <div class="card">
                <h2>System Status</h2>
                <div id="status" class="status offline">Disconnected</div>
                <button onclick="handshake()">Handshake</button>
                <button onclick="ping()">Ping FPGA</button>
                <button onclick="updateStatus()">Refresh Status</button>
            </div>

            <div class="card">
                <h2>System Metrics</h2>
                <div class="metrics">
                    <div class="metric">
                        <div class="metric-value" id="uptime">0</div>
                        <div class="metric-label">Uptime (s)</div>
                    </div>
                    <div class="metric">
                        <div class="metric-value" id="heap">0</div>
                        <div class="metric-label">Free Heap (KB)</div>
                    </div>
                    <div class="metric">
                        <div class="metric-value" id="rssi">0</div>
                        <div class="metric-label">WiFi RSSI (dBm)</div>
                    </div>
                </div>
            </div>

            <div class="card">
                <h2>Signal Processing</h2>
                <select id="signalType">
                    <option value="sine">Sine Wave</option>
                    <option value="square">Square Wave</option>
                    <option value="sawtooth">Sawtooth</option>
                    <option value="noise">Noise</option>
                </select>
                <input type="number" id="frequency" placeholder="Frequency (Hz)" value="1000">
                <button onclick="runFFT()">Run FFT</button>
                <button onclick="runFIR()">Run FIR</button>
            </div>

            <div class="card">
                <h2>Real-Time Streaming</h2>
                <button id="streamBtn" onclick="toggleStream()">Start Streaming</button>
                <div id="streamStatus">Stopped</div>
            </div>

            <div class="card">
                <h2>AI Inference</h2>
                <select id="modelType">
                    <option value="mnist">MNIST</option>
                    <option value="cifar10">CIFAR-10</option>
                </select>
                <button onclick="loadModel()">Load Model</button>
                <button onclick="runInference()">Run Inference</button>
                <div id="aiStatus">No model loaded</div>
            </div>
        </div>

        <div class="grid">
            <div class="card">
                <h2>FFT Spectrum</h2>
                <div class="chart-container">
                    <canvas id="fftChart"></canvas>
                </div>
            </div>

            <div class="card">
                <h2>Time Domain</h2>
                <div class="chart-container">
                    <canvas id="timeChart"></canvas>
                </div>
            </div>
        </div>

        <div class="card">
            <h2>Live Data Stream</h2>
            <div id="log" class="log"></div>
        </div>
    </div>

    <script>
        let ws = null;
        let streaming = false;
        let fftChart = null;
        let timeChart = null;

        // Initialize charts
        const fftCtx = document.getElementById('fftChart').getContext('2d');
        fftChart = new Chart(fftCtx, {
            type: 'line',
            data: {
                labels: Array.from({length: 64}, (_, i) => i),
                datasets: [{
                    label: 'FFT Magnitude',
                    data: [],
                    borderColor: 'rgb(102, 126, 234)',
                    backgroundColor: 'rgba(102, 126, 234, 0.1)',
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: {
                    y: { beginAtZero: true }
                }
            }
        });

        const timeCtx = document.getElementById('timeChart').getContext('2d');
        timeChart = new Chart(timeCtx, {
            type: 'line',
            data: {
                labels: Array.from({length: 128}, (_, i) => i),
                datasets: [{
                    label: 'Signal',
                    data: [],
                    borderColor: 'rgb(118, 75, 162)',
                    backgroundColor: 'rgba(118, 75, 162, 0.1)',
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: {
                    y: { beginAtZero: true }
                }
            }
        });

        function log(message) {
            const logEl = document.getElementById('log');
            const time = new Date().toLocaleTimeString();
            logEl.innerHTML += `[${time}] ${message}<br>`;
            logEl.scrollTop = logEl.scrollHeight;
        }

        function connectWebSocket() {
            const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
            const wsUrl = `${protocol}//${window.location.host}/ws`;
            ws = new WebSocket(wsUrl);

            ws.onopen = () => {
                log('WebSocket connected');
                updateStatus();
            };

            ws.onmessage = (event) => {
                const data = JSON.parse(event.data);
                if (data.type === 'fft') {
                    fftChart.data.datasets[0].data = data.data;
                    fftChart.update('none');
                    if (data.peak_bin) {
                        log(`Peak frequency bin: ${data.peak_bin}`);
                    }
                } else if (data.type === 'status') {
                    updateMetrics(data);
                }
            };

            ws.onerror = (error) => {
                log('WebSocket error: ' + error);
            };

            ws.onclose = () => {
                log('WebSocket disconnected');
                setTimeout(connectWebSocket, 3000);
            };
        }

        async function updateStatus() {
            try {
                const res = await fetch('/api/status');
                const data = await res.json();
                const statusEl = document.getElementById('status');
                if (data.fpga_authenticated && data.wifi_connected) {
                    statusEl.className = 'status online';
                    statusEl.textContent = 'Online - FPGA Authenticated';
                } else {
                    statusEl.className = 'status offline';
                    statusEl.textContent = 'Offline';
                }
            } catch (error) {
                log('Status update failed: ' + error);
            }
        }

        async function updateMetrics(data) {
            document.getElementById('uptime').textContent = Math.floor(data.uptime || 0);
            document.getElementById('heap').textContent = Math.floor((data.free_heap || 0) / 1024);
            document.getElementById('rssi').textContent = data.rssi || 0;
        }

        async function handshake() {
            log('Initiating handshake...');
            try {
                const res = await fetch('/api/handshake', { method: 'POST' });
                const data = await res.json();
                if (data.success) {
                    log('Handshake successful!');
                } else {
                    log('Handshake failed: ' + (data.error || 'Unknown error'));
                }
                updateStatus();
            } catch (error) {
                log('Handshake error: ' + error);
            }
        }

        async function ping() {
            log('Pinging FPGA...');
            try {
                const res = await fetch('/api/ping', { method: 'POST' });
                const data = await res.json();
                if (data.success) {
                    log('Ping successful!');
                } else {
                    log('Ping failed: ' + (data.error || 'Unknown error'));
                }
            } catch (error) {
                log('Ping error: ' + error);
            }
        }

        function generateSignal(type, freq, samples = 128) {
            const data = [];
            for (let i = 0; i < samples; i++) {
                const t = i / samples;
                let value = 0;
                switch (type) {
                    case 'sine':
                        value = Math.sin(2 * Math.PI * freq * t);
                        break;
                    case 'square':
                        value = Math.sin(2 * Math.PI * freq * t) > 0 ? 1 : -1;
                        break;
                    case 'sawtooth':
                        value = 2 * (t * freq - Math.floor(t * freq + 0.5));
                        break;
                    case 'noise':
                        value = Math.random() * 2 - 1;
                        break;
                }
                data.push(Math.round((value + 1) * 127.5));
            }
            return data;
        }

        async function runFFT() {
            const type = document.getElementById('signalType').value;
            const freq = parseFloat(document.getElementById('frequency').value) || 1000;
            log(`Running FFT on ${type} wave (${freq} Hz)...`);
            
            const signal = generateSignal(type, freq);
            timeChart.data.datasets[0].data = signal;
            timeChart.update();

            try {
                const res = await fetch('/api/fft', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ data: signal })
                });
                const data = await res.json();
                if (data.success && data.result) {
                    fftChart.data.datasets[0].data = data.result;
                    fftChart.update();
                    log('FFT completed');
                } else {
                    log('FFT failed: ' + (data.error || 'Unknown error'));
                }
            } catch (error) {
                log('FFT error: ' + error);
            }
        }

        async function runFIR() {
            const type = document.getElementById('signalType').value;
            const freq = parseFloat(document.getElementById('frequency').value) || 1000;
            log(`Running FIR filter on ${type} wave...`);
            
            const signal = generateSignal(type, freq);
            try {
                const res = await fetch('/api/fir', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ data: signal })
                });
                const data = await res.json();
                if (data.success && data.result) {
                    timeChart.data.datasets[0].data = data.result;
                    timeChart.update();
                    log('FIR filter completed');
                } else {
                    log('FIR failed: ' + (data.error || 'Unknown error'));
                }
            } catch (error) {
                log('FIR error: ' + error);
            }
        }

        function toggleStream() {
            if (!streaming) {
                streaming = true;
                document.getElementById('streamBtn').textContent = 'Stop Streaming';
                document.getElementById('streamStatus').textContent = 'Running...';
                if (ws) {
                    ws.send(JSON.stringify({ cmd: 'start_stream' }));
                }
                log('Streaming started');
            } else {
                streaming = false;
                document.getElementById('streamBtn').textContent = 'Start Streaming';
                document.getElementById('streamStatus').textContent = 'Stopped';
                if (ws) {
                    ws.send(JSON.stringify({ cmd: 'stop_stream' }));
                }
                log('Streaming stopped');
            }
        }

        async function loadModel() {
            const type = document.getElementById('modelType').value;
            log(`Loading ${type} model...`);
            // In a real implementation, you would load actual weights
            // For demo, we'll just send a placeholder
            const weights = Array.from({length: 1000}, () => Math.floor(Math.random() * 256));
            try {
                const res = await fetch('/api/ai/load', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ type: type, weights: weights })
                });
                const data = await res.json();
                if (data.success) {
                    document.getElementById('aiStatus').textContent = `${type} model loaded`;
                    log('Model loaded successfully');
                } else {
                    log('Model load failed: ' + (data.error || 'Unknown error'));
                }
            } catch (error) {
                log('Model load error: ' + error);
            }
        }

        async function runInference() {
            log('Running inference...');
            const input = Array.from({length: 784}, () => Math.floor(Math.random() * 256));
            try {
                const res = await fetch('/api/ai/inference', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ input: input })
                });
                const data = await res.json();
                if (data.success && data.predictions) {
                    const maxIdx = data.predictions.indexOf(Math.max(...data.predictions));
                    log(`Inference result: Class ${maxIdx} (confidence: ${(data.predictions[maxIdx] * 100).toFixed(2)}%)`);
                } else {
                    log('Inference failed: ' + (data.error || 'Unknown error'));
                }
            } catch (error) {
                log('Inference error: ' + error);
            }
        }

        // Periodic updates
        setInterval(async () => {
            try {
                const res = await fetch('/api/metrics');
                const data = await res.json();
                updateMetrics(data);
            } catch (error) {
                // Silent fail
            }
        }, 2000);

        // Initialize
        connectWebSocket();
        updateStatus();
        log('Dashboard initialized');
    </script>
</body>
</html>
)DELIM";

#endif // DASHBOARD_HTML_H

