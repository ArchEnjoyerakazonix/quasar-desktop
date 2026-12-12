pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * BentoDiagnostics.qml — 2-column modular telemetry cards.
 *
 * Left: Battery & Power state with time remaining.
 * Right: CPU & RAM live utilization with bars and temperatures.
 */
RowLayout {
    id: root

    Layout.fillWidth: true
    spacing: 10

    // ---- 1. Battery & Power Tile -------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 78
        radius: 16
        color: (BatteryService.percent <= 15 && !BatteryService.charging)
               ? AppearanceService.colErrorContainer
               : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: (BatteryService.percent <= 15 && !BatteryService.charging)
                      ? AppearanceService.colError
                      : Qt.rgba(1, 1, 1, 0.06)

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Icon Circle
            Rectangle {
                implicitWidth: 40
                implicitHeight: 40
                radius: height / 2
                color: (BatteryService.percent <= 15 && !BatteryService.charging)
                       ? Qt.rgba(1, 0, 0, 0.2)
                       : (BatteryService.charging ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHighest)

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: BatteryService.charging
                          ? "battery_charging_full"
                          : (BatteryService.percent <= 15
                             ? "battery_alert"
                             : (BatteryService.percent > 90 ? "battery_full" : "battery_5_bar"))
                    iconSize: 22
                    color: (BatteryService.percent <= 15 && !BatteryService.charging)
                           ? AppearanceService.colOnErrorContainer
                           : (BatteryService.charging ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                RowLayout {
                    spacing: 6
                    Text {
                        text: BatteryService.percent >= 0 ? `${BatteryService.percent}%` : "AC Power"
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        font.family: AppearanceService.fontFamilyMono
                        color: (BatteryService.percent <= 15 && !BatteryService.charging)
                               ? AppearanceService.colOnErrorContainer
                               : AppearanceService.colOnSurface
                    }

                    Text {
                        text: BatteryService.charging ? ("• " + LocaleService.t("battery.charging", "Charging")) : ""
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.family: AppearanceService.fontFamily
                        color: AppearanceService.colPrimary
                        visible: BatteryService.charging
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: BatteryService.charging
                          ? (BatteryService.hoursRemaining > 0 ? BatteryService.formatRemaining() : LocaleService.t("battery.connected", "Connected to power"))
                          : (BatteryService.hoursRemaining > 0 ? BatteryService.formatRemaining() : LocaleService.t("battery.on_battery", "On Battery"))
                    font.pixelSize: 11
                    font.family: AppearanceService.fontFamily
                    color: (BatteryService.percent <= 15 && !BatteryService.charging)
                           ? AppearanceService.colOnErrorContainer
                           : AppearanceService.colOnSurfaceVariant
                    elide: Text.ElideRight
                }
            }
        }
    }

    // ---- 2. System Hardware Tile (CPU & RAM) --------------------------------
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 78
        radius: 16
        color: AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            // CPU Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                MaterialSymbol {
                    text: "memory"
                    iconSize: 15
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "CPU"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                }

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
                        color: SystemMonitorService.cpuUsage > 0.85 ? AppearanceService.colError : AppearanceService.colPrimary
                    }
                }

                Text {
                    text: `${Math.round(SystemMonitorService.cpuUsage * 100)}%`
                          + (SystemMonitorService.tempC > 0 ? ` (${SystemMonitorService.tempC}°)` : "")
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamilyMono
                    color: AppearanceService.colOnSurface
                }
            }

            // RAM Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                MaterialSymbol {
                    text: "storage"
                    iconSize: 15
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "RAM"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                }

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
}
