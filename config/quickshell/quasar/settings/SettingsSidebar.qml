pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../widgets"

/**
 * SettingsSidebar.qml — Aurora Glass Navigation Rail for Settings Hub.
 * Frameless selected state (tinted fill only), Material Symbols icons.
 */
Rectangle {
    id: root

    property string activeTab: "displays"
    signal tabSelected(string tabId)

    color: AppearanceService.colSurfaceContainerLow
    border.width: 0
    radius: 12

    implicitWidth: 220
    implicitHeight: 560

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        // Title Header
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 10
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: 8
                color: Qt.alpha(AppearanceService.colPrimary, 0.16)

                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    source: Qt.resolvedUrl("../assets/quasar.svg")
                    sourceSize: Qt.size(36, 36)
                    fillMode: Image.PreserveAspectFit
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    text: LocaleService.t("settings.title_short", "Settings")
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurface
                }

                Text {
                    text: "Quasar"
                    font.pixelSize: 10
                    color: AppearanceService.colOnSurfaceVariant
                }
            }
        }

        // Navigation Items Repeater
        Repeater {
            model: [
                { id: "displays", name: "Displays", icon: "monitor" },
                { id: "appearance", name: "Appearance", icon: "palette" },
                { id: "keybinds", name: "Shortcuts", icon: "keyboard" },
                { id: "audio", name: "Audio & Sound", icon: "volume_up" },
                { id: "connectivity", name: "Network & Bluetooth", icon: "wifi" },
                { id: "autostart", name: "Autostart Apps", icon: "rocket_launch" },
                { id: "hermes", name: "AI Assistant", icon: "auto_awesome" }
            ]

            delegate: Rectangle {
                id: navItem
                required property var modelData

                readonly property bool isSelected: root.activeTab === modelData.id

                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 10

                // Frameless selection: tinted fill only, no accent border
                color: {
                    if (isSelected) return AppearanceService.colPrimaryContainer;
                    if (navMouseArea.containsMouse) return Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.7);
                    return "transparent";
                }

                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    MaterialSymbol {
                        text: navItem.modelData.icon
                        iconSize: 16
                        color: navItem.isSelected ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: LocaleService.t("settings." + navItem.modelData.id, navItem.modelData.name)
                        font.pixelSize: 12
                        font.weight: navItem.isSelected ? Font.DemiBold : Font.Medium
                        color: navItem.isSelected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: navMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.tabSelected(navItem.modelData.id);
                    }
                }
            }
        }

        Item { Layout.fillHeight: true } // Spacer

        // Bottom Shell Status Indicator
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: 8
            color: Qt.alpha(AppearanceService.colSurfaceContainer, 0.7)

            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    color: AppearanceService.colPrimary
                }

                Text {
                    text: "Shell Ready"
                    font.pixelSize: 10
                    color: AppearanceService.colOnSurfaceVariant
                }
            }
        }
    }
}
