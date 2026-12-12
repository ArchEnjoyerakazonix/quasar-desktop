pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../services"

/**
 * ScreenshotManager — Clipboard-first capture engine.
 *
 * Direct port of ii ScreenshotManager into Quasar.
 * Capture flow: slurp → grim (to temp) → wl-copy → toast with Save/Edit.
 * Nothing is saved to disk unless the user explicitly clicks Save.
 * On dismiss/timeout the temp file is cleaned up; the image stays in clipboard.
 */
Singleton {
    id: root

    // ==========================================
    // Public Properties & State
    // ==========================================
    readonly property string state: m_state
    readonly property bool isBusy: m_state === "selecting" || m_state === "capturing"
    readonly property string lastScreenshotPath: m_lastScreenshotPath
    readonly property string tempFilePath: m_tempFilePath
    readonly property double lastCaptureTimestamp: m_lastCaptureTimestamp
    readonly property string lastError: m_lastError

    property string screenshotsDirectory: {
        const xdg = Quickshell.env("XDG_PICTURES_DIR");
        if (xdg && xdg.trim().length > 0) return xdg.trim() + "/Screenshots";
        const home = Quickshell.env("HOME") || "";
        return home + "/Pictures/Screenshots";
    }

    // ==========================================
    // Signals
    // ==========================================
    signal captureStarted()
    signal captureCompleted(string tempPath)
    signal captureCancelled(string reason)
    signal captureFailed(string reason)
    signal screenshotSaved(string finalPath)
    signal promptDismissed()

    // ==========================================
    // Internal State
    // ==========================================
    property string m_state: "idle" // "idle" | "selecting" | "capturing" | "prompting"
    property string m_lastScreenshotPath: ""
    property string m_tempFilePath: ""
    property double m_lastCaptureTimestamp: 0
    property double m_lastCancelTimestamp: 0
    property double m_lastDismissTimestamp: 0

    readonly property bool isBusyOrRecent: {
        if (root.isBusy || root.m_isSnipping || root.m_state === "selecting" || root.m_state === "capturing") return true;
        const now = Date.now();
        if (root.m_lastCaptureTimestamp > 0 && now - root.m_lastCaptureTimestamp < 500) return true;
        if (root.m_lastCancelTimestamp > 0 && now - root.m_lastCancelTimestamp < 500) return true;
        return false;
    }
    property string m_lastError: ""
    property string m_selectedGeometry: ""
    property string m_rawFreezePath: ""
    property string m_freezePath: ""
    property string m_snipMonitor: ""
    property bool m_wasSaved: false
    property bool m_isSnipping: false

    readonly property bool isSnipping: m_isSnipping
    readonly property string freezePath: m_freezePath

    // Output the current snip is confined to. Empty means "every screen at
    // once", which is only used when we cannot tell where the pointer is.
    readonly property string snipMonitor: m_snipMonitor

    property int canvasMinX: 0
    property int canvasMinY: 0
    property int canvasWidth: 1920
    property int canvasHeight: 1080

    /**
     * Name of the monitor the pointer is on, or "" when Hyprland cannot say.
     */
    function focusedMonitorName() {
        if (typeof Hyprland === "undefined") return "";
        const m = Hyprland.focusedMonitor;
        if (m && m.name && m.name.length > 0) return m.name;
        if (Hyprland.monitors) {
            const mons = Hyprland.monitors.values || Hyprland.monitors;
            for (let i = 0; i < mons.length; i++) {
                if (mons[i].focused) return mons[i].name;
            }
        }
        return "";
    }

    /**
     * Sets the capture canvas. With an output name the canvas is that single
     * monitor; without one it spans every screen.
     */
    function updateCanvasBounds(onlyOutput) {
        let minX = 0, minY = 0, maxX = 1920, maxY = 1080;
        let found = false;
        if (typeof Hyprland !== "undefined" && Hyprland.monitors) {
            const mons = Hyprland.monitors.values || Hyprland.monitors;
            for (let i = 0; i < mons.length; i++) {
                const m = mons[i];
                if (onlyOutput && onlyOutput.length > 0 && m.name !== onlyOutput) continue;
                const mx = m.x ?? 0;
                const my = m.y ?? 0;
                const mw = m.width ?? 1920;
                const mh = m.height ?? 1080;
                if (!found) {
                    minX = mx;
                    minY = my;
                    maxX = mx + mw;
                    maxY = my + mh;
                    found = true;
                } else {
                    if (mx < minX) minX = mx;
                    if (my < minY) minY = my;
                    if (mx + mw > maxX) maxX = mx + mw;
                    if (my + mh > maxY) maxY = my + mh;
                }
            }
        }
        if (!found && typeof Quickshell !== "undefined" && Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                const s = Quickshell.screens[i];
                if (onlyOutput && onlyOutput.length > 0 && s.name !== onlyOutput) continue;
                const sx = s.x ?? 0;
                const sy = s.y ?? 0;
                const sw = s.width ?? 1920;
                const sh = s.height ?? 1080;
                if (!found) {
                    minX = sx; minY = sy; maxX = sx + sw; maxY = sy + sh; found = true;
                } else {
                    if (sx < minX) minX = sx;
                    if (sy < minY) minY = sy;
                    if (sx + sw > maxX) maxX = sx + sw;
                    if (sy + sh > maxY) maxY = sy + sh;
                }
            }
        }
        root.canvasMinX = minX;
        root.canvasMinY = minY;
        root.canvasWidth = Math.max(1, maxX - minX);
        root.canvasHeight = Math.max(1, maxY - minY);
    }

    // ==========================================
    // Public API Methods
    // ==========================================

    /**
     * Initiates frozen screen region selection via native QML overlay.
     */
    function captureRegion() {
        if (root.isBusy) {
            console.warn(`[ScreenshotManager] Capture already in progress (state: ${root.m_state}), cancelling and restarting fresh.`);
            root.cancelCapture("Restarting capture");
        }

        root.m_lastError = "";
        root.m_selectedGeometry = "";
        root.m_wasSaved = false;
        root.m_isSnipping = false;
        root.m_freezePath = "";
        root.m_state = "selecting";
        // Snip the monitor the pointer is on. Freezing and dimming every screen
        // blacks out the other monitor for the whole selection, and a drag can
        // never cross the seam anyway — the overlay clamps to its own window.
        root.m_snipMonitor = root.focusedMonitorName();
        root.updateCanvasBounds(root.m_snipMonitor);
        root.captureStarted();
        selectionWatchdog.restart();

        // 1. Instant zero-compression freeze snapshot (50ms)
        root.m_rawFreezePath = "/tmp/quasar_freeze_" + Date.now() + ".png";
        const freezeOutput = root.m_snipMonitor.length > 0
            ? `-o '${root.escapeSingleQuote(root.m_snipMonitor)}' `
            : "";
        freezeProcess.command = [
            "bash", "-c",
            `exec /usr/bin/grim -l 0 ${freezeOutput}'${root.m_rawFreezePath}' < /dev/null`
        ];
        freezeProcess.running = true;
        return true;
    }

    /**
     * Called by ScreenshotSnippingOverlay when the user finishes dragging a box.
     */
    function finishSnipping(globalX, globalY, w, h, localX, localY) {
        selectionWatchdog.stop();
        root.m_lastCaptureTimestamp = Date.now();
        root.m_isSnipping = false;
        root.m_selectedGeometry = `${globalX},${globalY} ${w}x${h}`;
        root.m_tempFilePath = root.generateTempPath();
        root.m_state = "capturing";
        captureWatchdog.restart();

        const freezeFile = root.m_rawFreezePath || root.m_freezePath;
        const cropX = globalX - root.canvasMinX;
        const cropY = globalY - root.canvasMinY;
        root.m_snipMonitor = "";

        captureProcess.command = [
            "bash", "-c",
            `if [ -f '${root.escapeSingleQuote(freezeFile)}' ]; then
                /usr/bin/magick '${root.escapeSingleQuote(freezeFile)}' -crop '${w}x${h}+${cropX}+${cropY}' +repage '${root.escapeSingleQuote(root.m_tempFilePath)}'
            else
                /usr/bin/grim -g '${globalX},${globalY} ${w}x${h}' '${root.escapeSingleQuote(root.m_tempFilePath)}'
            fi
            exec /usr/bin/wl-copy --type image/png < '${root.escapeSingleQuote(root.m_tempFilePath)}'
            rm -f '${root.escapeSingleQuote(freezeFile)}'`
        ];
        captureProcess.running = true;
    }

    /**
     * Full-screen capture: grim (temp) → wl-copy.
     * Captures the focused monitor by default, or all screens if no monitor is targeted.
     */
    function captureFullScreen(targetOutput) {
        if (root.isBusy) {
            console.warn(`[ScreenshotManager] Capture already in progress (state: ${root.m_state}), cancelling and restarting.`);
            root.cancelCapture("Restarting capture");
        }

        root.m_lastError = "";
        root.m_wasSaved = false;
        root.m_tempFilePath = root.generateTempPath();
        root.m_state = "capturing";
        root.captureStarted();
        captureWatchdog.restart();

        let out = targetOutput;
        if (!out && typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            out = Hyprland.focusedMonitor.name;
        }

        const grimCmd = (out && out.length > 0)
            ? `/usr/bin/grim -o '${root.escapeSingleQuote(out)}' '${root.escapeSingleQuote(root.m_tempFilePath)}'`
            : `/usr/bin/grim '${root.escapeSingleQuote(root.m_tempFilePath)}'`;

        captureProcess.command = [
            "bash", "-c",
            `${grimCmd} && /usr/bin/wl-copy --type image/png < '${root.escapeSingleQuote(root.m_tempFilePath)}'`
        ];

        captureProcess.running = true;
        return true;
    }

    /**
     * Saves the current temp screenshot to ~/Pictures/Screenshots/.
     * Returns the final saved path.
     */
    function saveScreenshot() {
        if (!root.m_tempFilePath || root.m_tempFilePath.length === 0) return "";

        const finalPath = root.generateScreenshotPath();
        saveProcess.command = [
            "bash", "-c",
            `/usr/bin/mkdir -p '${root.escapeSingleQuote(root.screenshotsDirectory)}' && /usr/bin/cp '${root.escapeSingleQuote(root.m_tempFilePath)}' '${root.escapeSingleQuote(finalPath)}'`
        ];
        saveProcess.running = true;

        root.m_wasSaved = true;
        root.m_lastScreenshotPath = finalPath;
        root.screenshotSaved(finalPath);
        return finalPath;
    }

    /**
     * Cancels any active capture or selection process and resets state to idle.
     */
    function cancelCapture(reason) {
        selectionWatchdog.stop();
        captureWatchdog.stop();

        if (freezeProcess.running) {
            freezeProcess.running = false;
        }
        if (slurpProcess.running) {
            slurpProcess.running = false;
        }
        if (captureProcess.running) {
            captureProcess.running = false;
        }

        if (root.m_freezePath.length > 0) {
            cleanupProcess.command = ["bash", "-c", `exec rm -f '${root.escapeSingleQuote(root.m_freezePath)}'`];
            cleanupProcess.running = true;
            root.m_freezePath = "";
        }

        if (root.m_tempFilePath && root.m_tempFilePath.length > 0) {
            root.cleanupTempFile();
        }

        const wasBusy = root.isBusy;
        root.m_lastCancelTimestamp = Date.now();
        root.m_state = "idle";
        root.m_selectedGeometry = "";
        root.m_snipMonitor = "";

        if (reason && reason.length > 0) {
            root.captureFailed(reason);
        } else if (wasBusy) {
            root.captureCancelled("Capture cancelled");
        }
    }

    /**
     * Launches Satty annotation editor for the temp screenshot.
     */
    function editInSatty(filePath) {
        const target = filePath || root.m_tempFilePath || root.m_lastScreenshotPath;
        if (!target || target.length === 0) return;

        const cleanPath = target.replace(/^file:\/\//, "");
        sattyProcess.command = [
            "/usr/bin/satty",
            "--filename", cleanPath,
            "--output-filename", cleanPath,
            "--copy-command", "/usr/bin/wl-copy",
            "--early-exit"
        ];
        sattyProcess.running = true;
        root.dismissPrompt();
    }

    /**
     * Dismisses the prompt, cleans up temp file if not saved.
     */
    function dismissPrompt() {
        if (root.m_state === "prompting") {
            if (!root.m_wasSaved) {
                root.cleanupTempFile();
            }
            root.m_lastDismissTimestamp = Date.now();
            root.m_state = "idle";
            root.promptDismissed();
        }
    }

    /**
     * Opens containing folder in default file manager.
     */
    function openContainingFolder() {
        folderProcess.command = ["/usr/bin/xdg-open", root.screenshotsDirectory];
        folderProcess.running = true;
    }

    // ==========================================
    // Helper Functions
    // ==========================================

    function generateTempPath() {
        const now = Date.now();
        return `/tmp/qs_screenshot_${now}.png`;
    }

    function generateScreenshotPath() {
        const now = new Date();
        const pad = (n) => (n < 10 ? "0" + n : "" + n);
        const yyyy = now.getFullYear();
        const mm = pad(now.getMonth() + 1);
        const dd = pad(now.getDate());
        const hh = pad(now.getHours());
        const min = pad(now.getMinutes());
        const ss = pad(now.getSeconds());

        const fileName = `Screenshot_${yyyy}-${mm}-${dd}_${hh}.${min}.${ss}.png`;
        return `${root.screenshotsDirectory}/${fileName}`;
    }

    function cleanupTempFile() {
        if (root.m_tempFilePath && root.m_tempFilePath.length > 0) {
            cleanupProcess.command = ["bash", "-c", `exec rm -f '${root.escapeSingleQuote(root.m_tempFilePath)}'`];
            cleanupProcess.running = true;
            root.m_tempFilePath = "";
        }
    }

    function escapeSingleQuote(str) {
        if (!str) return "";
        return str.replace(/'/g, "'\\''");
    }

    function colorToRgbaHex(colorVal, defaultAlpha) {
        const alpha = defaultAlpha || "ff";
        try {
            const c = Qt.color(colorVal);
            const r = Math.round(c.r * 255).toString(16).padStart(2, '0');
            const g = Math.round(c.g * 255).toString(16).padStart(2, '0');
            const b = Math.round(c.b * 255).toString(16).padStart(2, '0');
            return `#${r}${g}${b}${alpha}`;
        } catch (e) {
            return `#d0bcff${alpha}`;
        }
    }

    // ==========================================
    // Watchdogs
    // ==========================================
    Timer {
        id: selectionWatchdog
        interval: 120000
        repeat: false
        onTriggered: {
            if (root.m_state === "selecting") {
                console.warn("[ScreenshotManager] Selection watchdog timeout (120s), aborting selection.");
                root.cancelCapture("Selection timed out");
            }
        }
    }

    Timer {
        id: captureWatchdog
        interval: 10000 // 10 seconds max for grim + wl-copy
        repeat: false
        onTriggered: {
            if (root.m_state === "capturing") {
                console.warn("[ScreenshotManager] Capture watchdog timeout (10s), aborting pipeline.");
                root.cancelCapture("Capture pipeline timed out");
            }
        }
    }

    // ==========================================
    // Subprocesses
    // ==========================================

    // Stage 0: Instant Freeze (grim)
    Process {
        id: freezeProcess
        running: false

        onExited: (exitCode, exitStatus) => {
            if (root.m_state !== "selecting") return;
            if (exitCode === 0) {
                root.m_freezePath = root.m_rawFreezePath;
                root.m_isSnipping = true;
            } else {
                root.cancelCapture("Failed to freeze screen");
            }
        }
    }

    // Stage 1: Region Selection (slurp)
    Process {
        id: slurpProcess
        running: false

        stdout: StdioCollector {
            id: slurpStdout
        }

        stderr: StdioCollector {
            id: slurpStderr
        }

        onExited: (exitCode, exitStatus) => {
            selectionWatchdog.stop();
            root.m_isFreezing = false;

            if (root.m_state !== "selecting") {
                return;
            }

            const freezeFile = root.m_rawFreezePath || root.m_freezePath;
            root.m_freezePath = "";
            root.m_rawFreezePath = "";

            if (exitCode !== 0) {
                if (freezeFile.length > 0) {
                    cleanupProcess.command = ["bash", "-c", `exec rm -f '${root.escapeSingleQuote(freezeFile)}'`];
                    cleanupProcess.running = true;
                }
                root.m_state = "idle";
                root.captureCancelled("Selection dismissed by user");
                return;
            }

            const rawGeom = slurpStdout.text.trim();
            if (!rawGeom || rawGeom.length === 0) {
                if (freezeFile.length > 0) {
                    cleanupProcess.command = ["bash", "-c", `exec rm -f '${root.escapeSingleQuote(freezeFile)}'`];
                    cleanupProcess.running = true;
                }
                root.m_state = "idle";
                root.captureCancelled("Empty selection");
                return;
            }

            const geomRegex = /^-?\d+,-?\d+\s+\d+x\d+$/;
            if (!geomRegex.test(rawGeom)) {
                if (freezeFile.length > 0) {
                    cleanupProcess.command = ["bash", "-c", `exec rm -f '${root.escapeSingleQuote(freezeFile)}'`];
                    cleanupProcess.running = true;
                }
                root.m_state = "idle";
                root.captureFailed(`Invalid geometry format: ${rawGeom}`);
                return;
            }

            // Normalize coordinates against the global canvas bounding box
            let minX = root.canvasMinX;
            let minY = root.canvasMinY;

            // Compute local crop geometry relative to the combined canvas
            let cropArg = "";
            const parts = rawGeom.split(/\s+/);
            if (parts.length === 2) {
                const coords = parts[0].split(",");
                const dims = parts[1].split("x");
                if (dims.length === 2) {
                    const w = parseInt(dims[0], 10);
                    const h = parseInt(dims[1], 10);
                    if (w <= 0 || h <= 0) {
                        root.cancelCapture("Zero-dimension selection");
                        return;
                    }
                    if (coords.length === 2) {
                        const globalX = parseInt(coords[0], 10);
                        const globalY = parseInt(coords[1], 10);
                        const localX = globalX - minX;
                        const localY = globalY - minY;
                        const xStr = (localX >= 0 ? "+" : "") + localX;
                        const yStr = (localY >= 0 ? "+" : "") + localY;
                        cropArg = `${w}x${h}${xStr}${yStr}`;
                    }
                }
            }

            root.m_selectedGeometry = rawGeom;
            root.m_tempFilePath = root.generateTempPath();
            root.m_state = "capturing";
            captureWatchdog.restart();

            captureProcess.command = [
                "bash", "-c",
                `/usr/bin/grim -g '${root.escapeSingleQuote(root.m_selectedGeometry)}' '${root.escapeSingleQuote(root.m_tempFilePath)}' && exec /usr/bin/wl-copy --type image/png < '${root.escapeSingleQuote(root.m_tempFilePath)}' ; rm -f '${root.escapeSingleQuote(freezeFile)}'`
            ];
            captureProcess.running = true;
        }
    }

    // Stage 2: Capture to temp & clipboard (grim + wl-copy)
    Process {
        id: captureProcess
        running: false

        stdout: StdioCollector {
            id: captureStdout
        }

        stderr: StdioCollector {
            id: captureStderr
        }

        onExited: (exitCode, exitStatus) => {
            captureWatchdog.stop();

            if (root.m_state !== "capturing") {
                return;
            }

            if (exitCode === 0) {
                root.m_lastCaptureTimestamp = Date.now();
                root.m_selectedGeometry = "";
                root.m_state = "prompting";
                root.captureCompleted(root.m_tempFilePath);
            } else {
                const err = captureStderr.text.trim() || `Grim capture failed with exit code ${exitCode}`;
                root.m_lastError = err;
                root.cleanupTempFile();
                root.m_selectedGeometry = "";
                root.m_state = "idle";
                root.captureFailed(err);
            }
        }
    }

    // Helper: Save (cp temp → final destination)
    Process {
        id: saveProcess
        running: false
    }

    // Helper: Satty Process
    Process {
        id: sattyProcess
        running: false
    }

    // Helper: Folder Opener Process
    Process {
        id: folderProcess
        running: false
    }

    // Helper: Cleanup Process
    Process {
        id: cleanupProcess
        running: false
    }

    // ==========================================
    // Lifecycle Destruction Guard
    // ==========================================
    Component.onDestruction: {
        root.cancelCapture();
    }
}
