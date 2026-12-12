pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * DevCpuCard.qml — CPU Realtime Graph & Load Monitor for Variant 4.
 */
Rectangle {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 24
    radius: 16
    color: AppearanceService.colSurfaceContainerHigh
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)
    clip: true

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            MaterialSymbol {
                text: "memory"
                iconSize: 18
                color: AppearanceService.colPrimary
            }

            Text {
                text: "CPU Activity"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurface
            }

            Text {
                text: SystemMonitorService.tempC > 0 ? `•  ${SystemMonitorService.tempC}°C` : ""
                font.pixelSize: 11
                font.family: AppearanceService.fontFamilyMono
                color: SystemMonitorService.tempC > 80 ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant
                visible: SystemMonitorService.tempC > 0
            }

            Item { Layout.fillWidth: true }

            Text {
                text: `${Math.round(SystemMonitorService.cpuUsage * 100)}%`
                font.pixelSize: 16
                font.weight: Font.Bold
                font.family: AppearanceService.fontFamilyMono
                color: SystemMonitorService.cpuUsage > 0.85 ? AppearanceService.colError : AppearanceService.colOnSurface
            }
        }

        // 60-second real-time Sparkline
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: 8
            color: AppearanceService.colSurfaceContainerLowest
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.04)
            clip: true

            Sparkline {
                anchors.fill: parent
                anchors.margins: 4
                values: SystemMonitorService.cpuHistory
                stroke: AppearanceService.colPrimary
                thickness: 1.5
            }
        }

        // Per-core load grid (if available)
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            visible: SystemMonitorService.coreUsage.length > 0

            Repeater {
                model: SystemMonitorService.coreUsage

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 6
                    radius: 3
                    color: AppearanceService.colSurfaceContainerHighest

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0, Math.min(1, parent.modelData))
                        radius: parent.radius
                        color: parent.modelData > 0.85 ? AppearanceService.colError : AppearanceService.colPrimary
                    }
                }
            }
        }
    }
}
