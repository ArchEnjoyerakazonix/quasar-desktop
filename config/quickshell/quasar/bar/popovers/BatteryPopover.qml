pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * BatteryPopover.qml — how long, and how much of the cell is left.
 *
 * Two things a percentage cannot say. Time remaining comes from what the
 * machine is drawing right now; health is what the pack can still hold
 * against what it shipped with, and on an older machine that is the number
 * that explains why "100%" is not the afternoon it used to be.
 */
ReadoutPopover {
    id: root

    symbol: BatteryService.charging ? "battery_charging_full" : "battery_full"
    title: LocaleService.t("popover.battery.title", "Battery")
    level: Math.max(0, BatteryService.percent) / 100
    accent: BatteryService.charging ? AppearanceService.colPrimary
          : BatteryService.percent <= 15 ? AppearanceService.colError
          : BatteryService.percent <= 30 ? AppearanceService.colTertiary
          : AppearanceService.colPrimary
    caption: ""
    headline: BatteryService.percent >= 0 ? BatteryService.percent + "%" : "--"

    RowLayout {
        Layout.fillWidth: true
        spacing: 16

        // The cell
        Item {
            Layout.preferredWidth: 52
            Layout.preferredHeight: 96

            Rectangle {   // terminal
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                width: 18
                height: 6
                radius: 2
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                id: shell
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: 44
                height: 90
                radius: 10
                color: "transparent"
                border.width: 2
                border.color: AppearanceService.colOnSurfaceVariant
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 4
                    height: Math.max(4, (shell.height - 8) * Math.max(0, BatteryService.percent) / 100)
                    radius: 6
                    color: BatteryService.charging ? AppearanceService.colPrimary
                         : BatteryService.percent <= 15 ? AppearanceService.colError
                         : BatteryService.percent <= 30 ? AppearanceService.colTertiary
                         : AppearanceService.colPrimary

                    Behavior on height {
                        NumberAnimation {
                            duration: AppearanceService.anim.slow
                            easing.type: Easing.Bezier
                            easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                        }
                    }
                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.slow } }

                    // While charging a highlight runs up the fill, which is the
                    // only motion in the set that means "still happening".
                    Rectangle {
                        id: spark
                        visible: BatteryService.charging
                        width: parent.width
                        height: 16
                        color: Qt.alpha(AppearanceService.colOnPrimary, 0.28)

                        SequentialAnimation on y {
                            running: BatteryService.charging
                            loops: Animation.Infinite
                            NumberAnimation { from: spark.parent.height; to: -16; duration: 1400 }
                            PauseAnimation { duration: 500 }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 9

            Repeater {
                model: [
                    { label: LocaleService.t("popover.battery.draw", "Draw"),   value: BatteryService.powerW.toFixed(1) + " W" },
                    { label: LocaleService.t("popover.battery.charge", "Charge"), value: BatteryService.energyNowWh.toFixed(1) + " Wh" },
                    { label: LocaleService.t("popover.battery.health", "Health"), value: Math.round(BatteryService.health * 100) + "%" }
                ]

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: modelData.label
                        font.pixelSize: AppearanceService.fontSize.small
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    StyledText {
                        text: modelData.value
                        font.family: AppearanceService.fontFamilyMono
                        font.pixelSize: AppearanceService.fontSize.small
                        color: AppearanceService.colOnSurface
                    }
                }
            }


        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [
                { key: "power-saver", label: LocaleService.t("popover.battery.saver", "Saver"),   icon: "eco" },
                { key: "balanced",    label: LocaleService.t("popover.battery.balanced", "Balanced"), icon: "balance" },
                { key: "performance", label: LocaleService.t("popover.battery.speed", "Speed"),    icon: "bolt" }
            ]

            Rectangle {
                required property var modelData
                readonly property bool isCurrent: PowerProfileService.currentProfile === modelData.key

                Layout.fillWidth: true
                implicitHeight: 32
                radius: 9
                color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.20)
                     : profileHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                     : "transparent"
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.7)
                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 0

                    MaterialSymbol {
                        Layout.alignment: Qt.AlignHCenter
                        iconSize: 13
                        text: modelData.icon
                        color: parent.parent.isCurrent ? AppearanceService.colPrimary
                                                       : AppearanceService.colOnSurfaceVariant
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.label
                        font.pixelSize: AppearanceService.fontSize.tiny
                        color: parent.parent.isCurrent ? AppearanceService.colPrimary
                                                       : AppearanceService.colOnSurfaceVariant
                    }
                }

                HoverHandler { id: profileHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: PowerProfileService.setProfile(modelData.key) }
            }
        }
    }
}
