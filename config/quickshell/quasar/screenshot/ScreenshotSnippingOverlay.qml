pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

Item {
    id: root

    property var screenshotManager

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: snipWindow
                required property var modelData

                screen: modelData
                color: "#000000"

                WlrLayershell.namespace: "quickshell:screenshotSnipping"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: (root.screenshotManager && root.screenshotManager.isSnipping) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }

                // Only the monitor the snip was started on is covered; an empty
                // snipMonitor means we could not tell, so fall back to all of them.
                readonly property bool isSnipTarget: {
                    if (!root.screenshotManager) return false;
                    const only = root.screenshotManager.snipMonitor;
                    return only.length === 0 || only === modelData.name;
                }

                visible: root.screenshotManager
                    ? (root.screenshotManager.isSnipping
                       && root.screenshotManager.freezePath.length > 0
                       && isSnipTarget)
                    : false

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

                Shortcut {
                    sequence: "Escape"
                    onActivated: root.screenshotManager.cancelCapture("Cancelled by user")
                }

                // 1. Frozen Screenshot Base Image (Guaranteed 100% Solid Underlay with Multi-Monitor Alignment)
                Item {
                    anchors.fill: parent
                    clip: true

                    Image {
                        id: freezeImg
                        x: root.screenshotManager ? -(snipWindow.monX - root.screenshotManager.canvasMinX) : 0
                        y: root.screenshotManager ? -(snipWindow.monY - root.screenshotManager.canvasMinY) : 0
                        width: root.screenshotManager ? root.screenshotManager.canvasWidth : parent.width
                        height: root.screenshotManager ? root.screenshotManager.canvasHeight : parent.height
                        source: (root.screenshotManager && root.screenshotManager.freezePath.length > 0) ? ("file://" + root.screenshotManager.freezePath) : ""
                        cache: false
                        asynchronous: false
                        smooth: false
                        fillMode: Image.Stretch
                    }
                }

                // 2. Interactive Selection Canvas & Scrim Mask
                Item {
                    id: selectionCanvas
                    anchors.fill: parent

                    property real startX: 0
                    property real startY: 0
                    property real currentX: 0
                    property real currentY: 0
                    property bool selecting: false

                    readonly property real selX: Math.min(startX, currentX)
                    readonly property real selY: Math.min(startY, currentY)
                    readonly property real selW: Math.abs(currentX - startX)
                    readonly property real selH: Math.abs(currentY - startY)

                    // Scrim Rectangles (4 pieces dimming unselected regions)
                    // Top scrim
                    Rectangle {
                        x: 0; y: 0
                        width: parent.width
                        height: selectionCanvas.selecting ? selectionCanvas.selY : parent.height
                        color: Qt.rgba(0, 0, 0, 0.45)
                    }
                    // Bottom scrim
                    Rectangle {
                        x: 0
                        y: selectionCanvas.selecting ? (selectionCanvas.selY + selectionCanvas.selH) : parent.height
                        width: parent.width
                        height: selectionCanvas.selecting ? Math.max(0, parent.height - (selectionCanvas.selY + selectionCanvas.selH)) : 0
                        color: Qt.rgba(0, 0, 0, 0.45)
                    }
                    // Left scrim
                    Rectangle {
                        x: 0
                        y: selectionCanvas.selecting ? selectionCanvas.selY : 0
                        width: selectionCanvas.selecting ? selectionCanvas.selX : 0
                        height: selectionCanvas.selecting ? selectionCanvas.selH : 0
                        color: Qt.rgba(0, 0, 0, 0.45)
                    }
                    // Right scrim
                    Rectangle {
                        x: selectionCanvas.selecting ? (selectionCanvas.selX + selectionCanvas.selW) : parent.width
                        y: selectionCanvas.selecting ? selectionCanvas.selY : 0
                        width: selectionCanvas.selecting ? Math.max(0, parent.width - (selectionCanvas.selX + selectionCanvas.selW)) : 0
                        height: selectionCanvas.selecting ? selectionCanvas.selH : 0
                        color: Qt.rgba(0, 0, 0, 0.45)
                    }

                    // Selection Box Border & Dimension Badge
                    Rectangle {
                        visible: selectionCanvas.selecting && selectionCanvas.selW > 2 && selectionCanvas.selH > 2
                        x: selectionCanvas.selX
                        y: selectionCanvas.selY
                        width: selectionCanvas.selW
                        height: selectionCanvas.selH
                        color: "transparent"
                        border.width: 2
                        // Follows the system accent like every other surface;
                        // this was the shipped default green, frozen in place.
                        border.color: AppearanceService.colPrimary

                        // Floating Dimension Badge
                        Rectangle {
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: selectionCanvas.selW > 40 && selectionCanvas.selH > 20
                            width: dimText.implicitWidth + 14
                            height: 22
                            radius: 11
                            color: AppearanceService.colSurfaceContainerHighest
                            border.width: 1
                            border.color: AppearanceService.colPrimary

                            Text {
                                id: dimText
                                anchors.centerIn: parent
                                text: `${Math.round(selectionCanvas.selW)} × ${Math.round(selectionCanvas.selH)}`
                                font.pixelSize: 11
                                font.bold: true
                                color: AppearanceService.colPrimary
                            }
                        }
                    }

                    // Mouse Interaction
                    MouseArea {
                        id: snipMouse
                        anchors.fill: parent
                        cursorShape: Qt.CrossCursor
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton

                        onPressed: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.screenshotManager.cancelCapture("Cancelled by right click");
                                return;
                            }
                            const clampedX = Math.max(0, Math.min(parent.width, mouse.x));
                            const clampedY = Math.max(0, Math.min(parent.height, mouse.y));
                            selectionCanvas.startX = clampedX;
                            selectionCanvas.startY = clampedY;
                            selectionCanvas.currentX = clampedX;
                            selectionCanvas.currentY = clampedY;
                            selectionCanvas.selecting = true;
                        }

                        onPositionChanged: (mouse) => {
                            if (selectionCanvas.selecting) {
                                selectionCanvas.currentX = Math.max(0, Math.min(parent.width, mouse.x));
                                selectionCanvas.currentY = Math.max(0, Math.min(parent.height, mouse.y));
                            }
                        }

                        onReleased: (mouse) => {
                            if (selectionCanvas.selecting) {
                                selectionCanvas.selecting = false;
                                if (mouse) {
                                    selectionCanvas.currentX = Math.max(0, Math.min(parent.width, mouse.x));
                                    selectionCanvas.currentY = Math.max(0, Math.min(parent.height, mouse.y));
                                }
                                const w = Math.round(selectionCanvas.selW);
                                const h = Math.round(selectionCanvas.selH);
                                if (w >= 5 && h >= 5) {
                                    const localX = Math.max(0, Math.min(parent.width - w, Math.round(selectionCanvas.selX)));
                                    const localY = Math.max(0, Math.min(parent.height - h, Math.round(selectionCanvas.selY)));
                                    const globalX = Math.round(snipWindow.monX + localX);
                                    const globalY = Math.round(snipWindow.monY + localY);
                                    root.screenshotManager.finishSnipping(globalX, globalY, w, h, localX, localY);
                                } else {
                                    root.screenshotManager.cancelCapture("Selection too small");
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
