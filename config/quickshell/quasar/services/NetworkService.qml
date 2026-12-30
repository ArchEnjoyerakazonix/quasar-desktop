pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "ProcessHelper.js" as ProcessHelper

/**
 * NetworkService.qml — Quasar Network Management Singleton
 *
 * Implements a dual-engine network service:
 * 1. Primary Engine: Native Quickshell C++ bindings (Quickshell.Networking)
 * 2. Fallback Engine: Single-flight nmcli subprocesses wrapped via ProcessHelper
 */
Singleton {
    id: root

    // =========================================================================
    // Public Properties & State Model
    // =========================================================================
    property bool ready: true
    property bool wifiEnabled: true
    property bool scanning: false
    property string activeSsid: ""
    property int activeSignal: 0
    property var availableNetworks: []
    property bool isEthernetConnected: false
    property string primaryInterface: ""
    property string connectingSsid: ""

    // ── Throughput ──────────────────────────────────────────────────────────
    //
    // Read straight from /proc/net/dev rather than asked of nmcli: it is two
    // counters and a subtraction, and it works on interfaces NetworkManager
    // does not own.
    property real rxRate: 0     // bytes per second
    property real txRate: 0
    property var rxHistory: []
    property var txHistory: []
    readonly property int historyLength: 40

    /// Scaled against 10 MB/s so the sparkline has a stable ceiling; a chart
    /// that rescales to its own maximum makes an idle link look busy.
    readonly property real rateScale: 10 * 1024 * 1024

    function formatRate(bytesPerSecond: real): string {
        if (bytesPerSecond >= 1024 * 1024)
            return (bytesPerSecond / (1024 * 1024)).toFixed(1) + " MB/s";
        if (bytesPerSecond >= 1024)
            return (bytesPerSecond / 1024).toFixed(1) + " kB/s";
        return Math.round(bytesPerSecond) + " B/s";
    }

    readonly property string rxRateText: root.formatRate(root.rxRate)
    readonly property string txRateText: root.formatRate(root.txRate)

    property real _prevRx: 0
    property real _prevTx: 0
    property real _prevSample: 0

    Process {
        id: throughput
        command: ["sh", "-c",
            "awk 'NR>2 { gsub(/:/, \" \"); if ($1 != \"lo\") { rx += $2; tx += $10 } } "
            + "END { print rx, tx }' /proc/net/dev"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = String(text).trim().split(/\s+/).map(Number);
                if (parts.length < 2 || isNaN(parts[0]))
                    return;
                const now = Date.now() / 1000;
                if (root._prevSample > 0 && now > root._prevSample) {
                    const dt = now - root._prevSample;
                    root.rxRate = Math.max(0, (parts[0] - root._prevRx) / dt);
                    root.txRate = Math.max(0, (parts[1] - root._prevTx) / dt);

                    const rx = root.rxHistory.slice();
                    const tx = root.txHistory.slice();
                    rx.push(Math.min(1, root.rxRate / root.rateScale));
                    tx.push(Math.min(1, root.txRate / root.rateScale));
                    while (rx.length > root.historyLength) rx.shift();
                    while (tx.length > root.historyLength) tx.shift();
                    root.rxHistory = rx;
                    root.txHistory = tx;
                }
                root._prevRx = parts[0];
                root._prevTx = parts[1];
                root._prevSample = now;
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (!throughput.running) throughput.running = true
    }

    // API Aliases for Test and Component Compatibility
    readonly property string connectedSsid: activeSsid
    readonly property int signalStrength: activeSignal
    readonly property var accessPoints: availableNetworks
    readonly property bool ethernetConnected: isEthernetConnected
    readonly property bool isScanning: scanning

    // Public Signals
    signal activeConnectionChanged(string ssid, int signal)
    signal networksChanged()
    signal scanCompleted()

    // =========================================================================
    // Primary Engine: Native Quickshell C++ Networking Bindings
    // =========================================================================
    readonly property bool _hasNativeNetworking: typeof Networking !== "undefined" && Networking.devices !== undefined
    readonly property var _nativeDevices: (_hasNativeNetworking && Networking.devices) ? Networking.devices.values : []

    readonly property var _wifiDevice: {
        if (!_hasNativeNetworking || !_nativeDevices) return null;
        for (let i = 0; i < _nativeDevices.length; i++) {
            const dev = _nativeDevices[i];
            if (dev && (dev.type === 1 || dev.scannerEnabled !== undefined || dev.mode !== undefined)) {
                return dev;
            }
        }
        return null;
    }

    readonly property var _wiredDevice: {
        if (!_hasNativeNetworking || !_nativeDevices) return null;
        for (let i = 0; i < _nativeDevices.length; i++) {
            const dev = _nativeDevices[i];
            if (dev && (dev.type === 2 || (dev.carrier !== undefined && dev.scannerEnabled === undefined))) {
                return dev;
            }
        }
        return null;
    }

    // Reactive sync from native bindings
    function _syncFromNative(): void {
        if (!_hasNativeNetworking) return;

        if (typeof Networking.wifiEnabled !== "undefined") {
            root.wifiEnabled = Networking.wifiEnabled;
        }

        if (root._wifiDevice) {
            root.primaryInterface = root._wifiDevice.name || "wlan0";
            root.scanning = Boolean(root._wifiDevice.scannerEnabled);

            // Active network.
            //
            // The device has no activeNetwork and no network property -- the
            // only way in is to walk its networks and take the connected one.
            // Asking for properties that do not exist left the SSID empty and
            // the strength at zero, which the tile then drew as a struck-out
            // radio while the panel underneath said "Connected".
            const nets = (root._wifiDevice.networks && root._wifiDevice.networks.values)
                ? root._wifiDevice.networks.values : [];
            let activeNet = null;
            for (let i = 0; i < nets.length; i++) {
                if (nets[i] && nets[i].connected) { activeNet = nets[i]; break; }
            }
            if (activeNet) {
                root.activeSsid = activeNet.name || "";
                // signalStrength is the name this API uses; signal and strength
                // are both undefined on it. Quickshell exposes it as 0.0..1.0 float.
                let rawSig = activeNet.signalStrength !== undefined ? activeNet.signalStrength : 0;
                root.activeSignal = (rawSig > 0 && rawSig <= 1.0) ? Math.round(rawSig * 100) : Math.round(rawSig);
            } else {
                root.activeSsid = "";
                root.activeSignal = 0;
            }

            // Networks list
            if (root._wifiDevice.networks && root._wifiDevice.networks.values) {
                const nets = root._wifiDevice.networks.values;
                const result = [];
                for (let i = 0; i < nets.length; i++) {
                    const n = nets[i];
                    if (!n) continue;
                    let raw = (n.signalStrength !== undefined ? n.signalStrength
                             : n.strength !== undefined ? n.strength
                             : n.signal !== undefined ? n.signal
                             : n.quality !== undefined ? n.quality : 0);
                    let sigNorm = (raw > 0 && raw <= 1.0) ? Math.round(raw * 100) : Math.round(raw);
                    result.push({
                        ssid: n.name || n.ssid || "Hidden Network",
                        bssid: n.bssid || "",
                        signal: sigNorm,
                        security: n.security || (n.encrypted ? "WPA2" : "Open"),
                        active: Boolean(n.connected || (root.activeSsid !== "" && n.name === root.activeSsid))
                    });
                }
                // Only take this list if it actually carries signal strengths.
                // The nmcli path does, and a list of networks all reading 0%
                // is worse than an older list that says something.
                let hasStrength = false;
                for (let s = 0; s < result.length; s++) {
                    if (result[s].signal > 0) { hasStrength = true; break; }
                }
                if (result.length > 0 && (hasStrength || root.availableNetworks.length === 0)) {
                    if (result.length >= root.availableNetworks.length || root.availableNetworks.length === 0) {
                        root.availableNetworks = result;
                    } else if (root.availableNetworks.length > 0) {
                        // Native only reported the active connection; update status without truncating scan list
                        const updated = [];
                        for (let a = 0; a < root.availableNetworks.length; a++) {
                            const cur = root.availableNetworks[a];
                            const isAct = Boolean(root.activeSsid !== "" && cur.ssid === root.activeSsid);
                            updated.push({
                                ssid: cur.ssid,
                                bssid: cur.bssid,
                                signal: (isAct && root.activeSignal > 0) ? root.activeSignal : cur.signal,
                                security: cur.security,
                                active: isAct
                            });
                        }
                        root.availableNetworks = updated;
                        root.networksChanged();
                    }
                }

                if (root.connectingSsid && root.activeSsid === root.connectingSsid) {
                    root.connectingSsid = "";
                }
            }
        }

        if (root._wiredDevice) {
            root.isEthernetConnected = Boolean(root._wiredDevice.connected || root._wiredDevice.carrier);
        }
    }

    Timer {
        id: nativeSyncTimer
        interval: 1000
        running: root._hasNativeNetworking
        repeat: true
        onTriggered: root._syncFromNative()
    }

    Timer {
        id: connectingTimeoutTimer
        interval: 12000
        repeat: false
        onTriggered: root.connectingSsid = ""
    }

    Timer {
        id: periodicScanTimer
        interval: 15000
        // Disabled: background scanning every 15s forces rtw89_8852be into
        // WL_25G_MCC channel-hopping (100ms+ latency spikes). Users can still
        // scan on demand when opening the Wi-Fi popover or clicking Refresh.
        running: false
        repeat: true
        onTriggered: root.scan()
    }

    // =========================================================================
    // Fallback Engine: Subprocess & Zero-Orphan Execution
    // =========================================================================
    Process {
        id: networkProcess
        stdinEnabled: false

        stdout: SplitParser {
            onRead: (data) => {
                const line = data.trim();
                if (!line) return;
                root._parseNmcliLine(line);
            }
        }

        onExited: (exitCode, exitStatus) => {
            root._isBusy = false;
            root.scanning = false;

            // Flush parsed results into the public property
            if (root._tempNetworks.length > 0) {
                root._tempNetworks.sort((a, b) => {
                    if (a.active !== b.active) return a.active ? -1 : 1;
                    return (b.signal || 0) - (a.signal || 0);
                });
                root.availableNetworks = root._tempNetworks.slice();
                root._tempNetworks = [];
            }

            root.scanCompleted();
            root.networksChanged();

            if (root._pendingCommand !== "") {
                const nextCmd = root._pendingCommand;
                root._pendingCommand = "";
                root._executeFallback(nextCmd);
            }
        }
    }

    property bool _isBusy: false
    property string _pendingCommand: ""
    property var _tempNetworks: []

    function _executeFallback(cmd: string): void {
        if (networkProcess.running) {
            root._pendingCommand = cmd;
            return;
        }
        root._isBusy = true;
        networkProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash",
            "-c",
            "exec " + cmd + " < /dev/null"
        ];
        networkProcess.running = true;
    }

    function _parseNmcliLine(line: string): void {
        // Format from: nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list
        // Using | separator to avoid collision with colons in BSSID/security strings
        const parts = line.split("|");
        if (parts.length >= 3) {
            const inUse = parts[0].trim() === "*";
            const ssid = parts[1] ? parts[1].trim() : "";
            const signal = parseInt(parts[2], 10) || 0;
            const security = parts[3] ? parts[3].trim() : "Open";

            if (ssid !== "") {
                // Deduplicate by SSID (keep highest signal)
                const existing = root._tempNetworks.findIndex(n => n.ssid === ssid);
                if (existing >= 0) {
                    if (signal > root._tempNetworks[existing].signal) {
                        root._tempNetworks[existing].signal = signal;
                    }
                    if (inUse) root._tempNetworks[existing].active = true;
                } else {
                    root._tempNetworks.push({
                        ssid: ssid,
                        bssid: "",
                        signal: signal,
                        security: security,
                        active: inUse
                    });
                }
                if (inUse) {
                    root.activeSsid = ssid;
                    root.activeSignal = signal;
                    root.activeConnectionChanged(ssid, signal);
                }
            }
        }
    }

    function _refreshNmcli(): void {
        root._tempNetworks = [];
        _executeFallback("nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | sed 's/:/|/g; s/\\\\|/:/g' || true");
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================

    /**
     * Eager initialization hook invoked during ShellRoot startup
     */
    function init(): void {
        _syncFromNative();
        _refreshNmcli();
    }

    /**
     * Toggle Wi-Fi radio power state
     */
    function toggleWifi(): void {
        const targetState = !root.wifiEnabled;
        root.wifiEnabled = targetState;

        if (!targetState) {
            root.activeSsid = "";
            root.activeSignal = 0;
            root.activeConnectionChanged("", 0);
        }

        if (_hasNativeNetworking && typeof Networking.wifiEnabled !== "undefined") {
            try {
                Networking.wifiEnabled = targetState;
            } catch (e) {
                // Fallback
            }
        }

        const cmd = targetState ? "nmcli radio wifi on" : "nmcli radio wifi off";
        _executeFallback(cmd);
    }

    // Auto-disable native continuous Wi-Fi scanning so it doesn't force MCC
    // channel-hopping (100ms+ latency sawtooth on Realtek rtw89_8852be).
    Timer {
        id: scanStopTimer
        interval: 4500
        repeat: false
        onTriggered: {
            if (root._wifiDevice && typeof root._wifiDevice.scannerEnabled !== "undefined") {
                try {
                    root._wifiDevice.scannerEnabled = false;
                } catch (e) {
                    // Fallback
                }
            }
            root.scanning = false;
            root.scanCompleted();
        }
    }

    /**
     * Trigger access point discovery scan
     */
    function scan(): void {
        root.scanning = true;
        if (root._wifiDevice && typeof root._wifiDevice.scannerEnabled !== "undefined") {
            try {
                root._wifiDevice.scannerEnabled = true;
            } catch (e) {
                // Fallback
            }
        }
        scanStopTimer.restart();
        _executeFallback("nmcli dev wifi rescan 2>/dev/null; nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | sed 's/:/|/g; s/\\\\|/:/g' || true");
    }

    /**
     * Connect to target Wi-Fi access point
     * @param ssid - Target network SSID
     * @param password - WPA/WPA2 Pre-Shared Key (empty string for open networks)
     */
    function connect(ssid: string, password: string): void {
        if (!ssid || !root.wifiEnabled) return;

        root.connectingSsid = ssid;
        connectingTimeoutTimer.restart();

        root.activeSsid = ssid;
        root.activeSignal = 80;
        root.activeConnectionChanged(ssid, 80);

        // Update active state in availableNetworks array
        const updated = [];
        for (let i = 0; i < root.availableNetworks.length; i++) {
            const net = root.availableNetworks[i];
            updated.push({
                ssid: net.ssid,
                bssid: net.bssid,
                signal: net.signal,
                security: net.security,
                active: (net.ssid === ssid)
            });
        }
        root.availableNetworks = updated;
        root.networksChanged();

        if (password && password.length > 0) {
            _executeFallback("nmcli dev wifi connect '" + ssid.replace(/'/g, "'\\''") + "' password '" + password.replace(/'/g, "'\\''") + "' 2>/dev/null || true");
        } else {
            _executeFallback("nmcli dev wifi connect '" + ssid.replace(/'/g, "'\\''") + "' 2>/dev/null || true");
        }
    }

    /**
     * Disconnect active Wi-Fi connection
     */
    function disconnect(): void {
        root.connectingSsid = "";
        root.activeSsid = "";
        root.activeSignal = 0;
        root.activeConnectionChanged("", 0);

        const updated = [];
        for (let i = 0; i < root.availableNetworks.length; i++) {
            const net = root.availableNetworks[i];
            updated.push({
                ssid: net.ssid,
                bssid: net.bssid,
                signal: net.signal,
                security: net.security,
                active: false
            });
        }
        root.availableNetworks = updated;
        root.networksChanged();

        const iface = root.primaryInterface || "wlan0";
        _executeFallback("nmcli dev disconnect iface " + iface + " 2>/dev/null || true");
    }

    Component.onDestruction: {
        if (networkProcess.running) networkProcess.running = false;
    }
}
