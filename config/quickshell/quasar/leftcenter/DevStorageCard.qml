pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * DevStorageCard.qml — Memory (RAM) & NVMe/Disk utilization for Variant 4.
 */
Rectangle {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 24
    radius: 16
    color: AppearanceService.colSurfaceContainerHigh
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // ---- 1. RAM Row ----------------------------------------------------
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                MaterialSymbol {
                    text: "storage"
                    iconSize: 15
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "Memory (RAM)"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: `${(Math.round(SystemMonitorService.memUsedGb * 10) / 10).toFixed(1)} / ${(Math.round(SystemMonitorService.memTotalGb * 10) / 10).toFixed(1)} GB (${Math.round(SystemMonitorService.memUsage * 100)}%)`
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: AppearanceService.colOnSurface
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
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
        }

        // ---- 2. Disk Row ---------------------------------------------------
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                MaterialSymbol {
                    text: "hard_drive"
                    iconSize: 15
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "Storage (Root)"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: `${Math.round(SystemMonitorService.diskUsedGb)} / ${Math.round(SystemMonitorService.diskTotalGb)} GB (${Math.round(SystemMonitorService.diskPercent)}%)`
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: AppearanceService.colOnSurface
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: AppearanceService.colSurfaceContainerHighest

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.max(0, Math.min(1, SystemMonitorService.diskUsage))
                    radius: parent.radius
                    color: SystemMonitorService.diskUsage > 0.90 ? AppearanceService.colError : AppearanceService.colPrimary
                }
            }
        }
    }
}
