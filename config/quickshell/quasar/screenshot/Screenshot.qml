pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    ScreenshotSnippingOverlay {
        screenshotManager: ScreenshotManager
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

        function captureFullScreen(output: string): void {
            ScreenshotManager.captureFullScreen(output);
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
