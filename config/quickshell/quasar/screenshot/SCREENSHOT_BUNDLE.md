# Quasar Quickshell Screenshot Suite — All-in-One Source & Dependencies Bundle

This document contains the 100% exact, verified source code from disk for the entire Quasar screenshot module, its native widgets, M3 token bindings, and system dependencies.

---

## 1. System Requirements & External Binaries

```bash
# Arch Linux / Pacman
sudo pacman -S grim slurp wl-clipboard satty imagemagick ttf-material-symbols-variable
```

Verified system status on this machine:
- `grim`: `/usr/bin/grim` (Wayland screenshot engine)
- `slurp`: `/usr/bin/slurp` (Interactive region selection)
- `wl-copy`: `/usr/bin/wl-copy` (`wl-clipboard` Wayland clipboard tool)
- `satty`: `/usr/bin/satty` (Modern annotation editor with arrows, text, blur)
- `magick`: `/usr/bin/magick` (ImageMagick 7 canvas cropping)
- `ttf-material-symbols-variable`: Both `Material Symbols Rounded` and `Material Symbols Outlined` are installed in `/usr/share/fonts/ttf-material-symbols-variable/`.
- `QtQuick.Effects`: Native Qt6 `MultiEffect` is available and used for all drop shadows (zero `Qt5Compat` dependency).

---

## 2. Directory Structure

```text
~/.config/quickshell/quasar/
├── screenshot/
│   ├── qmldir
│   ├── Screenshot.qml
│   ├── ScreenshotManager.qml
│   └── ScreenshotToast.qml
├── widgets/
│   ├── qmldir
│   ├── RippleButton.qml
│   ├── MaterialSymbol.qml
│   ├── StyledText.qml
│   ├── StyledShadow.qml
│   ├── DotGridTexture.qml
│   └── BarCapsule.qml
└── services/
    └── AppearanceService.qml
```

---

## 3. Module Files (`screenshot/`)

### File: `screenshot/qmldir`
```qml
singleton ScreenshotManager 1.0 ScreenshotManager.qml
ScreenshotToast 1.0 ScreenshotToast.qml
Screenshot 1.0 Screenshot.qml
```

---

### File: `screenshot/Screenshot.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    // Visual Screen Freeze Overlay across all screens during region selection
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: freezeWindow
                required property var modelData

                screen: modelData
                color: "transparent"

                WlrLayershell.namespace: "quickshell:screenshotFreeze"
                WlrLayershell.layer: WlrLayer.Overlay
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }

                visible: ScreenshotManager.isFreezing && ScreenshotManager.freezePath.length > 0

                // Empty mask ensures slurp receives all pointer and keyboard events
                mask: Region {}

                readonly property var monInfo: {
                    if (typeof Hyprland !== "undefined" && Hyprland.monitors) {
                        const mons = Hyprland.monitors.values || Hyprland.monitors;
                        for (let i = 0; i < mons.length; i++) {
                            if (mons[i].name === modelData.name) return mons[i];
                        }
                    }
                    return modelData;
                }

                readonly property int monX: monInfo?.x ?? modelData.x ?? 0
                readonly property int monY: monInfo?.y ?? modelData.y ?? 0
                readonly property int offsetX: monX - ScreenshotManager.canvasMinX
                readonly property int offsetY: monY - ScreenshotManager.canvasMinY

                Item {
                    anchors.fill: parent
                    clip: true

                    Image {
                        x: -freezeWindow.offsetX
                        y: -freezeWindow.offsetY
                        width: ScreenshotManager.canvasWidth
                        height: ScreenshotManager.canvasHeight
                        source: ScreenshotManager.freezePath.length > 0 ? ("file://" + ScreenshotManager.freezePath) : ""
                        cache: false
                        asynchronous: false
                        smooth: false
                    }
                }
            }
        }
    }

    ScreenshotToast {
        id: toast
        screenshotManager: ScreenshotManager
    }

    Connections {
        target: ScreenshotManager

        function onCaptureCompleted(tempPath) {
            toast.show(tempPath);
        }

        function onCaptureCancelled(reason) {
            // Clean cancellation
        }

        function onCaptureFailed(reason) {
            console.warn("[Screenshot] Capture failed: " + reason);
        }
    }

    IpcHandler {
        target: "screenshot"

        function captureRegion(): void {
            ScreenshotManager.captureRegion();
        }

        function captureFullScreen(): void {
            ScreenshotManager.captureFullScreen();
        }

        function save(): void {
            ScreenshotManager.saveScreenshot();
        }

        function cancel(): void {
            ScreenshotManager.cancelCapture("IPC cancel request");
        }

        function edit(filePath: string): void {
            ScreenshotManager.editInSatty(filePath);
        }
    }

    GlobalShortcut {
        name: "regionScreenshot"
        description: "Captures a selected region of the screen"
        onPressed: ScreenshotManager.captureRegion()
    }

    GlobalShortcut {
        name: "screenshot"
        description: "Captures a selected region of the screen"
        onPressed: ScreenshotManager.captureRegion()
    }

    GlobalShortcut {
        name: "screenSnip"
        description: "Captures a selected region of the screen"
        onPressed: ScreenshotManager.captureRegion()
    }

    GlobalShortcut {
        name: "fullScreenshot"
        description: "Captures the entire screen"
        onPressed: ScreenshotManager.captureFullScreen()
    }
}
```

---

### File: `screenshot/ScreenshotManager.qml`
```qml
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

