pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

// "SUPER+ALT+Space" → three consistent key caps in JetBrains Mono.
RowLayout {
    id: root

    property string sequence: ""
    property color chipColor: Qt.rgba(1, 1, 1, 0.07)
    property color textColor: Qt.rgba(1, 1, 1, 0.75)

    readonly property var keys: root.sequence.length > 0
        ? root.sequence.split("+").map(k => k.trim()).filter(k => k.length > 0)
        : []

    visible: root.keys.length > 0
    spacing: 3

    Repeater {
        model: root.keys

        delegate: Rectangle {
            id: chip
            required property string modelData

            implicitHeight: Math.max(18, AppearanceService.popup.badgeHeight)
            implicitWidth: keyLabel.implicitWidth + 10
            radius: 5
            antialiasing: true
            color: root.chipColor
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)

            // Top keycap specular highlight
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 1
                height: 1
                radius: parent.radius
                color: Qt.rgba(1, 1, 1, 0.22)
            }

            StyledText {
                id: keyLabel
                anchors.centerIn: parent
                text: chip.modelData.toUpperCase()
                font.family: AppearanceService.fontFamilyMono
                font.pixelSize: AppearanceService.fontSize.tiny
                font.weight: Font.DemiBold
                font.letterSpacing: 0.4
                color: root.textColor
            }
        }
    }
}
