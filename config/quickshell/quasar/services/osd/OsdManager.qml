pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import ".."

/**
 * OsdManager.qml — Quasar OSD State Manager (Singleton)
 *
 * Responsibilities:
 * 1. Track which OSD type to display ("volume", "brightness", "mic", "kbd").
 * 2. Predictive debounce: coalesce rapid scroll/key events into smooth value transitions.
 * 3. Auto-dismiss timer with restart-on-interaction.
 * 4. Expose reactive properties for OsdView to bind to. Zero UI imports.
 */
Singleton {
    id: root

    // =========================================================================
    // Public Reactive State
    // =========================================================================

    /** Whether the OSD popup should be visible */
    readonly property bool visible: m_visible

    /** Current OSD type: "volume" | "brightness" | "mic" | "kbd" */
    readonly property string osdType: m_osdType

    /** Current display value normalized to [0.0, 1.0] (or up to 1.5 for volume) */
    readonly property real value: m_value

    /** Whether the current source is muted (volume/mic only) */
    readonly property bool muted: m_muted

    /** Icon name for the current OSD state (Material Symbols Rounded) */
    readonly property string icon: {
        switch (m_osdType) {
        case "volume":
            if (m_muted) return "volume_off";
            if (m_value <= 0.0) return "volume_mute";
            if (m_value < 0.5) return "volume_down";
            return "volume_up";
        case "brightness":
            if (m_value < 0.3) return "brightness_low";
            if (m_value < 0.7) return "brightness_medium";
            return "brightness_high";
        case "mic":
            return m_muted ? "mic_off" : "mic";
        case "kbd":
            return "keyboard";
        default:
            return "tune";
        }
    }

    /** Human-readable label */
    readonly property string label: {
        switch (m_osdType) {
        case "volume": return "Volume";
        case "brightness": return "Brightness";
        case "mic": return "Microphone";
        case "kbd": return "Keyboard";
        default: return "";
        }
    }

    /** Display percentage (0-100, or up to 150 for volume) */
    readonly property int displayPercent: Math.round(m_value * 100)

    // =========================================================================
    // Public Signals
    // =========================================================================
    signal osdTriggered(string type, real value, bool muted)
    signal osdDismissed()

    // =========================================================================
    // Configuration
    // =========================================================================

    /** Auto-dismiss timeout in milliseconds */
    property int dismissTimeout: 2000

    /** Minimum interval between visual updates (debounce window) */
    property int debounceMs: 16

    // =========================================================================
    // Private State
    // =========================================================================
    property bool m_visible: false
    property string m_osdType: "volume"
    property real m_value: 0.0
    property bool m_muted: false

    // Debounce: store latest pending values, flush on timer
    property bool m_hasPending: false
    property string m_pendingType: ""
    property real m_pendingValue: 0.0
    property bool m_pendingMuted: false

    // =========================================================================
    // Public API
    // =========================================================================

    /**
     * Trigger or update the OSD with new values.
     * Coalesces rapid calls via debounce timer.
     */
    function show(type: string, value: real, muted: bool): void {
        root.m_pendingType = type;
        root.m_pendingValue = value;
        root.m_pendingMuted = (muted !== undefined) ? muted : false;

        if (!debounceTimer.running) {
            // First event in a burst — apply immediately
            root._applyPending();
            debounceTimer.start();
        } else {
            // Subsequent events during debounce window — just store
            root.m_hasPending = true;
        }
    }

    /** Immediately dismiss the OSD */
    function dismiss(): void {
        dismissTimer.stop();
        debounceTimer.stop();
        root.m_visible = false;
        root.m_hasPending = false;
        root.osdDismissed();
    }

    // =========================================================================
    // Internal Methods
    // =========================================================================

    function _applyPending(): void {
        root.m_osdType = root.m_pendingType;
        root.m_value = root.m_pendingValue;
        root.m_muted = root.m_pendingMuted;
        root.m_visible = true;
        root.m_hasPending = false;

        // Restart auto-dismiss countdown
        dismissTimer.restart();

        root.osdTriggered(root.m_osdType, root.m_value, root.m_muted);
    }

    // =========================================================================
    // Timers
    // =========================================================================

    /** Debounce timer: after firing, flush any pending update */
    Timer {
        id: debounceTimer
        interval: root.debounceMs
        repeat: false
        onTriggered: {
            if (root.m_hasPending) {
                root._applyPending();
                // Restart debounce for continued rapid input
                debounceTimer.start();
            }
        }
    }

    /** Auto-dismiss timer */
    Timer {
        id: dismissTimer
        interval: root.dismissTimeout
        repeat: false
        onTriggered: {
            root.m_visible = false;
            root.osdDismissed();
        }
    }

    // =========================================================================
    // Service Connections (push-driven wiring)
    // =========================================================================

    Connections {
        target: AudioService
        function onAudioChanged(volume, muted) {
            if (!AudioService.ready) return;
            root.show("volume", volume, muted);
        }
        function onMicChanged(micVolume, micMuted) {
            if (!AudioService.ready) return;
            root.show("mic", micVolume, micMuted);
        }
    }

    Connections {
        target: BrightnessService
        function onBrightnessChanged(brightness) {
            root.show("brightness", brightness, false);
        }
        function onKbdLevelChanged(brightness) {
            root.show("kbd", brightness, false);
        }
    }
}
