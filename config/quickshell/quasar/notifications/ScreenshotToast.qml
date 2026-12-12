pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

/**
 * ScreenshotToast.qml — Quasar Interactive Screenshot Toast Card
 *
 * Appears instantly when a screenshot is captured with:
 * 1. High-resolution thumbnail preview of the captured region
 * 2. Instant Action buttons: "Edit in Satty", "Copy", "Save/Saved", "Dismiss"
 * 3. Animated countdown bar with hover-pause
 */
Scope {
    id: scopeRoot

    property bool toastActive: false
    property string currentPath: ""
    property double autoDismissDuration: 6000
    property bool isHovered: false
    property bool isCopied: false

    Connections {
        target: ScreencopyService

        function onCaptureCompleted(path) {
            scopeRoot.show(path);
        }
    }

    function show(path) {
        scopeRoot.currentPath = path;
        scopeRoot.isCopied = true;
        scopeRoot.toastActive = true;
        dismissProgressBar.progressRatio = 1.0;
        dismissProgressAnim.restart();
        dismissTimer.restart();
    }

    function dismiss() {
        dismissTimer.stop();
        dismissProgressAnim.stop();
        scopeRoot.toastActive = false;
        scopeRoot.currentPath = "";
    }

    property var focusedScreen: Quickshell.screens.find(
        s => s.name === Hyprland.focusedMonitor?.name
    ) ?? Quickshell.screens[0]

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
            top: 56
            right: 16
        }

        color: "transparent"
        implicitWidth: 360
        implicitHeight: cardBackground.implicitHeight + 16

        mask: Region {
            item: cardBackground
        }

        Timer {
            id: dismissTimer
            interval: scopeRoot.autoDismissDuration
            repeat: false
            running: false
            onTriggered: {
                scopeRoot.dismiss();
            }
        }

        Rectangle {
            id: cardBackground
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 8
            }
            implicitHeight: contentColumn.implicitHeight + 24
            radius: 16
            color: AppearanceService.colors.surfaceContainer ?? "#1e1f22"
            border.width: 1
            border.color: AppearanceService.colors.outlineVariant ?? "rgba(255, 255, 255, 0.1)"
            clip: true

            // Hover tracking INSIDE the card only
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    scopeRoot.isHovered = true;
                    dismissTimer.stop();
                    dismissProgressAnim.pause();
                }
                onExited: {
                    scopeRoot.isHovered = false;
                    if (scopeRoot.toastActive) {
                        dismissProgressAnim.resume();
                        dismissTimer.restart();
                    }
                }
            }

            ColumnLayout {
                id: contentColumn
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 14
                }
                spacing: 12

                // Top row: thumbnail + metadata + close button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Thumbnail container
                    Rectangle {
                        id: thumbnailContainer
                        implicitWidth: 96
                        implicitHeight: 64
                        radius: 8
                        clip: true
                        color: AppearanceService.colors.surfaceContainerLowest ?? "#141316"
                        border.width: 1
                        border.color: AppearanceService.colors.outlineVariant ?? "rgba(255, 255, 255, 0.08)"

                        Image {
                            anchors.fill: parent
                            source: scopeRoot.currentPath.length > 0 ? ("file://" + scopeRoot.currentPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            cache: false
                            smooth: true
                            asynchronous: true
                        }
                    }

                    // Text Info
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            text: "Screenshot Captured"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            color: AppearanceService.colors.onSurface ?? "#ffffff"
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Saved to Pictures/Screenshots"
                            font.pixelSize: 11
                            color: AppearanceService.colors.onSurfaceVariant ?? "#c4c6d0"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Close Button
                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 14
                        color: closeMouse.containsMouse ? (AppearanceService.colors.surfaceContainerHigh ?? "#2b2930") : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 12
                            color: AppearanceService.colors.onSurfaceVariant ?? "#c4c6d0"
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: scopeRoot.dismiss()
                        }
                    }
                }

                // Action buttons row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Copy action button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 8
                        color: copyMouse.containsMouse
                            ? (AppearanceService.colors.surfaceContainerHigh ?? "#2b2930")
                            : (AppearanceService.colors.surfaceContainerLow ?? "#1d1b20")
                        border.width: 1
                        border.color: AppearanceService.colors.outlineVariant ?? "rgba(255, 255, 255, 0.1)"

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: scopeRoot.isCopied ? "✓" : "📋"
                                font.pixelSize: 12
                                color: scopeRoot.isCopied ? (AppearanceService.colors.primary ?? "#d0bcff") : (AppearanceService.colors.onSurface ?? "#ffffff")
                            }

                            Text {
                                text: scopeRoot.isCopied ? "Copied" : "Copy"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: scopeRoot.isCopied ? (AppearanceService.colors.primary ?? "#d0bcff") : (AppearanceService.colors.onSurface ?? "#ffffff")
                            }
                        }

                        MouseArea {
                            id: copyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ScreencopyService.copyToClipboard(scopeRoot.currentPath);
                                scopeRoot.isCopied = true;
                            }
                        }
                    }

                    // Edit in Satty action button
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 8
                        color: editMouse.containsMouse
                            ? (AppearanceService.colors.primaryFixed ?? "#eaddff")
                            : (AppearanceService.colors.primary ?? "#d0bcff")

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "✏️"
                                font.pixelSize: 12
                            }

                            Text {
                                text: "Edit"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: AppearanceService.colors.onPrimary ?? "#381e72"
                            }
                        }

                        MouseArea {
                            id: editMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ScreencopyService.editInSatty(scopeRoot.currentPath);
                                scopeRoot.dismiss();
                            }
                        }
                    }
                }
            }

            // Auto-dismiss bottom countdown progress line
            Rectangle {
                id: dismissProgressBar
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                }
                height: 3
                color: AppearanceService.colors.primary ?? "#d0bcff"
                opacity: 0.9
                width: parent.width * progressRatio

                property real progressRatio: 1.0

                NumberAnimation on progressRatio {
                    id: dismissProgressAnim
                    from: 1.0
                    to: 0.0
                    duration: scopeRoot.autoDismissDuration
                    running: false
                }
            }
        }
    }
}
