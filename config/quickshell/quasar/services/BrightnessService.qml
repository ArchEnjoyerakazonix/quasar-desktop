pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper

/**
 * BrightnessService.qml - Quasar Quickshell Brightness Singleton
 *
 * Implements zero-polling, event-driven kernel udev tracking for display and keyboard backlights
 * combined with single-flight brightnessctl execution and request coalescing.
 */
Singleton {
    id: root

    // =========================================================================
    // Hardware Sysfs Paths & Configuration
    // =========================================================================
    property string screenDevice: ""
    property string screenBrightnessPath: "/sys/class/backlight/" + screenDevice + "/brightness"
    property string screenMaxPath: "/sys/class/backlight/" + screenDevice + "/max_brightness"

    // Optional keyboard backlight configuration
    property string kbdDevice: ""
    property string kbdBrightnessPath: ""
    property string kbdMaxPath: ""

    // =========================================================================
    // Hardware State Properties
    // =========================================================================
    property int screenRaw: 0
    property int screenMax: 0
    readonly property real screenBrightness: screenMax > 0 ? Math.max(0.01, Math.min(1.0, screenRaw / screenMax)) : 0.5

    property bool hasKeyboardBacklight: false
    property int kbdRaw: 0
    property int kbdMax: 1
    readonly property real kbdBrightness: (hasKeyboardBacklight && kbdMax > 0) ? Math.max(0.0, Math.min(1.0, kbdRaw / kbdMax)) : 0.0

    readonly property bool ready: screenMax > 0

    // =========================================================================
    // Public Signals (Contract Alignment)
    // =========================================================================
    signal brightnessChanged(real brightness)
    signal kbdLevelChanged(real brightness)

    Process {
        id: detectScreen
        command: ["python3", "-c", "from pathlib import Path; p=Path('/sys/class/backlight'); print(next((x.name for x in sorted(p.iterdir()) if (x/'brightness').exists() and (x/'max_brightness').exists()), '') if p.exists() else '')"]
        stdout: StdioCollector { id: screenDeviceOutput }
        onExited: code => {
            const device = code === 0 ? screenDeviceOutput.text.trim() : "";
            root.screenDevice = device;
            if (device) { initMaxProc.running = true; readBrightnessProc.running = true; }
        }
    }

    onScreenBrightnessChanged: {
        root.brightnessChanged(root.screenBrightness);
    }
    onKbdBrightnessChanged: {
        root.kbdLevelChanged(root.kbdBrightness);
    }

    // =========================================================================
    // Event-Driven Kernel Udev Subprocess Monitor (Zero-Polling)
    // =========================================================================
    Process {
        id: udevProc
        running: true
        stdinEnabled: false
        command: [
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/pdeathsig_wrapper",
            "udevadm", "monitor", "--udev", "--subsystem-match=backlight"
        ]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                if (line.includes("change") && line.includes("backlight")) {
                    if (readBrightnessProc.running) {
                        root._readPending = true;
                    } else {
                        readBrightnessProc.running = true;
                    }
                }
            }
        }
    }

    property bool _readPending: false

    // Asynchronous single-flight hardware reader
    Process {
        id: readBrightnessProc
        stdinEnabled: false
        command: [
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/pdeathsig_wrapper",
            "cat", root.screenBrightnessPath
        ]

        stdout: StdioCollector {
            id: readCollector
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                const val = parseInt(readCollector.text.trim(), 10);
                if (!isNaN(val) && val >= 0) {
                    root.screenRaw = val;
                }
            }
            if (root._readPending) {
                root._readPending = false;
                readBrightnessProc.running = true;
            }
        }
    }

    // Hardware max brightness initializer
    Process {
        id: initMaxProc
        stdinEnabled: false
        command: [
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/pdeathsig_wrapper",
            "cat", root.screenMaxPath
        ]

        stdout: StdioCollector {
            id: maxCollector
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                const val = parseInt(maxCollector.text.trim(), 10);
                if (!isNaN(val) && val > 0) {
                    root.screenMax = val;
                }
            }
        }
    }

    // =========================================================================
    // Single-Flight Process Execution Engine (Zero-Orphan Invariant)
    // =========================================================================
    Process {
        id: brightnessProcess
        stdinEnabled: false

        onExited: (exitCode, exitStatus) => {
            root._isBusy = false;
            if (exitCode !== 0 && root.screenDevice && !readBrightnessProc.running)
                readBrightnessProc.running = true;
            // Drain pending coalesced request if queued during execution
            if (root._pendingScreenPercent !== null) {
                const nextVal = root._pendingScreenPercent;
                root._pendingScreenPercent = null;
                root._dispatchScreenBrightness(nextVal);
            } else if (root._pendingKbdPercent !== null) {
                const nextVal = root._pendingKbdPercent;
                root._pendingKbdPercent = null;
                root._dispatchKbdBrightness(nextVal);
            }
        }
    }

    property bool _isBusy: false
    property var _pendingScreenPercent: null
    property var _pendingKbdPercent: null

    function _dispatchScreenBrightness(pct: int): void {
        if (brightnessProcess.running) {
            root._pendingScreenPercent = pct;
            return;
        }
        root._isBusy = true;
        brightnessProcess.command = [
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/pdeathsig_wrapper",
            "brightnessctl", "--device=" + root.screenDevice, "set", pct + "%", "--quiet"
        ];
        brightnessProcess.running = true;
    }

    function _dispatchKbdBrightness(pct: int): void {
        if (!root.hasKeyboardBacklight || !root.kbdDevice) return;
        if (brightnessProcess.running) {
            root._pendingKbdPercent = pct;
            return;
        }
        root._isBusy = true;
        brightnessProcess.command = [
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/pdeathsig_wrapper",
            "brightnessctl", "--device=" + root.kbdDevice, "set", pct + "%", "--quiet"
        ];
        brightnessProcess.running = true;
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================

    /**
     * Set screen brightness percentage
     * @param val - Target brightness clamped to [0.01, 1.0] (1% to 100%)
     */
    function setScreenBrightness(val: real): void {
        if (!root.ready || !root.screenDevice) return;
        const clamped = Math.max(0.01, Math.min(1.0, Number(val)));
        const pct = Math.round(clamped * 100);
        if (root.screenMax > 0) {
            root.screenRaw = Math.round((pct / 100.0) * root.screenMax);
        }
        root._dispatchScreenBrightness(pct);
    }

    /**
     * Increment screen brightness
     * @param step - Optional step delta (default: +0.05 / +5%)
     */
    function incrementScreenBrightness(step: real): void {
        const delta = (step !== undefined && Number(step) > 0.0) ? Number(step) : 0.05;
        setScreenBrightness(root.screenBrightness + delta);
    }

    /**
     * Decrement screen brightness
     * @param step - Optional step delta (default: -0.05 / -5%)
     */
    function decrementScreenBrightness(step: real): void {
        const delta = (step !== undefined && Number(step) > 0.0) ? Number(step) : 0.05;
        setScreenBrightness(root.screenBrightness - delta);
    }

    /**
     * Set keyboard backlight level
     * @param val - Target keyboard brightness clamped to [0.0, 1.0]
     */
    function setKbdBrightness(val: real): void {
        if (!root.hasKeyboardBacklight) return;
        const clamped = Math.max(0.0, Math.min(1.0, Number(val)));
        const pct = Math.round(clamped * 100);
        if (root.kbdMax > 0) {
            root.kbdRaw = Math.round((pct / 100.0) * root.kbdMax);
        }
        root._dispatchKbdBrightness(pct);
    }

    /**
     * Cycle keyboard backlight levels (0% -> 33% -> 66% -> 100% -> 0%)
     */
    function incrementKbdBrightness(): void {
        if (!root.hasKeyboardBacklight) return;
        let next = root.kbdBrightness + 0.33;
        if (next > 1.05) {
            next = 0.0;
        }
        setKbdBrightness(next);
    }

    /**
     * Eager initialization hook invoked during ShellRoot startup
     */
    function init(): void {
        if (!detectScreen.running) detectScreen.running = true;
    }

    Component.onCompleted: {
        init();
    }

    Component.onDestruction: {
        if (udevProc.running) udevProc.running = false;
        if (readBrightnessProc.running) readBrightnessProc.running = false;
        if (initMaxProc.running) initMaxProc.running = false;
        if (brightnessProcess.running) brightnessProcess.running = false;
    }
}
