pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper

Singleton {
    id: root

    property bool enabled: true
    property var values: []
    property int barCount: 24
    property bool hasAudio: false
    property bool isIdle: true
    property int idleCount: 0

    property int mode: 0
    property string palette: "rainbow"
    property bool widgetVisible: false
    property bool pinOnTop: false
    property string targetScreen: ""
    property real posX: 80
    property real posY: 120

    readonly property string configPath: Quickshell.env("HOME") + "/.config/quickshell/quasar/visualizer/cava.conf"
    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/quasar/visualizer/state.json"

    readonly property var modeNames: [
        "Mirrored Rainbow",
        "Rainbow Bars",
        "Ice Monochrome",
        "Smooth Curve",
        "Neon Line",
        "Mountain Wave"
    ]

    readonly property var palettesList: ["rainbow", "accent", "sunset", "ice"]

    FileView {
        id: stateFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + stateFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + stateFile.path + ": " + FileViewError.toString(error));
        }
        path: root.statePath
        watchChanges: true
        preload: true

        onLoaded: {
            try {
                const txt = stateFile.text();
                if (txt && txt.trim().length > 0) {
                    const data = JSON.parse(txt);
                    if (typeof data.x === "number") root.posX = data.x;
                    if (typeof data.y === "number") root.posY = data.y;
                    if (typeof data.mode === "number") root.mode = data.mode;
                    if (typeof data.palette === "string") root.palette = data.palette;
                    if (typeof data.visible === "boolean") root.widgetVisible = data.visible;
                    if (typeof data.pinOnTop === "boolean") root.pinOnTop = data.pinOnTop;
                    if (typeof data.targetScreen === "string") root.targetScreen = data.targetScreen;
                }
            } catch (e) {}
        }
    }

    function saveState(): void {
        try {
            const data = {
                x: Math.round(root.posX),
                y: Math.round(root.posY),
                mode: root.mode,
                palette: root.palette,
                visible: root.widgetVisible,
                pinOnTop: root.pinOnTop,
                targetScreen: root.targetScreen
            };
            stateFile.setText(JSON.stringify(data, null, 2));
        } catch (e) {}
    }

    function nextMode(): void {
        root.mode = (root.mode + 1) % 6;
        saveState();
    }

    function setMode(m: int): void {
        if (m >= 0 && m < 6) {
            root.mode = m;
            saveState();
        }
    }

    function nextPalette(): void {
        const idx = palettesList.indexOf(root.palette);
        root.palette = palettesList[(idx + 1) % palettesList.length];
        saveState();
    }

    function setPalette(p: string): void {
        if (palettesList.indexOf(p) >= 0) {
            root.palette = p;
            saveState();
        }
    }

    function toggleVisible(): void {
        root.widgetVisible = !root.widgetVisible;
        saveState();
    }

    function togglePin(): void {
        root.pinOnTop = !root.pinOnTop;
        saveState();
    }

    function nextScreen(): void {
        const screens = Quickshell.screens;
        if (!screens || screens.length <= 1) return;
        const currentIdx = screens.findIndex(s => s.name === root.targetScreen);
        const nextIdx = (currentIdx + 1) % screens.length;
        root.targetScreen = screens[nextIdx].name;
        saveState();
    }

    readonly property bool isNeeded: (typeof GlobalService !== "undefined" && GlobalService.leftCenterOpen)
        || root.widgetVisible
        || (typeof AudiobookService !== "undefined" && AudiobookService.isPlaying)

    onIsNeededChanged: {
        if (isNeeded) {
            stopTimer.stop();
            if (root.enabled && !cavaProc.running) {
                cavaProc.running = true;
            }
        } else {
            stopTimer.restart();
        }
    }

    Timer {
        id: stopTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (!root.isNeeded) {
                cavaProc.running = false;
                root.values = [];
            }
        }
    }

    function init(): void {
        if (!cavaProc.running && root.enabled && root.isNeeded) {
            cavaProc.running = true;
        }
    }

    Process {
        id: cavaProc
        running: root.enabled && (root.isNeeded || stopTimer.running)
        command: ProcessHelper.wrapCommand(["cava", "-p", root.configPath])
        stdinEnabled: false

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (data) => {
                const line = data.trim();
                if (!line) return;
                const parts = line.split(";");
                const len = parts.length > 0 && parts[parts.length - 1] === "" ? parts.length - 1 : parts.length;
                const arr = new Array(len);
                let sum = 0;
                for (let i = 0; i < len; i++) {
                    const v = parseInt(parts[i], 10) || 0;
                    arr[i] = v;
                    sum += v;
                }
                root.values = arr;
                if (sum > 0) {
                    root.hasAudio = true;
                    root.isIdle = false;
                    root.idleCount = 0;
                } else {
                    root.idleCount++;
                    if (root.idleCount > 40) {
                        root.hasAudio = false;
                        root.isIdle = true;
                    }
                }
            }
        }

        onExited: (code) => {
            if (root.enabled) {
                restartTimer.restart();
            }
        }
    }

    Timer {
        id: restartTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.enabled && root.isNeeded && !cavaProc.running) {
                cavaProc.running = true;
            }
        }
    }

    Component.onCompleted: {
        root.init();
    }
}
