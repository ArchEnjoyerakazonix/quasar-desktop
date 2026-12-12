pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper

Singleton {
    id: root

    property bool isPlaying: false
    property real masterVolume: 0.8
    property var volumes: ({
        "rain": 0.0,
        "thunder": 0.0,
        "campfire": 0.0,
        "wind": 0.0,
        "forest": 0.0,
        "waves": 0.0,
        "train": 0.0,
        "vinyl": 0.0,
        "brown": 0.0,
        "alpha": 0.0,
        "lofi": 0.0,
        "snow": 0.0,
        "blizzard": 0.0
    })

    property bool pomoActive: false
    property string pomoMode: "work"
    property int pomoRemaining: 1500
    property string activePreset: ""
    property var presetList: []
    property bool panelOpen: false
    property bool effectsEnabled: true

    FileView {
        id: effectsStateFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + effectsStateFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + effectsStateFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/ambientd/effects_state.json"
        watchChanges: true
        onFileChanged: effectsStateFile.reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(effectsStateFile.text());
                if (parsed && typeof parsed.enabled === "boolean") {
                    root.effectsEnabled = parsed.enabled;
                }
            } catch (e) {}
        }
    }

    function toggleEffects(): void {
        effectsEnabled = !effectsEnabled;
        try {
            effectsStateFile.setText(JSON.stringify({ enabled: effectsEnabled }));
        } catch (e) {}
    }

    property string lofiTrack: ""
    property int lofiCount: 0
    property int lofiIndex: 0
    property var lofiCatalog: []

    function nextLofi(): void {
        runCli(["next"]);
        syncTimer.restart();
    }

    function prevLofi(): void {
        runCli(["prev"]);
        syncTimer.restart();
    }

    function selectLofi(idx: int): void {
        runCli(["select", idx.toString()]);
        if (root.volumes["lofi"] <= 0.001) {
            root.setVolume("lofi", 0.5);
        }
        syncTimer.restart();
    }

    function togglePlay(): void {
        runCli(["toggle"]);
        root.isPlaying = !root.isPlaying;
        syncTimer.restart();
    }

    function setMaster(val: real): void {
        root.masterVolume = Math.max(0.0, Math.min(1.0, val));
        runCli(["master", root.masterVolume.toFixed(2)]);
        syncTimer.restart();
    }

    function setVolume(sound: string, val: real): void {
        const clamped = Math.max(0.0, Math.min(1.0, val));
        const newVols = Object.assign({}, root.volumes);
        newVols[sound] = clamped;
        root.volumes = newVols;
        if (clamped > 0.0) root.isPlaying = true;
        runCli(["volume", sound, clamped.toFixed(2)]);
        syncTimer.restart();
    }

    function loadPreset(name: string): void {
        root.activePreset = name;
        root.isPlaying = true;
        runCli(["preset", name]);
        syncTimer.restart();
    }

    function savePreset(name: string): void {
        runCli(["save-preset", name]);
        syncTimer.restart();
    }

    function deletePreset(id: string): void {
        if (root.activePreset === id) root.activePreset = "";
        runCli(["delete-preset", id]);
        syncTimer.restart();
    }

    function togglePomo(): void {
        runCli(["pomo", "toggle"]);
        root.pomoActive = !root.pomoActive;
        syncTimer.restart();
    }

    function resetPomo(): void {
        runCli(["pomo", "reset"]);
        root.pomoActive = false;
        root.pomoMode = "work";
        root.pomoRemaining = 1500;
        syncTimer.restart();
    }

    function runCli(args: var): void {
        const cmd = [Quickshell.env("HOME") + "/.local/bin/ambientctl"].concat(args);
        Quickshell.execDetached(cmd);
    }

    // ── Status Fetcher ────────────────────────────────────────────────────────
    property string _statusBuf: ""
    Process {
        id: statusProc
        stdinEnabled: false
        stdout: SplitParser {
            onRead: (data) => { root._statusBuf += data; }
        }
        onExited: (code) => {
            if (code === 0 && root._statusBuf.trim().length > 0) {
                try {
                    const res = JSON.parse(root._statusBuf.trim());
                    if (res.status === "ok" && res.data) {
                        const d = res.data;
                        root.isPlaying = Boolean(d.playing);
                        if (typeof d.master_volume === "number") root.masterVolume = d.master_volume;
                        if (d.volumes) root.volumes = d.volumes;
                        if (d.lofi_info) {
                            root.lofiTrack = d.lofi_info.title || "";
                            root.lofiCount = d.lofi_info.count || 0;
                            root.lofiIndex = d.lofi_info.index || 0;
                        }
                        if (d.pomodoro) {
                            root.pomoActive = Boolean(d.pomodoro.active);
                            root.pomoMode = d.pomodoro.mode || "work";
                            root.pomoRemaining = d.pomodoro.remaining || 1500;
                        }
                        if (d.active_preset !== undefined) root.activePreset = d.active_preset || "";
                        if (Array.isArray(d.preset_list) && d.preset_list.length > 0) {
                            root.presetList = d.preset_list;
                        }
                    }
                } catch (e) {
                    // ignore transient parse errors
                }
            }
            root._statusBuf = "";
        }
    }

    function refreshStatus(): void {
        if (statusProc.running) return;
        root._statusBuf = "";
        statusProc.command = ProcessHelper.wrapCommand([Quickshell.env("HOME") + "/.local/bin/ambientctl", "status"]);
        statusProc.running = true;
    }

    Timer {
        id: syncTimer
        interval: 250
        repeat: false
        onTriggered: root.refreshStatus()
    }

    Timer {
        id: pollTimer
        interval: 1000
        repeat: true
        running: root.panelOpen || root.pomoActive
        onTriggered: {
            if (root.pomoActive && root.pomoRemaining > 0) {
                root.pomoRemaining -= 1;
            }
            root.refreshStatus();
        }
    }

    FileView {
        id: lofiCatalogFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + lofiCatalogFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + lofiCatalogFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/ambientd/lofi_catalog.json"
        watchChanges: true
        onFileChanged: lofiCatalogFile.reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(lofiCatalogFile.text());
                if (Array.isArray(parsed)) {
                    root.lofiCatalog = parsed;
                }
            } catch (e) {
                console.warn("[AmbientService] Failed to load lofi catalog:", e);
            }
        }
    }

    FileView {
        id: presetsCatalogFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + presetsCatalogFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + presetsCatalogFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/ambientd/presets_catalog.json"
        watchChanges: true
        onFileChanged: presetsCatalogFile.reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(presetsCatalogFile.text());
                if (Array.isArray(parsed) && parsed.length > 0) {
                    root.presetList = parsed;
                }
            } catch (e) {
                console.warn("[AmbientService] Failed to load presets catalog:", e);
            }
        }
    }

    Component.onCompleted: {
        root.refreshStatus();
        lofiCatalogFile.reload();
        presetsCatalogFile.reload();
    }
}