Singleton {
    id: root

    readonly property bool isBusy: m_state === "selecting" || m_state === "capturing"
    readonly property string state: m_state
    readonly property string lastScreenshotPath: m_lastScreenshotPath
    readonly property string tempFilePath: m_tempFilePath
    readonly property double lastCaptureTimestamp: m_lastCaptureTimestamp
    readonly property string lastError: m_lastError
    readonly property string selectedGeometry: m_selectedGeometry

    readonly property string screenshotsDirectory: {
        const xdg = Quickshell.env("XDG_PICTURES_DIR");
        if (xdg && xdg.trim().length > 0) {
            return xdg.trim() + "/Screenshots";
        }
        const home = Quickshell.env("HOME") || "/home/example";
        return home + "/Pictures/Screenshots";
    }

    signal captureStarted()
    signal captureCompleted(string tempPath)
    signal captureCancelled(string reason)
    signal captureFailed(string reason)
    signal screenshotSaved(string finalPath)
    signal promptDismissed()

    property string m_state: "idle"
    property string m_lastScreenshotPath: ""
    property string m_tempFilePath: ""
    property double m_lastCaptureTimestamp: 0
    property string m_lastError: ""
    property string m_selectedGeometry: ""
    property string m_freezePath: ""
    property bool m_wasSaved: false
    property bool m_isFreezing: false

    readonly property bool isFreezing: m_isFreezing
    readonly property string freezePath: m_freezePath

    property int canvasMinX: 0
    property int canvasMinY: 0
    property int canvasWidth: 1920
    property int canvasHeight: 1080

    function updateCanvasBounds() {
        let minX = 0, minY = 0, maxX = 1920, maxY = 1080;
        let found = false;
        if (typeof Hyprland !== "undefined" && Hyprland.monitors) {
            const mons = Hyprland.monitors.values || Hyprland.monitors;
            for (let i = 0; i < mons.length; i++) {
                const m = mons[i];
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

    property string m_rawFreezePath: ""

    function captureRegion() {
        if (root.isBusy) {
            console.warn(`[ScreenshotManager] Capture already in progress (state: ${root.m_state}), cancelling and restarting fresh.`);
            root.cancelCapture("Restarting capture");
        }

        root.m_lastError = "";
        root.m_selectedGeometry = "";
        root.m_wasSaved = false;
        root.m_isFreezing = false;
        root.m_freezePath = "";
        root.m_state = "selecting";
        root.updateCanvasBounds();
        root.captureStarted();
        selectionWatchdog.restart();

        const bgHex = root.colorToRgbaHex(AppearanceService.colSurface ?? "#141313", "80");
        const borderHex = root.colorToRgbaHex(AppearanceService.colPrimary ?? "#d0bcff", "ff");
        const selectionHex = root.colorToRgbaHex(AppearanceService.colPrimary ?? "#d0bcff", "33");

        slurpProcess.command = [
            "bash", "-c",
            `exec /usr/bin/slurp -d -b '${bgHex}' -c '${borderHex}' -s '${selectionHex}' -w 2 < /dev/null`
        ];

        root.m_rawFreezePath = "/tmp/quasar_freeze_" + Date.now() + ".png";
        freezeProcess.command = [
            "bash", "-c",
            `exec /usr/bin/grim '${root.m_rawFreezePath}' < /dev/null`
        ];
        freezeProcess.running = true;
        return true;
    }

    function captureFullScreen() {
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

        captureProcess.command = [
            "bash", "-c",
            `/usr/bin/grim '${root.escapeSingleQuote(root.m_tempFilePath)}' && /usr/bin/wl-copy --type image/png < '${root.escapeSingleQuote(root.m_tempFilePath)}'`
        ];

        captureProcess.running = true;
        return true;
    }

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

    function cancelCapture(reason) {
        selectionWatchdog.stop();
        captureWatchdog.stop();

        root.m_isFreezing = false;

        if (freezeProcess.running) {
            freezeProcess.running = false;
        }
        if (slurpProcess.running) {
            slurpProcess.running = false;
        }
        if (captureProcess.running) {
            captureProcess.running = false;
        }

        const toClean = root.m_rawFreezePath || root.m_freezePath;
        if (toClean.length > 0) {
            cleanupProcess.command = ["bash", "-c", `exec rm -f '${root.escapeSingleQuote(toClean)}'`];
            cleanupProcess.running = true;
            root.m_freezePath = "";
            root.m_rawFreezePath = "";
        }

        if (root.m_tempFilePath && root.m_tempFilePath.length > 0) {
            root.cleanupTempFile();
        }

        const wasBusy = root.isBusy;
        root.m_state = "idle";
        root.m_selectedGeometry = "";

        if (reason && reason.length > 0) {
            root.captureFailed(reason);
        } else if (wasBusy) {
            root.captureCancelled("Capture cancelled");
        }
    }

    function editInSatty(filePath) {
        const targetPath = (filePath && filePath.length > 0) ? filePath : root.m_tempFilePath;
        if (!targetPath || targetPath.length === 0) {
            console.warn("[ScreenshotManager] editInSatty called with no valid image path");
            return;
        }

        root.dismissPrompt();

        sattyProcess.command = [
            "bash", "-c",
            `exec /usr/bin/satty --filename '${root.escapeSingleQuote(targetPath)}' --output-filename '${root.escapeSingleQuote(root.generateScreenshotPath())}' --fullscreen --initial-tool brush`
        ];
        sattyProcess.running = true;
    }

    function dismissPrompt() {
        if (root.m_state === "prompting") {
            if (!root.m_wasSaved) {
                root.cleanupTempFile();
            }
            root.m_state = "idle";
            root.promptDismissed();
        }
    }

    function openContainingFolder() {
        folderProcess.command = ["bash", "-c", `exec /usr/bin/xdg-open '${root.escapeSingleQuote(root.screenshotsDirectory)}' < /dev/null`];
        folderProcess.running = true;
    }

    function generateTempPath() {
        const timestamp = Date.now();
        const rand = Math.floor(Math.random() * 100000);
        return `/tmp/qs_screenshot_${timestamp}_${rand}.png`;
    }

    function generateScreenshotPath() {
        const now = new Date();
        const pad = (n) => n.toString().padStart(2, '0');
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
        interval: 10000
        repeat: false
        onTriggered: {
            if (root.m_state === "capturing") {
                console.warn("[ScreenshotManager] Capture watchdog timeout (10s), aborting pipeline.");
                root.cancelCapture("Capture pipeline timed out");
            }
        }
    }

    Process {
        id: freezeProcess
        running: false

        onExited: (exitCode, exitStatus) => {
            if (root.m_state !== "selecting") return;
            if (exitCode === 0) {
                root.m_freezePath = root.m_rawFreezePath;
                root.m_isFreezing = true;
            }
            slurpProcess.running = true;
        }
    }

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

            let minX = root.canvasMinX;
            let minY = root.canvasMinY;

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

            if (freezeFile && freezeFile.length > 0 && cropArg.length > 0) {
                captureProcess.command = [
                    "bash", "-c",
                    `/usr/bin/magick '${root.escapeSingleQuote(freezeFile)}' -crop '${root.escapeSingleQuote(cropArg)}' +repage '${root.escapeSingleQuote(root.m_tempFilePath)}' && rm -f '${root.escapeSingleQuote(freezeFile)}' && exec /usr/bin/wl-copy --type image/png < '${root.escapeSingleQuote(root.m_tempFilePath)}'`
                ];
            } else {
                captureProcess.command = [
                    "bash", "-c",
                    `/usr/bin/grim -g '${root.escapeSingleQuote(root.m_selectedGeometry)}' '${root.escapeSingleQuote(root.m_tempFilePath)}' && rm -f '${root.escapeSingleQuote(freezeFile)}' && exec /usr/bin/wl-copy --type image/png < '${root.escapeSingleQuote(root.m_tempFilePath)}'`
                ];
            }
            captureProcess.running = true;
        }
    }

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

    Process {
        id: saveProcess
        running: false
    }

    Process {
        id: sattyProcess
        running: false
    }

    Process {
        id: folderProcess
        running: false
    }

    Process {
        id: cleanupProcess
        running: false
    }

    Component.onDestruction: {
        root.cancelCapture();
    }
}
```

---

### File: `screenshot/ScreenshotToast.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets" as Widgets

/**
 * ScreenshotToast.qml — Clean, Minimalist Material Design 3 Screenshot Toast
 *
 * Strict Reference Spec:
 *  1. Header: No icon. Bold title ("Screenshot Captured" / "Screenshot Saved") + muted subtitle ("Copied to clipboard" / filename).
 *  2. Actions: Save (secondary / outlined) on LEFT, Edit (primary / filled accent) on RIGHT.
 *  3. Card Geometry: 16px soft corner radius, borderless (border.width: 0), deep soft drop shadow.
 *  4. Monolithic Progress Rail: 2px hairline countdown track directly locked across the full bottom edge of the card.
 *  5. Widescreen Thumbnail: 96×60px (16:10) with subtle hover scrim and quick-open Satty launcher.
 */
Scope {
    id: scopeRoot

    // ───────────────────────── Public API ─────────────────────────
    property var screenshotManager: ScreenshotManager
    property bool toastActive: false
    property string tempPath: ""
    property double autoDismissDuration: 4500
    property bool isHovered: false
    property bool wasSaved: false

    // ────────────────────── Internal presentation state ──────────────────────
    property bool closing: false
    property real dismissProgress: 1.0
    property string savedPath: ""

    readonly property int cardWidth: 310
    readonly property bool cardVisible: scopeRoot.toastActive && !scopeRoot.closing

    readonly property string displayFileName: {
        const source = scopeRoot.savedPath.length > 0 ? scopeRoot.savedPath : scopeRoot.tempPath;
        if (source.length === 0) return "";
        const parts = source.split("/");
        return parts[parts.length - 1];
    }

    readonly property var focusedScreen: Quickshell.screens.find(
        s => s.name === Hyprland.focusedMonitor?.name
    ) ?? Quickshell.screens[0]

    // ────────────────────────────── Lifecycle ───────────────────────────────
    function show(path) {
        closeTimer.stop();
        scopeRoot.closing = false;
        scopeRoot.tempPath = path;
        scopeRoot.savedPath = "";
        scopeRoot.wasSaved = false;
        scopeRoot.isHovered = false;
        scopeRoot.toastActive = true;

        scopeRoot.dismissProgress = 1.0;
        countdownAnim.restart();
    }

    function dismiss() {
        if (!scopeRoot.toastActive || scopeRoot.closing)
            return;

        countdownAnim.stop();
        scopeRoot.closing = true;
        closeTimer.restart();
    }

    function finalizeDismiss() {
        scopeRoot.closing = false;
        scopeRoot.toastActive = false;
        scopeRoot.tempPath = "";
        scopeRoot.savedPath = "";
        scopeRoot.wasSaved = false;
        scopeRoot.isHovered = false;

        if (scopeRoot.screenshotManager && scopeRoot.screenshotManager.state === "prompting") {
            scopeRoot.screenshotManager.dismissPrompt();
        }
    }

    function extendCountdown() {
        if (!scopeRoot.toastActive || scopeRoot.closing)
            return;
        scopeRoot.dismissProgress = 1.0;
        countdownAnim.restart();
        if (scopeRoot.isHovered)
            countdownAnim.pause();
    }

    function openEditor(andDismiss) {
        if (scopeRoot.screenshotManager)
            scopeRoot.screenshotManager.editInSatty(scopeRoot.tempPath);
        if (andDismiss)
            scopeRoot.dismiss();
    }

    function saveToDisk() {
        if (scopeRoot.screenshotManager && !scopeRoot.wasSaved) {
            scopeRoot.screenshotManager.saveScreenshot();
            scopeRoot.wasSaved = true;
            scopeRoot.extendCountdown();
        }
    }

    Connections {
        target: scopeRoot.screenshotManager

        function onScreenshotSaved(finalPath) {
            scopeRoot.savedPath = finalPath;
            scopeRoot.wasSaved = true;
            scopeRoot.extendCountdown();
        }

        function onPromptDismissed() {
            scopeRoot.dismiss();
        }
    }

    // ═══════════════════════════════ Overlay ════════════════════════════════
    PanelWindow {
        id: toastWindow

        visible: scopeRoot.toastActive
        screen: scopeRoot.focusedScreen

        Connections {
            target: scopeRoot
            function onFocusedScreenChanged() {
                toastWindow.screen = scopeRoot.focusedScreen;
            }
        }

        WlrLayershell.namespace: "quickshell:screenshotToast"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        anchors {
            top: true
            right: true
        }

        margins {
            top: 34
            right: 12
        }

        color: "transparent"
        implicitWidth: scopeRoot.cardWidth + 24
        implicitHeight: 160

        mask: Region {
            item: card
        }

        Timer {
            id: closeTimer
            interval: 180
            repeat: false
            onTriggered: scopeRoot.finalizeDismiss()
        }

        NumberAnimation {
            id: countdownAnim
            target: scopeRoot
            property: "dismissProgress"
            from: 1.0
            to: 0.0
            duration: scopeRoot.autoDismissDuration
            easing.type: Easing.Linear
            running: false

            onFinished: {
                if (scopeRoot.toastActive && !scopeRoot.closing && scopeRoot.dismissProgress <= 0.01)
                    scopeRoot.dismiss();
            }
        }

        Widgets.StyledShadow {
            target: card
            blur: 0.70
            shadowOpacity: 0.50
            verticalOffset: 6
            opacity: card.opacity
            scale: card.scale
            transformOrigin: card.transformOrigin
        }

        // ──────────────────────────── Main Card ────────────────────────────
        Rectangle {
            id: card

            width: scopeRoot.cardWidth
            implicitHeight: contentColumn.implicitHeight + 24
            height: implicitHeight

            anchors {
                top: parent.top
                right: parent.right
                margins: 6
            }

            radius: 16
            color: AppearanceService.colSurfaceContainer
            border.width: 0
            clip: true

            transformOrigin: Item.TopRight
            opacity: scopeRoot.cardVisible ? 1.0 : 0.0
            scale: scopeRoot.cardVisible ? 1.0 : 0.94

            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Widgets.DotGridTexture {
                anchors.fill: parent
                dotSpacing: 16
                dotOpacity: 0.03
            }

            HoverHandler {
                id: cardHover
                onHoveredChanged: {
                    scopeRoot.isHovered = cardHover.hovered;
                    if (cardHover.hovered) {
                        if (countdownAnim.running && !countdownAnim.paused)
                            countdownAnim.pause();
                    } else if (scopeRoot.toastActive && !scopeRoot.closing) {
                        if (countdownAnim.paused)
                            countdownAnim.resume();
                        else
                            scopeRoot.extendCountdown();
                    }
                }
            }

            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: scopeRoot.dismiss()
            }

            ColumnLayout {
                id: contentColumn
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 12
                }
                spacing: 10

                // ─────────────────── Top Row: Thumbnail + Header Info + Close ───────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Widescreen Preview Thumbnail (96×60px, 16:10)
                    Widgets.RippleButton {
                        id: thumbButton
                        implicitWidth: 96
                        implicitHeight: 60
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: AppearanceService.colSurfaceContainerLowest
                        colBackgroundHover: AppearanceService.colSurfaceContainerLowest
                        border.width: 1
                        border.color: thumbHover.hovered
                            ? AppearanceService.colPrimary
                            : Qt.rgba(1, 1, 1, 0.08)
                        onClicked: scopeRoot.openEditor(false)

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: scopeRoot.tempPath.length > 0 ? ("file://" + scopeRoot.tempPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 280
                            cache: false
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }

                        // Hover Scrim
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: AppearanceService.rounding.small - 1
                            color: Qt.rgba(0, 0, 0, 0.45)
                            visible: opacity > 0.01
                            opacity: thumbHover.hovered ? 1.0 : 0.0

                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                Widgets.MaterialSymbol {
                                    text: "open_in_new"
                                    iconSize: 14
                                    color: "#ffffff"
                                }

                                Widgets.StyledText {
                                    text: "Satty"
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: "#ffffff"
                                }
                            }
                        }

                        HoverHandler {
                            id: thumbHover
                        }
                    }

                    // Textual Information & Status (Pure typography: bold title + muted subtitle)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 3

                        Widgets.StyledText {
                            Layout.fillWidth: true
                            text: scopeRoot.wasSaved ? "Screenshot Saved" : "Screenshot Captured"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: AppearanceService.colOnSurface
                            elide: Text.ElideRight
                        }

                        Widgets.StyledText {
                            Layout.fillWidth: true
                            text: scopeRoot.wasSaved && scopeRoot.displayFileName.length > 0
                                ? scopeRoot.displayFileName
                                : "Copied to clipboard"
                            font.pixelSize: 10
                            font.weight: Font.Normal
                            color: AppearanceService.colOnSurfaceVariant
                            elide: Text.ElideMiddle
                            opacity: 0.85
                        }
                    }

                    // Dismiss Button
                    Widgets.RippleButton {
                        implicitWidth: 24
                        implicitHeight: 24
                        buttonRadius: AppearanceService.rounding.full
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                        onClicked: scopeRoot.dismiss()

                        Widgets.MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 14
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                // ─────────────────── Action Row: Save (Secondary) on Left, Edit (Primary) on Right ───────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // 1. SECONDARY (LEFT): Save Button (Outlined / Muted Pill)
                    Widgets.RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: scopeRoot.wasSaved
                            ? AppearanceService.colPrimaryContainer
                            : "transparent"
                        colBackgroundHover: scopeRoot.wasSaved
                            ? AppearanceService.colPrimaryContainer
                            : AppearanceService.colSurfaceContainerHighest
                        border.width: 1
                        border.color: scopeRoot.wasSaved
                            ? Qt.alpha(AppearanceService.colPrimary, 0.6)
                            : AppearanceService.colOutlineVariant
                        onClicked: scopeRoot.saveToDisk()

                        Behavior on colBackground { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            Widgets.MaterialSymbol {
                                text: scopeRoot.wasSaved ? "check" : "save"
                                iconSize: 14
                                color: scopeRoot.wasSaved
                                    ? AppearanceService.colOnPrimaryContainer
                                    : AppearanceService.colOnSurfaceVariant
                            }

                            Widgets.StyledText {
                                text: scopeRoot.wasSaved ? "Saved" : "Save"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: scopeRoot.wasSaved
                                    ? AppearanceService.colOnPrimaryContainer
                                    : AppearanceService.colOnSurface
                            }
                        }
                    }

                    // 2. PRIMARY (RIGHT): Edit Button (Filled Accent Pill)
                    Widgets.RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: AppearanceService.colPrimary
                        colBackgroundHover: Qt.lighter(AppearanceService.colPrimary, 1.1)
                        border.width: 0
                        onClicked: scopeRoot.openEditor(true)

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            Widgets.MaterialSymbol {
                                text: "draw"
                                iconSize: 14
                                color: AppearanceService.colOnPrimary
                            }

                            Widgets.StyledText {
                                text: "Edit"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnPrimary
                            }
                        }
                    }
                }
            }

            // ─────────────────── Monolithic Integrated Full-Width Bottom Rail ───────────────────
            // Background track across entire width
            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: 2
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // Active countdown fill
            Rectangle {
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                }
                height: 2
                width: card.width * scopeRoot.dismissProgress
                color: scopeRoot.isHovered
                    ? AppearanceService.colOnSurfaceVariant
                    : AppearanceService.colPrimary
                opacity: scopeRoot.isHovered ? 0.6 : 1.0

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on opacity { NumberAnimation { duration: 140 } }
            }
        }
    }
}
```

---

## 4. Quasar Native Widgets (`widgets/`)

### File: `widgets/qmldir`
```qml
StyledText 1.0 StyledText.qml
StyledShadow 1.0 StyledShadow.qml
MaterialSymbol 1.0 MaterialSymbol.qml
RippleButton 1.0 RippleButton.qml
BarCapsule 1.0 BarCapsule.qml
DotGridTexture 1.0 DotGridTexture.qml
```

---

### File: `widgets/RippleButton.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * RippleButton.qml — Quasar Material Design Ripple Button
 *
 * Lightweight, zero-dependency button with expanding circular ripple wave,
 * smooth color transition, customizable radii, and hover states.
 */
