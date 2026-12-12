pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * TemperaturePopover.qml — a thermometer, and every sensor behind it.
 *
 * The bar shows the package because a bar fits one number, but the part that
 * throttles first is often another one. The column is the shape everybody
 * already reads as heat; the list underneath is what the machine actually said.
 */
ReadoutPopover {
    id: root

    symbol: "device_thermostat"
    title: LocaleService.t("popover.temp.title", "Temperature")
    level: root.fraction
    accent: SystemMonitorService.tempC > 85 ? AppearanceService.colError
          : SystemMonitorService.tempC > 70 ? AppearanceService.colTertiary
          : AppearanceService.colPrimary
    caption: SensorsService.sensors.length > 0
        ? LocaleService.t("popover.temp.sensors", "%1 sensors").replace("%1", SensorsService.sensors.length)
        : LocaleService.t("popover.temp.package", "Package")
    headline: SystemMonitorService.tempC > 0 ? SystemMonitorService.tempC + "°" : "--"

    onOpenChanged: SensorsService.watching = open

    readonly property real fraction: Math.max(0, Math.min(1, SystemMonitorService.tempC / 100))

    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        // The column
        Item {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 116

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 12
                height: parent.height - 22
                radius: 6
                color: AppearanceService.colSurfaceContainerHighest
            }

            // Zones, so a number has somewhere to stand: cool, warm, hot.
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 22 - (parent.height - 22) * 0.8
                width: 12
                height: (parent.height - 22) * 0.2
                color: Qt.alpha(AppearanceService.colError, 0.28)
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 12
                height: Math.max(6, (parent.height - 22) * root.fraction)
                y: (parent.height - 22) - height
                radius: 6
                color: SystemMonitorService.tempC > 85 ? AppearanceService.colError
                     : SystemMonitorService.tempC > 70 ? AppearanceService.colTertiary
                     : AppearanceService.colPrimary

                Behavior on height {
                    NumberAnimation {
                        duration: AppearanceService.anim.slow
                        easing.type: Easing.Bezier
                        easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                    }
                }
                Behavior on color { ColorAnimation { duration: AppearanceService.anim.slow } }
            }

            // The bulb
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: 22
                height: 22
                radius: 11
                color: SystemMonitorService.tempC > 85 ? AppearanceService.colError
                     : SystemMonitorService.tempC > 70 ? AppearanceService.colTertiary
                     : AppearanceService.colPrimary
                Behavior on color { ColorAnimation { duration: AppearanceService.anim.slow } }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                model: SensorsService.sensors.slice(0, 6)

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: modelData.celsius > 85 ? AppearanceService.colError
                             : modelData.celsius > 70 ? AppearanceService.colTertiary
                             : AppearanceService.colPrimary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.label
                            font.pixelSize: AppearanceService.fontSize.small
                            color: AppearanceService.colOnSurface
                            elide: Text.ElideRight
                        }

                        StyledText {
                            text: modelData.chip
                            font.pixelSize: AppearanceService.fontSize.tiny
                            color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                        }
                    }

                    StyledText {
                        text: modelData.celsius + "°"
                        font.family: AppearanceService.fontFamilyMono
                        font.pixelSize: AppearanceService.fontSize.small
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }
            }

            StyledText {
                visible: SensorsService.sensors.length === 0
                text: LocaleService.t("popover.temp.no_sensors", "No sensors reported")
                font.pixelSize: AppearanceService.fontSize.small
                color: AppearanceService.colOnSurfaceVariant
            }
        }
    }
}
