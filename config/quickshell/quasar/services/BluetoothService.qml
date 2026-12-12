pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import "ProcessHelper.js" as ProcessHelper

/**
 * BluetoothService.qml — Quasar BlueZ Bluetooth Management Singleton
 *
 * Implements a dual-engine Bluetooth service:
 * 1. Primary Engine: Native Quickshell C++ bindings (Quickshell.Bluetooth)
 * 2. Fallback Engine: Single-flight bluetoothctl subprocesses wrapped via ProcessHelper
 */
Singleton {
    id: root

    // =========================================================================
    // Public Properties & State Model
    // =========================================================================
    property bool ready: true
    property bool enabled: true
    property bool discovering: false
    property var pairedDevices: []
    property var discoveredDevices: []
    property int connectedCount: 0
    property string adapterName: ""
    property string connectingMac: ""
    property var _batteryMap: ({})

    // API Aliases for Test Compatibility
    readonly property bool powered: enabled

    /// Имя подключённого устройства, пустая строка — если ни одного.
    ///
    /// Страница связи читала BluetoothService.connectedDevice — такого
    /// свойства в службе нет, выражение всегда давало undefined, и там всегда
    /// было написано «Enabled (Ready)», даже когда наушники подключены.
    readonly property string connectedName: {
        const list = root.pairedDevices || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].connected)
                return String(list[i].alias || list[i].mac || "");
        }
        return "";
    }
    readonly property bool isDiscovering: discovering
    readonly property var devices: pairedDevices

    // Public Signals
    signal deviceConnected(string mac, string alias)
    signal deviceDisconnected(string mac)

    // =========================================================================
    // Primary Engine: Native Quickshell C++ Bluetooth Bindings
    // =========================================================================
    readonly property bool _hasNativeBluetooth: typeof Bluetooth !== "undefined" && Bluetooth.defaultAdapter !== undefined
    readonly property var _adapter: _hasNativeBluetooth ? Bluetooth.defaultAdapter : null
    readonly property var _nativeDevices: (_adapter && _adapter.devices) ? _adapter.devices.values : []

    function _syncFromNative(): void {
        if (!_hasNativeBluetooth || !_adapter) return;

        root.enabled = Boolean(_adapter.enabled);
        root.discovering = Boolean(_adapter.discovering);
        root.adapterName = _adapter.name || "Bluetooth Adapter";

        if (root._nativeDevices) {
            const paired = [];
            const discovered = [];
            let connected = 0;

            for (let i = 0; i < root._nativeDevices.length; i++) {
                const dev = root._nativeDevices[i];
                if (!dev) continue;

                const mac = dev.address || "";
                const alias = dev.deviceName || dev.name || dev.address || "Unknown Device";
                const isPaired = Boolean(dev.paired);
                const isConn = Boolean(dev.connected);
                const icon = dev.icon || "bluetooth";
                const upperMac = mac.toUpperCase();
                let battery = null;
                if (root._batteryMap[upperMac] !== undefined && root._batteryMap[upperMac] !== null) {
                    battery = root._batteryMap[upperMac];
                } else if (typeof dev.battery !== "undefined" && dev.battery !== null) {
                    const rawBat = Number(dev.battery);
                    if (!isNaN(rawBat) && (Boolean(dev.batteryAvailable) || rawBat > 0)) {
                        battery = rawBat <= 1.0 ? Math.round(rawBat * 100) : Math.round(rawBat);
                    }
                }

                if (isConn) {
                    connected++;
                    if (root.connectingMac && upperMac === root.connectingMac.toUpperCase()) {
                        root.connectingMac = "";
                    }
                }

                const devObj = {
                    mac: mac,
                    alias: alias,
                    icon: icon,
                    paired: isPaired,
                    connected: isConn,
                    battery: battery
                };

                if (isPaired) {
                    paired.push(devObj);
                } else {
                    discovered.push(devObj);
                }
            }

            root.pairedDevices = paired;
            root.discoveredDevices = discovered;
            root.connectedCount = connected;
            root.devicesChanged();
        }
    }

    Timer {
        id: nativeSyncTimer
        interval: 1000
        running: root._hasNativeBluetooth
        repeat: true
        onTriggered: root._syncFromNative()
    }

    Timer {
        id: connectingTimeoutTimer
        interval: 8000
        repeat: false
        onTriggered: root.connectingMac = ""
    }

    Process {
        id: batteryProcess
        stdinEnabled: false
        command: ProcessHelper.wrapCommand([
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/bt_battery_scan.sh"
        ])
        stdout: SplitParser {
            onRead: (data) => {
                const line = data.trim();
                if (!line) return;
                const idx = line.indexOf("=");
                if (idx > 0) {
                    const mac = line.substring(0, idx).trim().toUpperCase();
                    const cap = parseInt(line.substring(idx + 1).trim(), 10);
                    if (!isNaN(cap) && cap >= 0) {
                        const copy = Object.assign({}, root._batteryMap);
                        copy[mac] = cap;
                        root._batteryMap = copy;
                        root._syncFromNative();
                        if (!root._hasNativeBluetooth) {
                            const updated = [];
                            for (let i = 0; i < root.pairedDevices.length; i++) {
                                const d = root.pairedDevices[i];
                                updated.push(Object.assign({}, d, {
                                    battery: (d.mac && d.mac.toUpperCase() === mac) ? cap : d.battery
                                }));
                            }
                            root.pairedDevices = updated;
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: batteryScanTimer
        interval: 4000
        running: true
        repeat: true
        onTriggered: {
            if (!batteryProcess.running) {
                batteryProcess.running = true;
            }
        }
    }

    // =========================================================================
    // Fallback Engine: Subprocess & Zero-Orphan Execution
    // =========================================================================
    Process {
        id: btProcess
        stdinEnabled: false

        stdout: SplitParser {
            onRead: (data) => {
                const line = data.trim();
                if (!line) return;
                root._parseBtLine(line);
            }
        }

        onExited: (exitCode, exitStatus) => {
            root._isBusy = false;
            root.devicesChanged();

            if (root._pendingCommand !== "") {
                const nextCmd = root._pendingCommand;
                root._pendingCommand = "";
                root._executeFallback(nextCmd);
            }
        }
    }

    property bool _isBusy: false
    property string _pendingCommand: ""
    property var _tempPaired: []
    property var _tempDiscovered: []

    function _executeFallback(cmd: string): void {
        if (btProcess.running) {
            root._pendingCommand = cmd;
            return;
        }
        root._isBusy = true;
        btProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash",
            "-c",
            "exec " + cmd + " < /dev/null"
        ];
        btProcess.running = true;
    }

    function _parseBtLine(line: string): void {
        // Parse 'Device <MAC> <Alias>' from bluetoothctl devices
        const parts = line.split(" ");
        if (parts.length >= 3 && parts[0] === "Device") {
            const mac = parts[1];
            const alias = parts.slice(2).join(" ");
            const upperMac = mac.toUpperCase();
            const battery = root._batteryMap[upperMac] !== undefined ? root._batteryMap[upperMac] : null;
            root._tempPaired.push({
                mac: mac,
                alias: alias,
                icon: "bluetooth",
                paired: true,
                connected: false,
                battery: battery
            });
            root.pairedDevices = root._tempPaired;
        }
    }

    function _refreshBt(): void {
        root._tempPaired = [];
        _executeFallback("bluetoothctl devices Paired 2>/dev/null || true");
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================

    /**
     * Eager initialization hook invoked during ShellRoot startup
     */
    function init(): void {
        if (!batteryProcess.running) {
            batteryProcess.running = true;
        }
        _syncFromNative();
        _refreshBt();
    }

    /**
     * Toggle Bluetooth controller power state
     */
    function togglePower(): void {
        const targetState = !root.enabled;
        root.enabled = targetState;

        if (!targetState) {
            root.discovering = false;
            root.connectedCount = 0;
            // Mark all devices disconnected
            const updated = [];
            for (let i = 0; i < root.pairedDevices.length; i++) {
                const d = root.pairedDevices[i];
                updated.push({
                    mac: d.mac,
                    alias: d.alias,
                    icon: d.icon,
                    paired: d.paired,
                    connected: false,
                    battery: d.battery
                });
            }
            root.pairedDevices = updated;
            root.devicesChanged();
        }

        if (_adapter && typeof _adapter.enabled !== "undefined") {
            try {
                _adapter.enabled = targetState;
            } catch (e) {
                // Fallback
            }
        }

        const cmd = targetState ? "bluetoothctl power on" : "bluetoothctl power off";
        _executeFallback(cmd);
    }

    /**
     * Start Bluetooth device discovery
     */
    function startDiscovery(): void {
        if (!root.enabled) return;
        root.discovering = true;

        if (_adapter && typeof _adapter.discovering !== "undefined") {
            try {
                _adapter.discovering = true;
            } catch (e) {
                // Fallback
            }
        }

        _executeFallback("bluetoothctl scan on 2>/dev/null || true");
    }

    /**
     * Stop Bluetooth device discovery
     */
    function stopDiscovery(): void {
        root.discovering = false;

        if (_adapter && typeof _adapter.discovering !== "undefined") {
            try {
                _adapter.discovering = false;
            } catch (e) {
                // Fallback
            }
        }

        _executeFallback("bluetoothctl scan off 2>/dev/null || true");
    }

    /**
     * Connect to Bluetooth device by MAC address
     * @param mac - Device MAC address
     */
    function connect(mac: string): void {
        if (!mac || !root.enabled) return;

        root.connectingMac = mac;
        connectingTimeoutTimer.restart();

        // Try native connect
        if (root._nativeDevices) {
            for (let i = 0; i < root._nativeDevices.length; i++) {
                const dev = root._nativeDevices[i];
                if (dev && dev.address === mac) {
                    try {
                        dev.connect();
                    } catch (e) {
                        // Fallback
                    }
                    break;
                }
            }
        }

        // Subprocess connect
        _executeFallback("bluetoothctl connect " + mac + " 2>/dev/null || true");

        // Scan battery
        if (!batteryProcess.running) {
            batteryProcess.running = true;
        }
    }

    /**
     * Disconnect Bluetooth device by MAC address
     * @param mac - Device MAC address
     */
    function disconnect(mac: string): void {
        if (!mac) return;

        if (root.connectingMac === mac) {
            root.connectingMac = "";
        }

        // Try native disconnect
        if (root._nativeDevices) {
            for (let i = 0; i < root._nativeDevices.length; i++) {
                const dev = root._nativeDevices[i];
                if (dev && dev.address === mac) {
                    try {
                        dev.disconnect();
                    } catch (e) {
                        // Fallback
                    }
                    break;
                }
            }
        }

        // Update local state
        const updated = [];
        for (let i = 0; i < root.pairedDevices.length; i++) {
            const d = root.pairedDevices[i];
            const isTarget = (d.mac === mac);
            updated.push({
                mac: d.mac,
                alias: d.alias,
                icon: d.icon,
                paired: d.paired,
                connected: isTarget ? false : d.connected,
                battery: d.battery
            });
            if (isTarget) {
                root.deviceDisconnected(d.mac);
            }
        }
        root.pairedDevices = updated;
        root.devicesChanged();

        _executeFallback("bluetoothctl disconnect " + mac + " 2>/dev/null || true");
    }

    /**
     * Pair with Bluetooth device by MAC address
     * @param mac - Device MAC address
     */
    function pair(mac: string): void {
        if (!mac || !root.enabled) return;

        if (root._nativeDevices) {
            for (let i = 0; i < root._nativeDevices.length; i++) {
                const dev = root._nativeDevices[i];
                if (dev && dev.address === mac) {
                    try {
                        dev.pair();
                        return;
                    } catch (e) {
                        // Fallback
                    }
                }
            }
        }

        _executeFallback("bluetoothctl pair " + mac + " 2>/dev/null || true");
    }

    Component.onDestruction: {
        if (btProcess.running) btProcess.running = false;
    }
}
