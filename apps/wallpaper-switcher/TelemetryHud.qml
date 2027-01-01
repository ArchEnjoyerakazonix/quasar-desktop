import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: hud
    anchors.fill: parent

    property var activeItem: null
    property var focusedItem: null
    property int totalCount: 0

    // Top-Left System Header
    Column {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 28
        spacing: 4

        Text {
            text: "QuickSwitcher Linux [OS.VERSION 4.1]"
            font.family: "monospace"
            font.pixelSize: 13
            font.bold: true
            color: "#00f0ff"
        }

        Text {
            text: "GRAPH: CONSTELLATION MESH // TOTAL STARS: " + hud.totalCount
            font.family: "monospace"
            font.pixelSize: 10
            color: "#6c7a9c"
        }
    }

    // Top-Right Focused Wallpaper Telemetry
    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 28
        width: 320
        height: telemetryCol.height + 28
        color: "#080c1ad0"
        border.color: "#00f0ff40"
        border.width: 1
        radius: 6

        Column {
            id: telemetryCol
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 6

            Text {
                text: "[ACTIVE: " + (hud.focusedItem ? hud.focusedItem.name.toUpperCase() : "CELESTIAL VORTEX") + "]"
                font.family: "monospace"
                font.pixelSize: 12
                font.bold: true
                color: "#00f0ff"
                elide: Text.ElideRight
                width: parent.width
            }

            Rectangle {
                width: parent.width
                height: 1
                color: "#00f0ff30"
            }

            Text {
                text: "| HASH: 0x" + (hud.focusedItem ? hud.focusedItem.id : "88f_NEBULA")
                font.family: "monospace"
                font.pixelSize: 10
                color: "#88a0c0"
            }

            Text {
                text: "| SIZE: " + (hud.focusedItem ? hud.focusedItem.size : "34.8 MB") + " // TYPE: " + (hud.focusedItem && hud.focusedItem.isVideo ? "VIDEO (MPV)" : "STATIC IMAGE")
                font.family: "monospace"
                font.pixelSize: 10
                color: "#88a0c0"
            }

            Text {
                text: "| CLUSTER: " + (hud.focusedItem ? hud.focusedItem.cluster : "SAGITTARIUS ARM")
                font.family: "monospace"
                font.pixelSize: 10
                color: "#88a0c0"
            }

            Text {
                text: "| PALETTE: " + (hud.focusedItem ? hud.focusedItem.color : "#00F0FF")
                font.family: "monospace"
                font.pixelSize: 10
                color: (hud.focusedItem && hud.focusedItem.color) ? hud.focusedItem.color : "#00f0ff"
            }
        }
    }

    // Bottom Navigation Bar
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 24
        height: 36
        width: footerRow.width + 40
        radius: 18
        color: "#060914d0"
        border.color: "#00f0ff30"
        border.width: 1

        Row {
            id: footerRow
            anchors.centerIn: parent
            spacing: 20

            Text {
                text: "[H/L / ARROWS] TRAVERSE"
                font.family: "monospace"
                font.pixelSize: 10
                font.bold: true
                color: "#6c7a9c"
            }
            Text {
                text: "•"
                font.family: "monospace"
                font.pixelSize: 10
                color: "#00f0ff"
            }
            Text {
                text: "[ENTER] ENGAGE WALLPAPER"
                font.family: "monospace"
                font.pixelSize: 10
                font.bold: true
                color: "#00f0ff"
            }
            Text {
                text: "•"
                font.family: "monospace"
                font.pixelSize: 10
                color: "#00f0ff"
            }
            Text {
                text: "[ESC] DISMISS"
                font.family: "monospace"
                font.pixelSize: 10
                font.bold: true
                color: "#6c7a9c"
            }
        }
    }
}
