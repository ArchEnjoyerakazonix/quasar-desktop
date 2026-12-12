pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * CompactTelemetry.qml — Minimal single-row hardware telemetry.
 */
RowLayout {
    id: root

    Layout.fillWidth: true
    spacing: 10

    // ---- CPU ---------------------------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 34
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
                iconSize: 15
                color: AppearanceService.colOnSurfaceVariant
            }

            Text {
                text: "CPU"
                font.pixelSize: 11
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: AppearanceService.colSurfaceContainerHighest

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.max(0, Math.min(1, SystemMonitorService.cpuUsage))
                    radius: parent.radius
                    color: SystemMonitorService.cpuUsage > 0.85 ? AppearanceService.colError : AppearanceService.colPrimary
                }
            }

            Text {
                text: `${Math.round(SystemMonitorService.cpuUsage * 100)}%`
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.family: AppearanceService.fontFamilyMono
                color: AppearanceService.colOnSurface
            }
        }
    }

    // ---- RAM ---------------------------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 34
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
                iconSize: 15
                color: AppearanceService.colOnSurfaceVariant
            }

            Text {
                text: "RAM"
                font.pixelSize: 11
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: AppearanceService.colSurfaceContainerHighest

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.max(0, Math.min(1, SystemMonitorService.memUsage))
                    radius: parent.radius
                    color: SystemMonitorService.memUsage > 0.85 ? AppearanceService.colError : AppearanceService.colPrimary
                }
            }

            Text {
                text: `${Math.round(SystemMonitorService.memUsage * 100)}%`
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.family: AppearanceService.fontFamilyMono
                color: AppearanceService.colOnSurface
            }
        }
    }
}
