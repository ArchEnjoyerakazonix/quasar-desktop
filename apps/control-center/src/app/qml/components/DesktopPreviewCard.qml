import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

Rectangle {
    id: root

    property string wallpaperPath: ""
    property color accentColor: Theme.primary
    property int cornerRadius: 10
    property string panelPosition: "top"
    property bool showLiveTime: true

    Layout.fillWidth: true
    implicitHeight: 200
    radius: Theme.radiusCard
    color: Theme.surfaceContainer
    clip: true

    // Background wallpaper / gradient
    Rectangle {
        id: bg
        anchors.fill: parent
        anchors.margins: 6
        radius: Theme.radiusCard - 2
        clip: true
        color: Theme.surfaceContainerLow

        Image {
            id: wpImg
            anchors.fill: parent
            source: root.wallpaperPath !== "" ? ("file://" + root.wallpaperPath) : ""
            fillMode: Image.PreserveAspectCrop
            visible: status === Image.Ready
            asynchronous: true
        }

        // Gradient fallback if no image
        Rectangle {
            anchors.fill: parent
            visible: !wpImg.visible
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.dark ? "#0f172a" : "#e2e8f0" }
                GradientStop { position: 0.5; color: Theme.dark ? "#1e293b" : "#cbd5e1" }
                GradientStop { position: 1.0; color: Theme.dark ? "#090d16" : "#94a3b8" }
            }
        }

        // Mini Top Bar
        Rectangle {
            id: miniBar
            anchors.top: root.panelPosition === "top" ? parent.top : undefined
            anchors.bottom: root.panelPosition === "bottom" ? parent.bottom : undefined
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 6
            height: 22
            radius: 6
            color: Theme.dark ? Qt.rgba(0.08, 0.1, 0.09, 0.8) : Qt.rgba(0.95, 0.97, 0.95, 0.85)
            border.width: 1
            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6

                // Workspaces dots
                Row {
                    spacing: 3
                    Layout.alignment: Qt.AlignVCenter
                    Rectangle { width: 12; height: 6; radius: 3; color: Theme.primary }
                    Rectangle { width: 6; height: 6; radius: 3; color: Theme.dark ? "#55625A" : "#B4BEB8" }
                    Rectangle { width: 6; height: 6; radius: 3; color: Theme.dark ? "#55625A" : "#B4BEB8" }
                }

                Item { Layout.fillWidth: true }

                // Mini clock
                Text {
                    text: root.showLiveTime ? Qt.formatDateTime(new Date(), "hh:mm") : "19:00"
                    color: Theme.onSurfaceColor
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    Layout.alignment: Qt.AlignVCenter
                }

                Item { Layout.fillWidth: true }

                // Status icons
                Row {
                    spacing: 4
                    Layout.alignment: Qt.AlignVCenter
                    GfIcon { name: "wifi"; size: 10; color: Theme.onSurfaceColor }
                    GfIcon { name: "sound"; size: 10; color: Theme.onSurfaceColor }
                    GfIcon { name: "power"; size: 10; color: Theme.onSurfaceColor }
                }
            }
        }

        // Mini Windows
        Row {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.panelPosition === "top" ? 8 : -8
            spacing: 12

            // Active Window
            Rectangle {
                width: 150
                height: 95
                radius: root.cornerRadius
                color: Theme.dark ? Qt.rgba(0.1, 0.14, 0.12, 0.88) : Qt.rgba(1, 1, 1, 0.92)
                border.width: 2
                border.color: root.accentColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Rectangle { width: 6; height: 6; radius: 3; color: "#FF5F56" }
                        Rectangle { width: 6; height: 6; radius: 3; color: "#FFBD2E" }
                        Rectangle { width: 6; height: 6; radius: 3; color: "#27C93F" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Active App"
                            color: Theme.onSurfaceColor
                            font.pixelSize: 8
                            font.weight: Font.DemiBold
                        }
                        Item { Layout.fillWidth: true }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 4
                        color: Theme.dark ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(0, 0, 0, 0.04)

                        Column {
                            anchors.centerIn: parent
                            spacing: 3
                            Rectangle { width: 60; height: 4; radius: 2; color: Theme.primary }
                            Rectangle { width: 85; height: 3; radius: 1.5; color: Theme.onSurfaceVariantColor; opacity: 0.5 }
                            Rectangle { width: 70; height: 3; radius: 1.5; color: Theme.onSurfaceVariantColor; opacity: 0.3 }
                        }
                    }
                }
            }

            // Inactive Window
            Rectangle {
                width: 130
                height: 85
                radius: root.cornerRadius
                color: Theme.dark ? Qt.rgba(0.08, 0.1, 0.09, 0.75) : Qt.rgba(0.95, 0.95, 0.95, 0.85)
                border.width: 1
                border.color: Theme.dark ? "#39423D" : "#D0D8D2"
                opacity: 0.85

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Rectangle { width: 5; height: 5; radius: 2.5; color: "#777" }
                        Rectangle { width: 5; height: 5; radius: 2.5; color: "#777" }
                        Rectangle { width: 5; height: 5; radius: 2.5; color: "#777" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Terminal"
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 8
                        }
                        Item { Layout.fillWidth: true }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 4
                        color: Theme.dark ? Qt.rgba(0, 0, 0, 0.4) : Qt.rgba(0, 0, 0, 0.05)
                        Text {
                            anchors.centerIn: parent
                            text: "quasar $"
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 8
                            font.family: "Monospace"
                        }
                    }
                }
            }
        }
    }
}
