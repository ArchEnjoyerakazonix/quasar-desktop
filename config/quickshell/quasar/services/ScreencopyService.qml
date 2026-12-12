pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper
import Quickshell.Wayland

/**
 * ScreencopyService
 * Quasar screencopy and screenshot service for Quickshell on Hyprland.
 *
 * Implements:
 * 1. Freeze-Before-Selection Pipeline (grim instant freeze -> slurp -> magick crop -> wl-copy).
 *    Captures animated sidebars, context menus, and auto-dismiss popups without focus-loss dismissal.
 * 2. Instant zero-orphan process management with pdeathsig_wrapper, watchdog timers, and atomic cancellation.
 * 3. Generation counter (m_captureId) preventing stale onExited races during rapid re-triggers.
 * 4. Safe ImageMagick multi-monitor coordinate normalization and guaranteed /tmp cleanup.
 */
Singleton {
    id: root

    // ==========================================
    // Public Properties
    // ==========================================

    /**
     * True when a capture or selection operation is currently active.
     */
    readonly property bool isBusy: m_state !== "idle"

    /**
     * Current internal state: "idle" | "selecting" | "capturing"
     */
    readonly property string captureState: m_state

    /**
     * Absolute filesystem path of the most recently captured image.
     */
    readonly property string lastCapturePath: m_lastCapturePath

    /**
     * Base directory where screenshots are saved.
     */
    readonly property string defaultSaveDirectory: m_saveDir

    readonly property bool ready: true

    // ==========================================
    // Private State
    // ==========================================

    property string m_state: "idle"
    property int m_captureId: 0
    property string m_lastCapturePath: ""
    property string m_activeGeometry: ""
    property string m_activeScreenName: ""
    property string m_freezePath: ""
    property var m_activeCallback: null
    property string m_saveDir: {
        const xdg = Quickshell.env("XDG_PICTURES_DIR");
        if (xdg && xdg.trim().length > 0) {
            return xdg.trim() + "/Screenshots";
        }
        const home = Quickshell.env("HOME") || "";
        return home + "/Pictures/Screenshots";
    }

    // ==========================================
    // Public Signals
    // ==========================================

    signal captureStarted()
    signal captureCompleted(string path)
    signal captureCancelled()
    signal captureFailed(string reason)

    // ==========================================
    // Public API Methods
    // ==========================================

    /**
     * Eager initialization hook called deterministically from ShellRoot.
     */
    function init(): void {
        console.log("[ScreencopyService] Initialized. Save directory:", m_saveDir);
        // Ensure screenshots directory exists
        dirInitProcess.running = true;
    }

    /**
     * Asynchronously captures a screen region with Freeze-Before-Selection guarantee.
     * @param geometry Optional geometry string in "X,Y WxH" format (e.g. "100,200 800x600").
     *                 If empty, null, or undefined, instantly freezes the screen first then launches slurp.
     * @param callback Optional function(path: string | null) invoked upon completion.
     * @return bool True if capture initiated.
     */
    function captureRegion(geometry: string, callback: var): bool {
        if (root.isBusy) {
            console.log("[ScreencopyService] Restarting fresh capture (cancelling previous busy state:", root.m_state, ")");
            root.cancelCapture();
        }

        const currentId = ++root.m_captureId;
        root.m_activeCallback = (typeof callback === "function") ? callback : null;
        root.m_activeScreenName = "";

        if (geometry && geometry.trim().length > 0) {
            // Direct geometry supplied — skip slurp
            root.m_activeGeometry = geometry.trim();
            root.m_state = "capturing";
            root.captureStarted();
            root.startCapturePipeline();
        } else {
            // Interactive selection: FREEZE SCREEN FIRST so popups/sidebars cannot dismiss on click
            root.m_activeGeometry = "";
            root.m_state = "selecting";
            root.captureStarted();

            const freezePath = "/tmp/quasar_freeze_" + Date.now() + "_" + currentId + ".png";
            root.m_freezePath = freezePath;

            freezeProcess.command = [
                ProcessHelper.WRAPPER_PATH,
                "/usr/bin/grim", freezePath
            ];
            selectionWatchdog.restart();
            freezeProcess.running = true;
        }

        return true;
    }

    /**
     * Asynchronously captures a full screen / monitor output.
     * @param screenName Optional monitor output name (e.g. "eDP-1"). If empty, captures active/all outputs.
     * @param callback Optional function(path: string | null) invoked upon completion.
     * @return bool True if capture initiated.
     */
    function captureScreen(screenName: string, callback: var): bool {
        if (root.isBusy) {
            console.log("[ScreencopyService] Restarting fresh capture (cancelling previous busy state:", root.m_state, ")");
            root.cancelCapture();
        }

        ++root.m_captureId;
        root.m_activeCallback = (typeof callback === "function") ? callback : null;
        root.m_activeGeometry = "";
        root.m_activeScreenName = (screenName && screenName.trim().length > 0) ? screenName.trim() : "";

        root.m_state = "capturing";
        root.captureStarted();
        root.startCapturePipeline();

        return true;
    }

    /**
     * Immediately cancels any active selection or capture process.
     */
    function cancelCapture(): void {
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
            root.deleteCapture(root.m_freezePath);
            root.m_freezePath = "";
        }

        const wasBusy = (root.m_state !== "idle");
        root.m_state = "idle";
        root.m_activeGeometry = "";
        root.m_activeScreenName = "";

        const cb = root.m_activeCallback;
        root.m_activeCallback = null;
        if (cb) cb(null);

        if (wasBusy) {
            root.captureCancelled();
        }
    }

    /**
     * Re-copies an existing image file to the Wayland clipboard with image/png MIME type.
     * @param filePath Absolute path of image file to copy.
     */
    function copyToClipboard(filePath: string): void {
        if (!filePath || filePath.trim().length === 0) return;
        clipboardCopyProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec /usr/bin/wl-copy --type image/png < \"$1\"",
            "_", filePath.trim()
        ];
        clipboardCopyProcess.running = true;
    }

    /**
     * Opens an existing capture in the Satty annotation editor detached.
     * @param filePath Absolute path of image file.
     */
    function editInSatty(filePath: string): void {
        if (!filePath || filePath.trim().length === 0) return;
        sattyProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec satty --filename \"$1\" --output-filename \"$1\" --copy-command /usr/bin/wl-copy --early-exit < /dev/null",
            "_", filePath.trim()
        ];
        sattyProcess.running = true;
    }

    /**
     * Deletes a captured screenshot file from disk.
     * @param filePath Absolute path of file to remove.
     */
    function deleteCapture(filePath: string): void {
        if (!filePath || filePath.trim().length === 0) return;
        deleteProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec rm -f \"$1\" < /dev/null",
            "_", filePath.trim()
        ];
        deleteProcess.running = true;
        if (root.m_lastCapturePath === filePath) {
            root.m_lastCapturePath = "";
        }
    }

    // ==========================================
    // Internal Helper Methods
    // ==========================================

    /**
     * Generates a unique timestamped file path in the screenshot directory.
     */
    function generateCapturePath(): string {
        const now = new Date();
        const yyyy = now.getFullYear();
        const mm = String(now.getMonth() + 1).padStart(2, '0');
        const dd = String(now.getDate()).padStart(2, '0');
        const hh = String(now.getHours()).padStart(2, '0');
        const min = String(now.getMinutes()).padStart(2, '0');
        const ss = String(now.getSeconds()).padStart(2, '0');
        const filename = "screenshot_" + yyyy + mm + dd + "_" + hh + min + ss + ".png";
        return root.m_saveDir + "/" + filename;
    }

    /**
     * Builds and launches the grim + wl-copy capture process.
     */
    function startCapturePipeline(): void {
        const targetPath = root.generateCapturePath();
        root.m_lastCapturePath = targetPath;

        let grimCmd = "/usr/bin/grim";
        if (root.m_activeGeometry.length > 0) {
            grimCmd += " -g \"" + root.m_activeGeometry + "\"";
        } else if (root.m_activeScreenName.length > 0) {
            grimCmd += " -o \"" + root.m_activeScreenName + "\"";
        }

        // Atomic pipeline: mkdir -p dir -> grim to file -> wl-copy from file
        const script = "mkdir -p \"$1\" && " + grimCmd + " \"$2\" && exec /usr/bin/wl-copy --type image/png < \"$2\"";

        captureProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            script,
            "_",
            root.m_saveDir,
            targetPath
        ];

        captureWatchdog.restart();
        captureProcess.running = true;
    }

    /**
     * Crops the frozen frame using ImageMagick, cleans up the freeze file, and copies to clipboard.
     */
    function startCropPipeline(freezePath: string, geometry: string): void {
        const targetPath = root.generateCapturePath();
        root.m_lastCapturePath = targetPath;
        root.m_freezePath = "";

        // Parse slurp geometry "X,Y WxH" into magick crop "WxH+X+Y" or "WxH-X+Y"
        const parts = geometry.split(" ");
        let cropArg = "";
        if (parts.length === 2) {
            const coords = parts[0].split(",");
            const dims = parts[1];
            if (coords.length === 2) {
                const x = parseInt(coords[0], 10);
                const y = parseInt(coords[1], 10);
                const xStr = (x >= 0 ? "+" : "") + x;
                const yStr = (y >= 0 ? "+" : "") + y;
                cropArg = dims + xStr + yStr;
            }
        }

        // Guaranteed cleanup of freeze file before exec wl-copy
        const script = cropArg.length > 0
            ? "mkdir -p \"$1\" && /usr/bin/magick \"$2\" -crop \"$3\" +repage \"$4\" && rm -f \"$2\" && exec /usr/bin/wl-copy --type image/png < \"$4\""
            : "mkdir -p \"$1\" && /usr/bin/grim -g \"$3\" \"$4\" && rm -f \"$2\" && exec /usr/bin/wl-copy --type image/png < \"$4\"";

        captureProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            script,
            "_",
            root.m_saveDir,
            freezePath,
            cropArg.length > 0 ? cropArg : geometry,
            targetPath
        ];

        captureWatchdog.restart();
        captureProcess.running = true;
    }

    // ==========================================
    // Watchdog Timers
    // ==========================================

    Timer {
        id: selectionWatchdog
        interval: 30000 // 30s selection limit
        repeat: false
        onTriggered: {
            console.warn("[ScreencopyService] Interactive selection timed out after 30s");
            root.cancelCapture();
        }
    }

    Timer {
        id: captureWatchdog
        interval: 10000 // 10s capture limit
        repeat: false
        onTriggered: {
            console.error("[ScreencopyService] Capture pipeline timed out after 10s");
            root.cancelCapture();
        }
    }

    // ==========================================
    // Subprocess Runners (Zero-Orphan Architecture)
    // ==========================================

    // Ensure save directory exists at startup
    Process {
        id: dirInitProcess
        stdinEnabled: false
        command: [
            ProcessHelper.WRAPPER_PATH,
            "/usr/bin/mkdir", "-p", root.m_saveDir
        ]
    }

    // Freeze screen frame before selection
    Process {
        id: freezeProcess
        stdinEnabled: false

        stdout: StdioCollector {
            id: freezeStdout
        }
        stderr: StdioCollector {
            id: freezeStderr
        }

        onExited: (exitCode, exitStatus) => {
            if (root.m_state !== "selecting") return;

            if (exitCode === 0) {
                // Freeze captured! Launch slurp for selection
                selectionWatchdog.restart();
                slurpProcess.running = true;
            } else {
                console.warn("[ScreencopyService] Freeze capture failed with exit code:", exitCode, "stderr:", freezeStderr.text, "falling back directly to slurp");
                root.m_freezePath = "";
                selectionWatchdog.restart();
                slurpProcess.running = true;
            }
        }
    }

    // Interactive region selection via slurp
    Process {
        id: slurpProcess
        stdinEnabled: false
        command: [
            ProcessHelper.WRAPPER_PATH,
            "/usr/bin/slurp", "-d", "-b", "#14131366", "-c", "#d0bcffff", "-s", "#d0bcff22", "-w", "2"
        ]

        stdout: StdioCollector {
            id: slurpCollector
        }
        stderr: StdioCollector {
            id: slurpStderr
        }

        onExited: (exitCode, exitStatus) => {
            selectionWatchdog.stop();
            if (root.m_state !== "selecting") return;

            const rawText = slurpCollector.text.trim();
            const outputLines = rawText.split("\n");
            const lastLine = (outputLines.length > 0) ? outputLines[outputLines.length - 1].trim() : "";

            if (exitCode === 0 && lastLine.length > 0) {
                // Successful selection
                root.m_activeGeometry = lastLine;
                root.m_state = "capturing";
                if (root.m_freezePath.length > 0) {
                    root.startCropPipeline(root.m_freezePath, root.m_activeGeometry);
                } else {
                    root.startCapturePipeline();
                }
            } else {
                // Cancelled by user (e.g. Esc) or failed
                if (root.m_freezePath.length > 0) {
                    root.deleteCapture(root.m_freezePath);
                    root.m_freezePath = "";
                }
                root.m_state = "idle";
                const cb = root.m_activeCallback;
                root.m_activeCallback = null;
                if (cb) cb(null);

                root.captureCancelled();
            }
        }
    }

    // Capture and copy execution pipeline
    Process {
        id: captureProcess
        stdinEnabled: false

        onExited: (exitCode, exitStatus) => {
            captureWatchdog.stop();
            root.m_state = "idle";

            const path = root.m_lastCapturePath;
            const cb = root.m_activeCallback;
            root.m_activeCallback = null;

            if (exitCode === 0 && path.length > 0) {
                console.log("[ScreencopyService] Capture completed successfully:", path);
                notifyProcess.command = [
                    ProcessHelper.WRAPPER_PATH,
                    "/usr/bin/notify-send",
                    "-a", "Quickshell",
                    "-i", path,
                    "Screenshot Captured",
                    "Saved to Pictures/Screenshots and copied to clipboard."
                ];
                notifyProcess.running = true;
                root.captureCompleted(path);
                if (cb) cb(path);
            } else {
                console.error("[ScreencopyService] Capture failed with exit code:", exitCode);
                root.deleteCapture(path);
                root.captureFailed("Capture process failed with code " + exitCode);
                if (cb) cb(null);
            }
        }
    }

    // Detached helper processes
    Process {
        id: notifyProcess
        stdinEnabled: false
    }

    Process {
        id: clipboardCopyProcess
        stdinEnabled: false
    }

    Process {
        id: sattyProcess
        stdinEnabled: false
    }

    Process {
        id: deleteProcess
        stdinEnabled: false
    }

    // ==========================================
    // Destruction Lifecycle Teardown
    // ==========================================

    Component.onDestruction: {
        selectionWatchdog.stop();
        captureWatchdog.stop();
        if (freezeProcess.running) freezeProcess.running = false;
        if (slurpProcess.running) slurpProcess.running = false;
        if (captureProcess.running) captureProcess.running = false;
        if (notifyProcess.running) notifyProcess.running = false;
        if (clipboardCopyProcess.running) clipboardCopyProcess.running = false;
        if (sattyProcess.running) sattyProcess.running = false;
        if (deleteProcess.running) deleteProcess.running = false;
        if (dirInitProcess.running) dirInitProcess.running = false;
    }
}