Rectangle {
    id: root

    property color colBackground: AppearanceService.colSurfaceContainerLow
    property color colBackgroundHover: AppearanceService.colSurfaceContainerHigh
    property color colRipple: Qt.rgba(1, 1, 1, 0.20)
    property int buttonRadius: AppearanceService.rounding.small
    property bool pointingHandCursor: true

    property var acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

    default property alias content: contentItem.data
    signal clicked(var mouse)
    signal rightClicked()
    signal wheel(var wheel)
    signal wheelScrolled(var wheel)

    radius: buttonRadius
    color: mouseArea.containsMouse ? colBackgroundHover : colBackground
    clip: true

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    property real clickX: 0
    property real clickY: 0

    // Ripple wave layer (Z: 1)
    Rectangle {
        id: ripple
        z: 1
        x: root.clickX - (width / 2)
        y: root.clickY - (height / 2)
        width: 0
        height: 0
        radius: width / 2
        color: root.colRipple
        opacity: 0

        ParallelAnimation {
            id: rippleAnim

            NumberAnimation {
                target: ripple
                property: "width"
                from: 0
                to: Math.max(root.width, root.height) * 2.6
                duration: 360
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: ripple
                property: "height"
                from: 0
                to: Math.max(root.width, root.height) * 2.6
                duration: 360
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                NumberAnimation {
                    target: ripple
                    property: "opacity"
                    from: 0.75
                    to: 0.75
                    duration: 0
                }
                NumberAnimation {
                    target: ripple
                    property: "opacity"
                    to: 0.0
                    duration: 300
                    easing.type: Easing.OutQuad
                }
            }
        }
    }

    // Children content container (Z: 2)
    Item {
        id: contentItem
        z: 2
        anchors.fill: parent
    }

    // Mouse Interaction (Z: 3)
    MouseArea {
        id: mouseArea
        z: 3
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.acceptedButtons
        cursorShape: root.pointingHandCursor ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: (mouse) => {
            root.clickX = mouse.x;
            root.clickY = mouse.y;
            rippleAnim.restart();
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
            }
            root.clicked(mouse);
        }

        onWheel: (wheel) => {
            root.wheel(wheel);
            root.wheelScrolled(wheel);
        }
    }
}
```

---

### File: `widgets/MaterialSymbol.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * MaterialSymbol.qml — Quasar Standardized Material Symbol Icon
 */
