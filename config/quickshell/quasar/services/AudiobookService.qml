pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper

Singleton {
    id: root

    property bool panelOpen: false
    property real anchorX: -1

    function formatChapterTitle(ch: int): string {
        const pat = LocaleService.t("audiobook.bar_chapter", "Ch. %1");
        return pat.indexOf("%1") !== -1 ? pat.replace("%1", ch) : (pat + ch);
    }

    property string status: "paused"
    property int currentChapter: 1
    property string currentTitle: root.formatChapterTitle(1)
    property real position: 0
    property real duration: 0
    property real speed: 1.0
    property real volume: 1.0
    property real _lastVolumeSetMs: 0
    property real _pendingVolume: -1
    property string playbackMode: "sequential"
    property string directory: Quickshell.env("HOME") + "/Music/Audiobooks"
    property string searchQuery: ""
    property string filterType: "all"
    property string rangeStart: "1"
    property string rangeEnd: "20"
    property var chapters: []
    property bool isLoading: false
    property var sleepTimer: ({ active: false, remaining_seconds: 0, after_chapter: false })

    readonly property bool isPlaying: root.status === "playing"

    function togglePanel(): void {
        root.panelOpen = !root.panelOpen;
        if (root.panelOpen) {
            refreshStatus();
            refreshCatalog();
        }
    }

    function togglePlay(): void {
        root.status = (root.status === "playing" ? "paused" : "playing");
        runCli(["toggle"]);
        statusTimer.restart();
    }

    function play(): void {
        root.status = "playing";
        runCli(["play"]);
        statusTimer.restart();
    }

    function pause(): void {
        root.status = "paused";
        runCli(["pause"]);
        statusTimer.restart();
    }

    function stop(): void {
        runCli(["stop"]);
        statusTimer.restart();
    }

    function nextChapter(): void {
        root.position = 0;
        runCli(["next"]);
        statusTimer.restart();
    }

    function prevChapter(): void {
        root.position = 0;
        runCli(["prev"]);
        statusTimer.restart();
    }

    function jumpChapter(ch: int): void {
        root.position = 0;
        root.currentChapter = ch;
        root.currentTitle = root.formatChapterTitle(ch);
        runCli(["jump", ch.toString()]);
        statusTimer.restart();
    }

    function seek(offset: string): void {
        const off = parseFloat(offset);
        if (!isNaN(off)) {
            if (offset.indexOf("+") !== -1 || offset.indexOf("-") !== -1) {
                root.position = Math.max(0, Math.min(root.duration, root.position + off));
            } else {
                root.position = Math.max(0, Math.min(root.duration, off));
            }
        }
        runCli(["seek", offset]);
        statusTimer.restart();
    }

    function setSpeed(spd: real): void {
        root.speed = spd;
        runCli(["speed", spd.toString()]);
    }

    function setVolume(val: real): void {
        const clamped = Math.max(0.0, Math.min(1.0, val));
        root.volume = clamped;
        root._lastVolumeSetMs = Date.now();
        root._pendingVolume = Math.round(clamped * 100);
        if (!volumeCommitTimer.running) {
            volumeCommitTimer.start();
        }
    }

    Timer {
        id: volumeCommitTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root._pendingVolume >= 0) {
                const v = root._pendingVolume;
                root._pendingVolume = -1;
                root.runCli(["volume", v.toString()]);
                statusTimer.restart();
            }
        }
    }

    function setMode(mode: string): void {
        root.playbackMode = mode;
        runCli(["set-mode", mode]);
    }

    function setRange(startCh: int, endCh: int): void {
        root.rangeStart = startCh.toString();
        root.rangeEnd = endCh.toString();
        runCli(["set-range", startCh.toString(), endCh.toString()]);
        statusTimer.restart();
        refreshCatalogTimer.restart();
    }

    function toggleChapter(ch: int): void {
        runCli(["toggle-chapter", ch.toString()]);
        refreshCatalogTimer.restart();
    }

    function setSleep(val: string): void {
        runCli(["sleep", val]);
        statusTimer.restart();
    }

    function setDirectory(dirPath: string): void {
        runCli(["set-dir", dirPath]);
        refreshCatalogTimer.restart();
        statusTimer.restart();
    }

    function runCli(args: var): void {
        const cmd = ["python3", (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/quasar/bookd/cli.py"].concat(args);
        Quickshell.execDetached(cmd);
    }

    // ── Status Fetcher ────────────────────────────────────────────────────────
    property string _statusJsonBuf: ""
    Process {
        id: statusProc
        stdinEnabled: false
        stdout: SplitParser {
            onRead: (data) => {
                root._statusJsonBuf += data;
            }
        }
        onExited: (code) => {
            if (code === 0 && root._statusJsonBuf.trim().length > 0) {
                try {
                    const d = JSON.parse(root._statusJsonBuf.trim());
                    root.status = d.status || "paused";
                    root.currentChapter = d.chapter || 1;
                    if (root.rangeStart === "1" && root.currentChapter !== 1) {
                        root.rangeStart = root.currentChapter.toString();
                        root.rangeEnd = (root.currentChapter + 19).toString();
                    }
                    root.currentTitle = d.title || root.formatChapterTitle(root.currentChapter);
                    root.position = d.position || 0;
                    root.duration = d.duration || 0;
                    root.speed = d.speed || 1.0;
                    if (Date.now() - root._lastVolumeSetMs > 1200 && typeof d.volume === "number") {
                        root.volume = Math.max(0.0, Math.min(1.0, d.volume / 100.0));
                    }
                    if (d.playback_mode) root.playbackMode = d.playback_mode;
                    if (d.directory) root.directory = d.directory;
                    if (d.sleep_timer) root.sleepTimer = d.sleep_timer;
                } catch (e) {
                    console.log("[AudiobookService] parse status error:", e);
                }
            }
            root._statusJsonBuf = "";
        }
    }

    function refreshStatus(): void {
        if (statusProc.running) return;
        root._statusJsonBuf = "";
        statusProc.command = ProcessHelper.wrapCommand([
            "python3",
            (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/quasar/bookd/cli.py",
            "json-status"
        ]);
        statusProc.running = true;
    }

    // ── Catalog Fetcher ───────────────────────────────────────────────────────
    property string _catalogJsonBuf: ""
    Process {
        id: catalogProc
        stdinEnabled: false
        stdout: SplitParser {
            onRead: (data) => {
                root._catalogJsonBuf += data;
            }
        }
        onExited: (code) => {
            root.isLoading = false;
            if (code === 0 && root._catalogJsonBuf.trim().length > 0) {
                try {
                    const list = JSON.parse(root._catalogJsonBuf.trim());
                    root.chapters = list;
                } catch (e) {
                    console.log("[AudiobookService] parse catalog error:", e);
                }
            }
            root._catalogJsonBuf = "";
        }
    }

    function refreshCatalog(): void {
        if (catalogProc.running) return;
        root.isLoading = true;
        root._catalogJsonBuf = "";
        const args = ["catalog-json"];
        if (root.searchQuery.trim().length > 0) {
            args.push("-q", root.searchQuery.trim());
        }
        if (root.filterType !== "all") {
            args.push("-f", root.filterType);
        }
        catalogProc.command = ProcessHelper.wrapCommand([
            "python3",
            (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/quasar/bookd/cli.py"
        ].concat(args));
        catalogProc.running = true;
    }

    Timer {
        id: statusTimer
        interval: 300
        repeat: false
        onTriggered: root.refreshStatus()
    }

    Timer {
        id: refreshCatalogTimer
        interval: 400
        repeat: false
        onTriggered: root.refreshCatalog()
    }

    Timer {
        id: pollTimer
        interval: 800
        repeat: true
        running: true
        onTriggered: root.refreshStatus()
    }

    onPanelOpenChanged: {
        if (root.panelOpen) {
            root.refreshStatus();
            root.refreshCatalog();
        }
    }

    Component.onCompleted: {
        root.refreshStatus();
    }
}
