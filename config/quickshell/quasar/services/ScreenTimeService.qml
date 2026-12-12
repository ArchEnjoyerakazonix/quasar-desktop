pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper
import "ScreenTimeMath.js" as ScreenTimeMath

Singleton {
    id: root
    property string statePath: Quickshell.env("HOME") + "/.config/quickshell/quasar/screentime/stats.json"
    property real weekTotalMinutes: 0
    property real todayMinutes: 0
    property var categories: ({})
    property var todayCategories: ({})
    property var apps: []
    property var data: null
    property bool loaded: false
    property string activeAppClass: ""
    property string activeAppTitle: ""
    property real lastPoll: 0
    property int unsavedTicks: 0
    property string hyprBuf: ""

    function formatTime(mins: real): string {
        const total = Math.round(Math.max(0, mins));
        return total >= 60 ? Math.floor(total / 60) + "h " + (total % 60) + "m" : total + "m";
    }
    function sync(): void {
        root.apps = root.data.apps.slice();
        root.weekTotalMinutes = root.data.weekTotalMinutes;
        root.todayMinutes = root.data.todayMinutes;
        root.categories = Object.assign({}, root.data.categories);
        root.todayCategories = Object.assign({}, root.data.todayCategories);
    }
    function saveState(): void {
        if (root.loaded && root.data) stateFile.setText(JSON.stringify(root.data, null, 2));
    }
    FileView {
        id: stateFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + stateFile.path + ": " + FileViewError.toString(error))
        path: root.statePath
        preload: true
        onLoaded: {
            if (root.loaded) return;
            let previous = null;
            try { previous = JSON.parse(stateFile.text()); } catch (e) {}
            root.data = ScreenTimeMath.load(previous, Date.now());
            root.loaded = true;
            root.sync();
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + stateFile.path + ": " + FileViewError.toString(error));
            if (root.loaded) return;
            root.data = ScreenTimeMath.load(null, Date.now());
            root.loaded = true;
            root.sync();
        }
    }
    Process {
        id: hyprProc
        command: ProcessHelper.wrapCommand(["hyprctl", "activewindow", "-j"])
        stdout: SplitParser { splitMarker: ""; onRead: data => root.hyprBuf += data }
        onExited: code => {
            const now = Date.now();
            let cls = "";
            if (code === 0) {
                try {
                    const win = JSON.parse(root.hyprBuf);
                    cls = String(win.class || "").toLowerCase();
                    root.activeAppTitle = String(win.title || "");
                } catch (e) {}
            }
            root.hyprBuf = "";
            if (root.loaded) {
                ScreenTimeMath.rollover(root.data, now);
                if (cls && root.lastPoll && cls === root.activeAppClass) {
                    const seconds = Math.min(10, Math.max(0, (now - root.lastPoll) / 1000));
                    ScreenTimeMath.add(root.data, cls, seconds, now);
                    root.unsavedTicks++;
                }
                root.sync();
                if (root.unsavedTicks >= 6) { root.unsavedTicks = 0; root.saveState(); }
            }
            root.activeAppClass = cls;
            root.lastPoll = now;
        }
    }
    Timer {
        interval: 10000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: if (!hyprProc.running) { root.hyprBuf = ""; hyprProc.running = true; }
    }
    Component.onDestruction: root.saveState()
}