Text {
    id: root

    property int iconSize: AppearanceService.fontSize.normal

    font.family: AppearanceService.iconFontFamily
    font.pixelSize: iconSize
    color: AppearanceService.colOnSurface
    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
```

---

### File: `widgets/StyledText.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import "../services"

Text {
    id: root

    font.family: AppearanceService.fontFamily
    color: AppearanceService.colOnSurface
    font.pixelSize: AppearanceService.fontSize.normal
}
```

---

### File: `widgets/StyledShadow.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

/**
 * StyledShadow.qml — Quasar Hardware-Accelerated Drop Shadow (Qt 6 Native MultiEffect)
 */
MultiEffect {
    id: root

    required property Item target

    property alias blur: root.shadowBlur
    property alias verticalOffset: root.shadowVerticalOffset
    property alias horizontalOffset: root.shadowHorizontalOffset
    property alias color: root.shadowColor
    property alias shadowOpacity: root.shadowOpacity

    anchors.fill: target
    source: target
    shadowEnabled: true
    shadowBlur: 0.5
    shadowColor: "#000000"
    shadowOpacity: 0.45
    shadowVerticalOffset: 6
    shadowHorizontalOffset: 0
    z: -1
}
```

---

### File: `widgets/DotGridTexture.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * DotGridTexture.qml — Lightweight Minimalist Dot Grid Background Pattern
 *
 * Pure declarative scene-graph implementation (zero Canvas/QEventLoop overhead).
 */
Item {
    id: root

    property int dotSpacing: 18
    property real dotOpacity: 0.08

    clip: true

    Row {
        anchors.centerIn: parent
        spacing: root.dotSpacing

        Repeater {
            model: Math.max(0, Math.floor(root.width / root.dotSpacing))

            Rectangle {
                width: 1.5
                height: 1.5
                radius: 1
                color: AppearanceService.colOnSurface
                opacity: root.dotOpacity
            }
        }
    }
}
```

---

### File: `widgets/BarCapsule.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * BarCapsule.qml — Quasar Island Status Bar Capsule Container
 */
Item {
    id: root

    property int radius: AppearanceService.rounding.full
    property color color: AppearanceService.colSurfaceContainer
    property int borderWidth: 1
    property color borderColor: AppearanceService.colOutlineVariant

    default property alias content: contentRow.data

    implicitHeight: Math.max(32, contentRow.implicitHeight + (AppearanceService.spacing.tight * 2))
    implicitWidth: contentRow.implicitWidth + (AppearanceService.spacing.loose * 2)

    StyledShadow {
        target: surface
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: root.radius
        color: root.color
        border.width: root.borderWidth
        border.color: root.borderColor

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: AppearanceService.spacing.normal
        }
    }
}
```

---

## 5. Design Tokens Reference (`AppearanceService.qml`)

```qml
// Selected token properties from AppearanceService.qml:
readonly property string fontFamily: "Inter, Roboto, sans-serif"
readonly property string iconFontFamily: "Material Symbols Rounded"

property color colPrimary: "#d0bcff"
property color colOnPrimary: "#381e72"
property color colPrimaryContainer: "#4f378b"
property color colOnPrimaryContainer: "#eaddff"
property color colSurface: "#141218"
property color colSurfaceContainer: "#211f24"
property color colSurfaceContainerLow: "#1d1b20"
property color colSurfaceContainerHigh: "#2b292f"
property color colSurfaceContainerHighest: "#36343a"
property color colSurfaceContainerLowest: "#0f0d13"
property color colOnSurface: "#e6e0e9"
property color colOnSurfaceVariant: "#cac4d0"
property color colOutlineVariant: "#49454f"
property color colShadow: "#000000"

readonly property QtObject rounding: QtObject {
    readonly property int small: 8
    readonly property int normal: 12
    readonly property int large: 16
    readonly property int full: 9999
}

readonly property QtObject fontSize: QtObject {
    readonly property int smaller: 10
    readonly property int small: 11
    readonly property int normal: 13
    readonly property int medium: 15
    readonly property int large: 18
}

readonly property QtObject spacing: QtObject {
    readonly property int tight: 4
    readonly property int normal: 8
    readonly property int loose: 12
    readonly property int section: 16
}
```
