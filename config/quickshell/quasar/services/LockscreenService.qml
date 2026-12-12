pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pam
import "."

/**
 * LockscreenService.qml — Quasar Quickshell Lock Screen Controller
 *
 * Responsibilities:
 * 1. Manages session lock lifecycle via WlSessionLock.
 * 2. Provides direct, zero-delay PAM authentication via PamContext.
 * 3. Bidirectional reactive synchronization with ~/.config/quasar/settings.json ("lockscreen").
 * 4. Lock state and PAM authentication for the session lock.
 */
Singleton {
    id: root

    // =========================================================================
    // Core Lock State
    // =========================================================================
    property bool locked: false
    property bool authenticating: false
    property string authError: ""
    property bool authFailedShake: false

    // Active Keyboard Layout ("US", "RU", etc.)
    property string activeLayoutCode: "US"

    // =========================================================================
    // Customizable Design & Behavior Attributes
    // =========================================================================
    property bool enabled: true
    property string engine: "quickshell" // "quickshell" | "hyprlock"

    // Wallpaper configuration
    property string wallpaperType: "image" // "image" | "video" | "aurora"
    property string wallpaperPath: (Quickshell.env("HOME") + "/.config/wallpapers/defaults/random_wallpaper.jpg")
    property int wallpaperBlur: 24 // 0 - 64 px
    property int wallpaperDim: 40 // 0 - 80 %

    // Clock & Typography
    property string clockFormat: "24h" // "24h" | "12h"
    property string clockStyle: "modern" // "modern" | "bold" | "split" | "stacked"
    property int clockFontSize: 84 // 48 - 120 px
    property bool showDate: true
    property string dateFormat: "full" // "full" | "short"
    property bool showGreeting: true
    property string greetingText: "Welcome back"

    // Profile & Auth
    property string userDisplayName: Quickshell.env("USER")
    property string userAvatarPath: ""
    property string avatarShape: "circle" // "circle" | "squircle" | "rounded"
    property bool showCapsLockWarning: true

    // Widgets on Lockscreen
    property bool showMedia: true
    property bool showStatusPills: true
    property bool showPowerButtons: true
    property bool glassAcrylic: true

    // =========================================================================
    // PAM Authentication Subsystem
    // =========================================================================
    property string _pendingPassword: ""

    PamContext {
        id: pam
        user: Quickshell.env("USER")
        config: "login"

        onCompleted: result => {
            root.authenticating = false;
            if (result === PamResult.Success) {
                root.authError = "";
                root.unlock();
            } else {
                root.authError = "Incorrect password";
                root.authFailedShake = true;
                shakeTimer.restart();
            }
        }

        onError: err => {
            root.authenticating = false;
            root.authError = PamError.toString(err);
            root.authFailedShake = true;
            shakeTimer.restart();
        }

        onPamMessage: {
            if (responseRequired && root._pendingPassword.length > 0) {
                const pw = root._pendingPassword;
                root._pendingPassword = "";
                pam.respond(pw);
            }
        }
    }

    Timer {
        id: shakeTimer
        interval: 600
        repeat: false
        onTriggered: {
            root.authFailedShake = false;
        }
    }

    function tryAuthenticate(password: string): void {
        if (root.authenticating) return;
        if (!password || password.length === 0) {
            root.authError = "Password required";
            root.authFailedShake = true;
            shakeTimer.restart();
            return;
        }
        root.authError = "";
        root.authenticating = true;
        root._pendingPassword = password;
        if (pam.active) {
            pam.abort();
        }
        pam.start();
    }

    // =========================================================================
    // Lock / Unlock Actions
    // =========================================================================
    function lock(): void {
        root.authError = "";
        root._pendingPassword = "";
        root.authenticating = false;
        root.authFailedShake = false;
        root.locked = true;
    }

    function unlock(): void {
        root.locked = false;
        root.authError = "";
        root._pendingPassword = "";
        root.authenticating = false;
        root.authFailedShake = false;
    }

    function toggle(): void {
        // A second lock request must not unlock without authentication.
        if (!root.locked) root.lock();
    }

    // =========================================================================
    // Keyboard Layout Listener (Hyprland IPC)
    // =========================================================================
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event && event.name === "activelayout") {
                const str = String(event.data || "").toLowerCase();
                if (str.includes("russian") || str.includes("custom_ru") || str.includes("ru")) {
                    root.activeLayoutCode = "RU";
                } else if (str.includes("english") || str.includes("us")) {
                    root.activeLayoutCode = "US";
                }
            }
        }
    }

    function cycleLayout(): void {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
    }

    // =========================================================================
    // Settings Persistence (~/.config/quasar/settings.json)
    // =========================================================================
    FileView {
        id: settingsFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + settingsFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + settingsFile.path + ": " + FileViewError.toString(error));
        }
        path: (Quickshell.env("HOME") + "/.config/quasar/settings.json")
        watchChanges: true
        preload: true
        // watchChanges only announces that the file moved; it does not re-read
        // it. Without this the shell reads settings once at startup and never
        // again -- which is why nothing the settings app wrote ever arrived.
        onFileChanged: settingsFile.reload()

        onTextChanged: {
            root.loadSettings();
        }

        Component.onCompleted: {
            root.loadSettings();
        }
    }

    function loadSettings(): void {
        // Same trap as everywhere else FileView is used: text is a function.
        const raw = settingsFile.text();
        if (!raw || raw.length === 0) return;
        try {
            const data = JSON.parse(raw);
            const ls = data.lockscreen;
            if (!ls) return;

            if (ls.enabled !== undefined) root.enabled = Boolean(ls.enabled);
            if (ls.engine !== undefined) root.engine = String(ls.engine);
            if (ls.wallpaperType !== undefined) root.wallpaperType = String(ls.wallpaperType);
            if (ls.wallpaperPath !== undefined) root.wallpaperPath = String(ls.wallpaperPath);
            if (ls.wallpaperBlur !== undefined) root.wallpaperBlur = Number(ls.wallpaperBlur);
            if (ls.wallpaperDim !== undefined) root.wallpaperDim = Number(ls.wallpaperDim);
            if (ls.clockFormat !== undefined) root.clockFormat = String(ls.clockFormat);
            if (ls.clockStyle !== undefined) root.clockStyle = String(ls.clockStyle);
            if (ls.clockFontSize !== undefined) root.clockFontSize = Number(ls.clockFontSize);
            if (ls.showDate !== undefined) root.showDate = Boolean(ls.showDate);
            if (ls.dateFormat !== undefined) root.dateFormat = String(ls.dateFormat);
            if (ls.showGreeting !== undefined) root.showGreeting = Boolean(ls.showGreeting);
            if (ls.greetingText !== undefined) root.greetingText = String(ls.greetingText);
            if (ls.userDisplayName !== undefined) root.userDisplayName = String(ls.userDisplayName);
            if (ls.userAvatarPath !== undefined) root.userAvatarPath = String(ls.userAvatarPath);
            if (ls.avatarShape !== undefined) root.avatarShape = String(ls.avatarShape);
            if (ls.showCapsLockWarning !== undefined) root.showCapsLockWarning = Boolean(ls.showCapsLockWarning);
            if (ls.showMedia !== undefined) root.showMedia = Boolean(ls.showMedia);
            if (ls.showStatusPills !== undefined) root.showStatusPills = Boolean(ls.showStatusPills);
            if (ls.showPowerButtons !== undefined) root.showPowerButtons = Boolean(ls.showPowerButtons);
            if (ls.glassAcrylic !== undefined) root.glassAcrylic = Boolean(ls.glassAcrylic);
        } catch (e) {
            console.warn("LockscreenService: Failed to parse settings.json", e);
        }
    }

    Process {
        id: saveProcess
        stdinEnabled: false
    }

    function saveSetting(key: string, value: var): void {
        root[key] = value;
        const jsonVal = JSON.stringify(value);
        const script = "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); d = json.load(open(p)) if os.path.exists(p) else {}; d.setdefault('lockscreen', {})['" + key + "'] = " + jsonVal + "; open(p, 'w').write(json.dumps(d, indent=4))";
        saveProcess.command = ["python3", "-c", script];
        saveProcess.running = true;
    }

    function saveAllSettings(settingsObj: var): void {
        for (let k in settingsObj) {
            root[k] = settingsObj[k];
        }
        const jsonStr = JSON.stringify(settingsObj);
        const script = "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); d = json.load(open(p)) if os.path.exists(p) else {}; d.setdefault('lockscreen', {}).update(" + jsonStr + "); open(p, 'w').write(json.dumps(d, indent=4))";
        saveProcess.command = ["python3", "-c", script];
        saveProcess.running = true;
    }

    function init(): void {
        loadSettings();
    }
}
