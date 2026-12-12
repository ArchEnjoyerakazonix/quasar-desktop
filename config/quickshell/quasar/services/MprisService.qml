pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "."
import "ProcessHelper.js" as ProcessHelper

/**
 * MprisService.qml — Quasar Media Player Control Singleton
 *
 * Implements a dual-engine MPRIS media service:
 * 1. Primary Engine: Native Quickshell C++ bindings (Quickshell.Services.Mpris)
 * 2. Fallback Engine: Single-flight playerctl subprocess wrapped via ProcessHelper
 */
Singleton {
    id: root

    // =========================================================================
    // Primary Engine: Native Quickshell MPRIS Tracking
    // =========================================================================
    readonly property var _nativePlayers: (typeof Mpris !== "undefined" && Mpris.players) ? Mpris.players.values : []
    readonly property bool _hasNativePlayers: _nativePlayers && _nativePlayers.length > 0

    property string manualPlayerId: ""
    property string lastActivePlayerId: ""

    // Список всех доступных MPRIS-плееров в системе
    readonly property var availablePlayers: {
        if (!_hasNativePlayers) return [];
        return _nativePlayers.map(p => ({
            id: p.identity || p.desktopEntry || "unknown",
            name: (p.identity || p.desktopEntry || "Media Player").replace(/^Mozilla\s+/i, ""),
            isPlaying: Boolean(p.isPlaying || p.playbackState === 1),
            title: p.trackTitle || ""
        }));
    }

    function selectPlayer(id: string): void {
        root.manualPlayerId = id;
        root.lastActivePlayerId = id;
    }

    function cyclePlayer(): void {
        if (!root.availablePlayers || root.availablePlayers.length <= 1) return;
        const currId = root.activeNativePlayer ? (root.activeNativePlayer.identity || root.activeNativePlayer.desktopEntry || "") : "";
        let idx = root.availablePlayers.findIndex(p => p.id === currId);
        let nextIdx = (idx + 1) % root.availablePlayers.length;
        root.selectPlayer(root.availablePlayers[nextIdx].id);
    }

    // Выбор активного плеера:
    // 1. Плеер, который воспроизводит аудио прямо сейчас
    // 2. Если пользователь вручную переключил плеер кнопкой
    // 3. Плеер, который играл последним (чтобы при паузе карточка не сбрасывалась)
    // 4. Первый доступный плеер с треком
    readonly property var activeNativePlayer: {
        if (!_hasNativePlayers) return null;

        // 1. Ищем плеер, который активно играет прямо сейчас
        for (let i = 0; i < _nativePlayers.length; i++) {
            const p = _nativePlayers[i];
            if (p && (p.isPlaying || p.playbackState === 1)) {
                return p;
            }
        }

        // 2. Если выбран вручную через cyclePlayer
        if (root.manualPlayerId) {
            for (let i = 0; i < _nativePlayers.length; i++) {
                const p = _nativePlayers[i];
                if (p && (p.identity === root.manualPlayerId || p.desktopEntry === root.manualPlayerId)) {
                    return p;
                }
            }
        }

        // 3. Последний активный плеер
        if (root.lastActivePlayerId) {
            for (let i = 0; i < _nativePlayers.length; i++) {
                const p = _nativePlayers[i];
                if (p && (p.identity === root.lastActivePlayerId || p.desktopEntry === root.lastActivePlayerId)) {
                    return p;
                }
            }
        }

        // 4. Первый плеер с непустым треком
        for (let i = 0; i < _nativePlayers.length; i++) {
            const p = _nativePlayers[i];
            if (p && p.trackTitle && p.trackTitle !== "" && p.trackTitle !== "No Media Playing") {
                return p;
            }
        }

        return _nativePlayers[0] || null;
    }

    // =========================================================================
    // Public Reactive Properties
    // =========================================================================
    readonly property bool hasPlayer: activeNativePlayer !== null || _fallbackHasPlayer
    readonly property string activePlayer: activeNativePlayer ? (activeNativePlayer.identity || activeNativePlayer.desktopEntry || "Media Player") : _fallbackPlayer
    readonly property string trackTitle: activeNativePlayer ? (activeNativePlayer.trackTitle || "No Media Playing") : _fallbackTitle
    readonly property string trackArtist: activeNativePlayer ? (activeNativePlayer.trackArtist || "Unknown Artist") : _fallbackArtist
    readonly property string trackAlbum: activeNativePlayer ? (activeNativePlayer.trackAlbum || "") : _fallbackAlbum
    readonly property string trackArtUrl: activeNativePlayer ? (activeNativePlayer.trackArtUrl || "") : _fallbackArtUrl
    readonly property bool isPlaying: activeNativePlayer ? Boolean(activeNativePlayer.isPlaying) : _fallbackIsPlaying
    property real position: 0.0
    property real length: 0.0
    readonly property bool canControl: activeNativePlayer ? Boolean(activeNativePlayer.canControl) : true
    readonly property bool canGoNext: activeNativePlayer ? Boolean(activeNativePlayer.canGoNext) : true
    readonly property bool canGoPrevious: activeNativePlayer ? Boolean(activeNativePlayer.canGoPrevious) : true
    readonly property bool ready: true

    // =========================================================================
    // Live Position & Duration Synchronization
    // =========================================================================
    function _syncPositionAndLength(): void {
        if (activeNativePlayer) {
            root.position = Number(activeNativePlayer.position || 0.0);
            const l = Number(activeNativePlayer.length || 0.0);
            if (l > 0) root.length = l;
        } else {
            root.position = root._fallbackPosition;
            if (root._fallbackLength > 0) root.length = root._fallbackLength;
        }
    }

    Timer {
        id: positionTicker
        interval: 500
        repeat: true
        running: root.isPlaying
        triggeredOnStart: true
        onTriggered: root._syncPositionAndLength()
    }

    Connections {
        target: root.activeNativePlayer
        function onPositionChanged() { root._syncPositionAndLength(); }
        function onLengthChanged() { root._syncPositionAndLength(); }
        function onPlaybackStateChanged() { root._syncPositionAndLength(); }
        function onTrackChanged() { root._syncPositionAndLength(); }
        function onTrackTitleChanged() { root._syncPositionAndLength(); }
        function onIsPlayingChanged() { root._syncPositionAndLength(); }
    }

    onActiveNativePlayerChanged: {
        // Do not update an input of activeNativePlayer while its binding is
        // evaluating. Remember the selection after this evaluation completes.
        Qt.callLater(function() {
            const player = root.activeNativePlayer;
            const id = player ? (player.identity || player.desktopEntry || "") : "";
            if (id && id !== root.lastActivePlayerId) root.lastActivePlayerId = id;
        });
        root._syncPositionAndLength();
    }
    onIsPlayingChanged: {
        if (root.isPlaying && root.activeNativePlayer) {
            root.lastActivePlayerId = root.activeNativePlayer.identity || root.activeNativePlayer.desktopEntry || "";
        }
        root._syncPositionAndLength();
    }

    // =========================================================================
    // Fallback Engine: Subprocess & Zero-Orphan Execution
    // =========================================================================
    property bool _fallbackHasPlayer: false
    property string _fallbackPlayer: ""
    property string _fallbackTitle: "No Media Playing"
    property string _fallbackArtist: "Unknown Artist"
    property string _fallbackAlbum: ""
    property string _fallbackArtUrl: ""
    property bool _fallbackIsPlaying: false
    property real _fallbackPosition: 0.0
    property real _fallbackLength: 0.0

    Process {
        id: mprisProcess
        stdinEnabled: false

        stdout: SplitParser {
            onRead: (data) => {
                const line = data.trim();
                if (!line) return;
                const parts = line.split(";;");
                if (parts.length >= 4) {
                    root._fallbackHasPlayer = true;
                    root._fallbackPlayer = parts[0] || "Media Player";
                    root._fallbackIsPlaying = (parts[1] === "Playing");
                    root._fallbackTitle = parts[2] || "No Media Playing";
                    root._fallbackArtist = parts[3] || "Unknown Artist";
                    root._fallbackAlbum = parts[4] || "";
                    root._fallbackArtUrl = parts[5] || "";
                    root._fallbackPosition = (parts[6] && !isNaN(parts[6])) ? parseFloat(parts[6]) : 0.0;
                    root._fallbackLength = (parts[7] && !isNaN(parts[7])) ? (parseFloat(parts[7]) / 1000000.0) : 0.0;
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            root._isBusy = false;
            if (exitCode !== 0 && !_hasNativePlayers) {
                root._fallbackHasPlayer = false;
                root._fallbackPlayer = "";
                root._fallbackTitle = "No Media Playing";
                root._fallbackArtist = "Unknown Artist";
                root._fallbackAlbum = "";
                root._fallbackArtUrl = "";
                root._fallbackIsPlaying = false;
                root._fallbackPosition = 0.0;
                root._fallbackLength = 0.0;
            }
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
        if (mprisProcess.running) {
            root._pendingCommand = cmd;
            return;
        }
        root._isBusy = true;
        mprisProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash",
            "-c",
            "exec " + cmd + " < /dev/null"
        ];
        mprisProcess.running = true;
    }

    function _refreshFallback(): void {
        if (_hasNativePlayers) return;
        _executeFallback("playerctl metadata --format '{{playerName}};;{{status}};;{{title}};;{{artist}};;{{album}};;{{mpris:artUrl}};;{{position}};;{{mLength}}' 2>/dev/null || true");
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================

    /**
     * Eager initialization hook invoked during ShellRoot startup
     */
    function init(): void {
        _refreshFallback();
    }

    /**
     * Toggle play/pause on the active player
     */
    function playPause(): void {
        if (typeof AudiobookService !== "undefined" && root.activePlayer.toLowerCase().indexOf("bookd") !== -1) {
            AudiobookService.togglePlay();
            return;
        }
        if (activeNativePlayer && typeof activeNativePlayer.togglePlaying === "function") {
            activeNativePlayer.togglePlaying();
        } else {
            Quickshell.execDetached(["playerctl", "-p", root.activePlayer, "play-pause"]);
        }
    }

    /**
     * Skip to next track
     */
    function next(): void {
        if (typeof AudiobookService !== "undefined" && root.activePlayer.toLowerCase().indexOf("bookd") !== -1) {
            AudiobookService.nextChapter();
            return;
        }
        if (activeNativePlayer && typeof activeNativePlayer.next === "function") {
            activeNativePlayer.next();
        } else {
            Quickshell.execDetached(["playerctl", "-p", root.activePlayer, "next"]);
        }
    }

    /**
     * Skip to previous track
     */
    function previous(): void {
        if (typeof AudiobookService !== "undefined" && root.activePlayer.toLowerCase().indexOf("bookd") !== -1) {
            AudiobookService.prevChapter();
            return;
        }
        if (activeNativePlayer && typeof activeNativePlayer.previous === "function") {
            activeNativePlayer.previous();
        } else {
            Quickshell.execDetached(["playerctl", "-p", root.activePlayer, "previous"]);
        }
    }

    /**
     * Seek to target position (in seconds)
     * @param targetPosition - Target position in seconds
     */
    function seek(targetPosition: real): void {
        const pos = Math.max(0.0, Number(targetPosition));
        root.position = pos;
        if (typeof AudiobookService !== "undefined" && root.activePlayer.toLowerCase().indexOf("bookd") !== -1) {
            AudiobookService.seek(pos.toFixed(1));
            return;
        }
        if (activeNativePlayer && typeof activeNativePlayer.position !== "undefined") {
            activeNativePlayer.position = pos;
        } else {
            Quickshell.execDetached(["playerctl", "-p", root.activePlayer, "position", pos.toFixed(2)]);
        }
    }

    /**
     * Seek relative by offset in seconds (e.g. -10 or +30)
     */
    function seekRelative(offsetSec: real): void {
        const cur = root.position;
        const dur = root.length;
        const target = Math.max(0.0, Math.min(dur > 0 ? dur : 999999, cur + offsetSec));
        root.seek(target);
    }

    Component.onDestruction: {
        if (mprisProcess.running) mprisProcess.running = false;
    }
}
