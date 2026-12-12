import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // =========================================================================
    // 1. Battery Status Hero Card (Compact & Minimalist with Explicit Outlines)
    // =========================================================================
    SettingsGroup {
        title: qsTr("Battery & energy")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 76
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.color: Theme.outlineVariant
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 12
                anchors.bottomMargin: 12
                spacing: 14

                // Compact Battery Icon
                Rectangle {
                    implicitWidth: 42
                    implicitHeight: 42
                    radius: 21
                    color: Theme.surfaceContainerHighest
                    border.color: Theme.outlineVariant
                    border.width: 1

                    GfIcon {
                        anchors.centerIn: parent
                        name: "power"
                        size: 20
                        color: PowerModel.batteryPercentage < 20 ? Theme.error : Theme.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        spacing: 8
                        Text {
                            text: PowerModel.batteryPercentage + "%"
                            color: Theme.onSurfaceColor
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            implicitHeight: 20
                            implicitWidth: badgeTxt.implicitWidth + 10
                            radius: 4
                            color: PowerModel.batteryState === "charging" ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            border.color: PowerModel.batteryState === "charging" ? Theme.primary : Theme.outlineVariant
                            border.width: 1

                            Text {
                                id: badgeTxt
                                anchors.centerIn: parent
                                text: PowerModel.batteryState === "charging" 
                                    ? qsTr("Charging") 
                                    : (PowerModel.batteryState === "full" ? qsTr("Full") : qsTr("On Battery"))
                                color: PowerModel.batteryState === "charging" ? Theme.onPrimaryColor : Theme.onSurfaceVariantColor
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: PowerModel.timeRemaining.length > 0 ? PowerModel.timeRemaining : qsTr("On Battery")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 11
                        }
                    }

                    // Slim Progress bar (4px)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: 2
                        color: Theme.surfaceContainerHighest

                        Rectangle {
                            width: parent.width * Math.min(1.0, Math.max(0.04, PowerModel.batteryPercentage / 100.0))
                            height: parent.height
                            radius: 2
                            color: PowerModel.batteryPercentage < 20 ? Theme.error : Theme.primary
                            Behavior on width { NumberAnimation { duration: 250 } }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. Power Profiles (Compact, White Typography & Explicit Borders)
    // =========================================================================
    SettingsGroup {
        title: qsTr("Power mode")

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: [
                    { id: "power-saver", name: qsTr("Power Saver"), icon: "sparkles", desc: qsTr("Extends battery life") },
                    { id: "balanced", name: qsTr("Balanced"), icon: "sliders", desc: qsTr("Balanced daily performance") },
                    { id: "performance", name: qsTr("Performance"), icon: "power", desc: qsTr("Maximum system speed") }
                ]

                delegate: AbstractButton {
                    Layout.fillWidth: true
                    implicitHeight: 52

                    readonly property bool active: PowerModel.activeProfile === modelData.id
                    onClicked: PowerModel.activeProfile = modelData.id

                    background: Rectangle {
                        radius: Theme.radiusCard
                        color: active ? Theme.primaryContainer : (hovered ? Theme.hoverLayer : Theme.surfaceContainer)
                        border.width: 1
                        border.color: active ? Theme.primary : Theme.outlineVariant
                    }

                    contentItem: ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6
                            GfIcon {
                                name: modelData.icon
                                size: 14
                                color: active ? "#ffffff" : Theme.onSurfaceColor
                            }
                            Text {
                                text: modelData.name
                                color: active ? "#ffffff" : Theme.onSurfaceColor
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            text: modelData.desc
                            color: active ? "#eaeaea" : Theme.onSurfaceVariantColor
                            opacity: active ? 1.0 : 0.8
                            font.pixelSize: 10
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. Screen & Sleep Timers (Live backend synchronization)
    // =========================================================================
    SettingsGroup {
        title: qsTr("Screen & sleep")

        ComboBoxRow {
            symbol: "display"
            heading: qsTr("Turn off screen when inactive")
            subtitle: qsTr("Saves power by blanking displays")
            model: ["2 minutes", "5 minutes (Default)", "10 minutes", "15 minutes", "30 minutes", "Never"]
            currentIndex: PowerModel.screenOffTimeoutIndex
            onActivated: index => PowerModel.screenOffTimeoutIndex = index
        }

        ComboBoxRow {
            symbol: "moon"
            heading: qsTr("Put device to sleep when inactive")
            subtitle: qsTr("Suspends system to low power RAM state")
            model: ["5 minutes", "15 minutes (Default)", "30 minutes", "1 hour", "2 hours", "Never"]
            currentIndex: PowerModel.sleepTimeoutIndex
            onActivated: index => PowerModel.sleepTimeoutIndex = index
        }

        ComboBoxRow {
            symbol: "desktop"
            heading: qsTr("When laptop lid is closed")
            subtitle: qsTr("Action triggered by hardware lid switch")
            model: ["Sleep (Suspend)", "Lock screen", "Turn off screen only", "Do nothing"]
            currentIndex: PowerModel.lidActionIndex
            onActivated: index => PowerModel.lidActionIndex = index
        }
    }

    // =========================================================================
    // 4. Advanced Drill-down Subcategories
    // =========================================================================
    SettingsGroup {
        title: qsTr("Advanced")

        NavRow {
            symbol: "power"
            heading: qsTr("Battery health & diagnostics")
            subtitle: qsTr("Maximum capacity (%1%), %2 cycles recorded, hardware limits")
                .arg(PowerModel.healthPercentage)
                .arg(PowerModel.cycleCount)
            target: "system/power/battery-health"
            interactive: true
            onClicked: Nav.navigate("system/power/battery-health")
        }

        NavRow {
            symbol: "sparkles"
            heading: qsTr("Recommendations & battery care")
            subtitle: qsTr("Longevity tips, charging habits & FAQ")
            target: "system/power/recommendations"
            interactive: true
            onClicked: Nav.navigate("system/power/recommendations")
        }
    }

    Component.onCompleted: {
        PowerModel.refresh()
    }
}
