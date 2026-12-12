pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * HardwareDeck.qml — Modern interactive hardware controls & system telemetry.
 *
 * Replaces the awkward circular dials with direct-manipulation capsule sliders
 * for Screen Brightness and Audio Volume, plus a compact telemetry status row
 * for CPU and RAM.
 */
ColumnLayout {
    id: root

    spacing: 10
    Layout.fillWidth: true

    // =========================================================================
    // 1. Dual Interactive Sliders (Screen & Volume)
    // =========================================================================
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        // ---- Volume Slider --------------------------------------------------
        Rectangle {
            id: volSlider
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 44
            radius: 12
            color: AppearanceService.colSurfaceContainerHigh
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)
            clip: true

            readonly property real vol: AudioService.volume
            readonly property bool muted: AudioService.muted

            // Filled progress level
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * (volSlider.muted ? 0 : Math.max(0, Math.min(1, volSlider.vol / 2.0)))
                radius: parent.radius
                color: volSlider.muted
                       ? AppearanceService.colSurfaceContainerHighest
                       : AppearanceService.colPrimaryContainer

                Behavior on width {
                    NumberAnimation { duration: 80 }
                }
            }

            // Foreground content
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                MaterialSymbol {
                    text: volSlider.muted ? "volume_off" : (volSlider.vol > 0.5 ? "volume_up" : (volSlider.vol > 0 ? "volume_down" : "volume_mute"))
                    iconSize: 20
                    color: volSlider.muted ? AppearanceService.colError : AppearanceService.colOnSurface
                }

                Text {
                    text: "Sound"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: volSlider.muted ? "Muted" : Math.round(volSlider.vol * 100) + "%"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: volSlider.muted ? AppearanceService.colError : AppearanceService.colOnSurface
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function setVol(mouseX: real): void {
                    const ratio = Math.max(0, Math.min(1, mouseX / width)) * 2.0;
                    AudioService.setVolume(ratio);
                }

                onPressed: mouse => {
                    // Clicking the icon area toggles mute
                    if (mouse.x < 38) {
                        AudioService.toggleMute();
                    } else {
                        setVol(mouse.x);
                    }
                }

                onPositionChanged: mouse => {
                    if (pressed && mouse.x >= 38) {
                        setVol(mouse.x);
                    }
                }

                onWheel: wheel => {
                    if (wheel.angleDelta.y > 0) AudioService.incrementVolume(0.05);
                    else AudioService.decrementVolume(0.05);
                }
            }
        }

        // ---- Brightness Slider ----------------------------------------------
        Rectangle {
            id: brightSlider
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 44
            radius: 12
            color: AppearanceService.colSurfaceContainerHigh
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)
            clip: true

            readonly property real level: BrightnessService.screenBrightness

            // Filled progress level
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, brightSlider.level))
                radius: parent.radius
                color: AppearanceService.colPrimaryContainer

                Behavior on width {
                    NumberAnimation { duration: 80 }
                }
            }

            // Foreground content
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                MaterialSymbol {
                    text: "brightness_6"
                    iconSize: 19
                    color: AppearanceService.colOnSurface
                }

                Text {
                    text: "Screen"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: Math.round(brightSlider.level * 100) + "%"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: AppearanceService.colOnSurface
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function setBright(mouseX: real): void {
                    const ratio = Math.max(0.05, Math.min(1.0, mouseX / width));
                    BrightnessService.setScreenBrightness(ratio);
                }

                onPressed: mouse => setBright(mouse.x)
                onPositionChanged: mouse => {
                    if (pressed) setBright(mouse.x);
                }

                onWheel: wheel => {
                    const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                    BrightnessService.setScreenBrightness(brightSlider.level + delta);
                }
            }
        }
    }

    // =========================================================================
    // 2. Compact System Telemetry (CPU & RAM)
    // =========================================================================
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        // ---- CPU Telemetry --------------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 36
            radius: 10
            color: AppearanceService.colSurfaceContainerHigh
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.04)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                MaterialSymbol {
                    text: "memory"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "CPU"
                    font.pixelSize: 11
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                }

                // Mini progress track
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 2.5
                    color: AppearanceService.colSurfaceContainerHighest

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0, Math.min(1, SystemMonitorService.cpuUsage))
                        radius: parent.radius
                        color: SystemMonitorService.cpuUsage > 0.85
                               ? AppearanceService.colError
                               : AppearanceService.colPrimary
                    }
                }

                Text {
                    text: Math.round(SystemMonitorService.cpuUsage * 100) + "%"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: AppearanceService.colOnSurface
                }
            }
        }

        // ---- Memory Telemetry -----------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 36
            radius: 10
            color: AppearanceService.colSurfaceContainerHigh
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.04)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                MaterialSymbol {
                    text: "storage"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "RAM"
                    font.pixelSize: 11
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                }

                // Mini progress track
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 2.5
                    color: AppearanceService.colSurfaceContainerHighest

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0, Math.min(1, SystemMonitorService.memUsage))
                        radius: parent.radius
                        color: SystemMonitorService.memUsage > 0.85
                               ? AppearanceService.colError
                               : AppearanceService.colPrimary
                    }
                }

                Text {
                    text: Math.round(SystemMonitorService.memUsage * 100) + "%"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: AppearanceService.colOnSurface
                }
            }
        }
    }
}
