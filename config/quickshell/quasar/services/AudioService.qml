pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper
import Quickshell.Services.Pipewire

/**
 * AudioService.qml - Quasar Quickshell Audio Singleton
 *
 * Implements a high-performance, push-driven PipeWire audio service wrapping
 * Quickshell.Services.Pipewire with PwObjectTracker, combined with a zero-orphan
 * wpctl fallback engine for maximum resilience.
 *
 * Extended in Phase 4 for sink/source enumeration and device routing.
 */
Singleton {
    id: root

    // =========================================================================
    // Native PipeWire Tracking Engine
    // =========================================================================
    // Registering default sink and source in PwObjectTracker forces libpipewire
    // to establish event subscriptions and push real-time audio property updates.
    PwObjectTracker {
        id: tracker
        objects: [
            Pipewire.defaultAudioSink,
            Pipewire.defaultAudioSource
        ].filter(obj => obj !== null && obj !== undefined)
    }

    // Direct typed object references
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    // Push-driven reactive audio properties (0ms native C++ binding)
    readonly property real volume: (sink && sink.audio) ? Number(sink.audio.volume) : 0.0
    readonly property bool muted: (sink && sink.audio) ? Boolean(sink.audio.muted) : false
    readonly property real micVolume: (source && source.audio) ? Number(source.audio.volume) : 0.0
    readonly property bool micMuted: (source && source.audio) ? Boolean(source.audio.muted) : false

    // Device identification strings
    readonly property string sinkName: sink ? (sink.description || sink.nickname || sink.name || "Default Output") : "No Output Device"
    readonly property string sourceName: source ? (source.description || source.nickname || source.name || "Default Input") : "No Input Device"

    // Subsystem readiness flag (Phase 1 Invariant)
    readonly property bool ready: Pipewire.ready && sink !== null

    // Public Signals (Phase 1 Invariant)
    signal audioChanged(real volume, bool muted)
    signal micChanged(real micVolume, bool micMuted)

    // Reactive property change hooks
    onVolumeChanged: {
        root.audioChanged(root.volume, root.muted);
    }
    onMutedChanged: {
        root.audioChanged(root.volume, root.muted);
    }
    onMicVolumeChanged: {
        root.micChanged(root.micVolume, root.micMuted);
    }
    onMicMutedChanged: {
        root.micChanged(root.micVolume, root.micMuted);
    }

    // =========================================================================
    // Phase 4 Extensions: Sink & Source Device Enumeration
    // =========================================================================
    readonly property var availableSinks: _computeAvailableSinks()
    readonly property var availableSources: _computeAvailableSources()

    function _computeAvailableSinks(): var {
        const rawNodes = (typeof Pipewire !== "undefined" && Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const result = [];
        for (let i = 0; i < rawNodes.length; i++) {
            const n = rawNodes[i];
            if (!n || n.isStream) continue;
            // PipeWire says what each node is; believe it when it does. The
            // isSink flag was letting microphones into the output list, which
            // is how a sound menu ends up offering to play through a mic.
            const mediaClass = (n.properties && n.properties["media.class"]) || "";
            const isAudioSink = mediaClass !== ""
                ? mediaClass === "Audio/Sink"
                : Boolean(n.isSink);
            if (isAudioSink) {
                result.push({
                    id: n.id,
                    name: n.name || ("sink-" + n.id),
                    description: n.description || n.nickname || n.name || ("Output Device " + n.id),
                    isDefault: Boolean(root.sink && (root.sink.id === n.id || root.sink.name === n.name)),
                    node: n
                });
            }
        }
        return (result.length > 1) ? result : (root._fallbackSinks.length > 0 ? root._fallbackSinks : result);
    }

    function _computeAvailableSources(): var {
        const rawNodes = (typeof Pipewire !== "undefined" && Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const result = [];
        for (let i = 0; i < rawNodes.length; i++) {
            const n = rawNodes[i];
            if (!n || n.isStream || n.isSink) continue;
            const isAudioSource = (n.properties && n.properties["media.class"] === "Audio/Source") ||
                (n.type && typeof PwNodeType !== "undefined" && (n.type & PwNodeType.AudioSource));
            if (isAudioSource) {
                result.push({
                    id: n.id,
                    name: n.name || ("source-" + n.id),
                    description: n.description || n.nickname || n.name || ("Input Device " + n.id),
                    isDefault: Boolean(root.source && (root.source.id === n.id || root.source.name === n.name)),
                    node: n
                });
            }
        }
        return (result.length > 1) ? result : (root._fallbackSources.length > 0 ? root._fallbackSources : result);
    }

    property var _fallbackSinks: []
    property var _fallbackSources: []

    Process {
        id: deviceScannerProcess
        command: ["python3", "-c", "import json, subprocess\n"
            + "try: s = json.loads(subprocess.check_output(['pactl', '-f', 'json', 'list', 'sinks']))\nexcept: s = []\n"
            + "try: src = json.loads(subprocess.check_output(['pactl', '-f', 'json', 'list', 'sources']))\nexcept: src = []\n"
            + "src = [x for x in src if not x.get('name', '').endswith('.monitor')]\n"
            + "print(json.dumps({'sinks': [{'id': x.get('index'), 'name': x.get('name'), 'description': x.get('description', x.get('name'))} for x in s], "
            + "'sources': [{'id': x.get('index'), 'name': x.get('name'), 'description': x.get('description', x.get('name'))} for x in src]}))"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const parsed = JSON.parse(data);
                    if (Array.isArray(parsed.sinks)) root._fallbackSinks = parsed.sinks;
                    if (Array.isArray(parsed.sources)) root._fallbackSources = parsed.sources;
                } catch(e) {}
            }
        }
    }

    function refreshDevices(): void {
        if (!deviceScannerProcess.running) {
            deviceScannerProcess.running = true;
        }
    }

    Timer {
        id: deviceScanTimer
        interval: 10000
        repeat: true
        running: true
        onTriggered: root.refreshDevices()
    }

    // =========================================================================
    // Single-Flight Subprocess Fallback Engine (Zero-Orphan Invariant)
    // =========================================================================
    Process {
        id: fallbackProcess
        stdinEnabled: false

        onExited: (exitCode, exitStatus) => {
            root._isBusy = false;
            if (root._pendingCommand !== "") {
                const nextCmd = root._pendingCommand;
                root._pendingCommand = "";
                root._executeFallback(nextCmd);
            }
        }
    }

    property bool _isBusy: false
    property string _pendingCommand: ""

    function _executeFallback(cmd: string): void {
        if (fallbackProcess.running) {
            root._pendingCommand = cmd;
            return;
        }
        root._isBusy = true;
        fallbackProcess.command = [
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/pdeathsig_wrapper",
            "bash",
            "-c",
            "exec " + cmd + " < /dev/null"
        ];
        fallbackProcess.running = true;
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================

    /**
     * Set master audio sink volume
     * @param val - Target volume level clamped to [0.0, 1.5]
     */
    function setVolume(val: real): void {
        const target = Math.max(0.0, Math.min(2.0, Number(val)));
        if (sink && sink.audio) {
            sink.audio.volume = target;
            if (target > 0.0 && sink.audio.muted) {
                sink.audio.muted = false;
            }
        } else {
            root._executeFallback("wpctl set-volume @DEFAULT_AUDIO_SINK@ " + target.toFixed(2));
        }
    }

    /**
     * Increment master audio sink volume
     * @param step - Optional step delta (default: +0.02 / +2%)
     */
    function incrementVolume(step: real): void {
        const delta = (step !== undefined && Number(step) > 0.0) ? Number(step) : 0.02;
        setVolume(root.volume + delta);
    }

    /**
     * Decrement master audio sink volume
     * @param step - Optional step delta (default: -0.02 / -2%)
     */
    function decrementVolume(step: real): void {
        const delta = (step !== undefined && Number(step) > 0.0) ? Number(step) : 0.02;
        setVolume(root.volume - delta);
    }

    /**
     * Toggle master audio sink mute status
     */
    function toggleMute(): void {
        if (sink && sink.audio) {
            sink.audio.muted = !sink.audio.muted;
        } else {
            root._executeFallback("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle");
        }
    }

    /**
     * Set master audio source (microphone) volume
     * @param val - Target microphone volume clamped to [0.0, 1.0]
     */
    function setMicVolume(val: real): void {
        const target = Math.max(0.0, Math.min(1.0, Number(val)));
        if (source && source.audio) {
            source.audio.volume = target;
            if (target > 0.0 && source.audio.muted) {
                source.audio.muted = false;
            }
        } else {
            root._executeFallback("wpctl set-volume @DEFAULT_AUDIO_SOURCE@ " + target.toFixed(2));
        }
    }

    /**
     * Increment master audio source (microphone) volume
     * @param step - Optional step delta (default: +0.05 / +5%)
     */
    function incrementMicVolume(step: real): void {
        const delta = (step !== undefined && Number(step) > 0.0) ? Number(step) : 0.05;
        setMicVolume(root.micVolume + delta);
    }

    /**
     * Decrement master audio source (microphone) volume
     * @param step - Optional step delta (default: -0.05 / -5%)
     */
    function decrementMicVolume(step: real): void {
        const delta = (step !== undefined && Number(step) > 0.0) ? Number(step) : 0.05;
        setMicVolume(root.micVolume - delta);
    }

    /**
     * Toggle master audio source (microphone) mute status
     */
    function toggleMicMute(): void {
        if (source && source.audio) {
            source.audio.muted = !source.audio.muted;
        } else {
            root._executeFallback("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle");
        }
    }

    /**
     * Set the default audio sink (output device)
     * @param identifier - Node ID (number), device name (string), or node object
     */
    function setDefaultSink(identifier: var): void {
        if (!identifier) return;
        const rawNodes = (typeof Pipewire !== "undefined" && Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        let targetNode = null;
        for (let i = 0; i < rawNodes.length; i++) {
            const n = rawNodes[i];
            if (n && (n.id === Number(identifier) || n.name === String(identifier) || n.description === String(identifier))) {
                targetNode = n;
                break;
            }
        }
        if (targetNode && typeof Pipewire !== "undefined") {
            try {
                Pipewire.preferredDefaultAudioSink = targetNode;
            } catch (e) {
            }
        }
        const id = targetNode ? targetNode.id : (typeof identifier === "number" || !isNaN(Number(identifier)) ? Number(identifier) : null);
        const name = targetNode ? targetNode.name : String(identifier);
        if (id !== null && !isNaN(id)) {
            root._executeFallback("wpctl set-default " + id + " 2>/dev/null; pactl set-default-sink '" + name + "' 2>/dev/null || true");
        } else {
            root._executeFallback("pactl set-default-sink '" + name + "' 2>/dev/null || true");
        }
    }

    /**
     * Set the default audio source (microphone device)
     * @param identifier - Node ID (number), device name (string), or node object
     */
    function setDefaultSource(identifier: var): void {
        if (!identifier) return;
        const rawNodes = (typeof Pipewire !== "undefined" && Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        let targetNode = null;
        for (let i = 0; i < rawNodes.length; i++) {
            const n = rawNodes[i];
            if (n && (n.id === Number(identifier) || n.name === String(identifier) || n.description === String(identifier))) {
                targetNode = n;
                break;
            }
        }
        if (targetNode && typeof Pipewire !== "undefined") {
            try {
                Pipewire.preferredDefaultAudioSource = targetNode;
            } catch (e) {
            }
        }
        const id = targetNode ? targetNode.id : (typeof identifier === "number" || !isNaN(Number(identifier)) ? Number(identifier) : null);
        const name = targetNode ? targetNode.name : String(identifier);
        if (id !== null && !isNaN(id)) {
            root._executeFallback("wpctl set-default " + id + " 2>/dev/null; pactl set-default-source '" + name + "' 2>/dev/null || true");
        } else {
            root._executeFallback("pactl set-default-source '" + name + "' 2>/dev/null || true");
        }
    }

    /**
     * Eager initialization hook invoked during ShellRoot startup
     */
    function init(): void {
        root.refreshDevices();
        if (Pipewire.ready) {
            root.audioChanged(root.volume, root.muted);
            root.micChanged(root.micVolume, root.micMuted);
        }
    }

    Component.onDestruction: {
        if (fallbackProcess.running) fallbackProcess.running = false;
    }
}
