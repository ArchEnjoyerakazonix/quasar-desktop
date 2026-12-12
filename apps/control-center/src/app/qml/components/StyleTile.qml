import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

AbstractButton {
    id: tile

    property bool selected: false
    property string label: ""
    property string caption: ""
    default property alias preview: previewHost.data

    implicitWidth: 210
    implicitHeight: 172
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    Keys.onReturnPressed: event => {
        tile.clicked()
        event.accepted = true
    }
    Keys.onEnterPressed: event => {
        tile.clicked()
        event.accepted = true
    }
    Keys.onSpacePressed: event => {
        tile.clicked()
        event.accepted = true
    }

    background: Rectangle {
        radius: Theme.radiusCard
        color: tile.hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainer
        border.width: tile.selected ? 2 : 1
        border.color: tile.selected ? Theme.primary : Theme.outlineVariant
        Behavior on color { ColorAnimation { duration: Theme.durShort } }
        Behavior on border.color { ColorAnimation { duration: Theme.durShort } }
    }

    contentItem: Column {
        spacing: 8
        padding: 10

        Rectangle {
            id: previewHost
            width: tile.width - 20
            height: 96
            radius: 6
            color: Theme.surface
            clip: true
        }

        Text {
            text: tile.label
            color: Theme.onSurfaceColor
            font.pixelSize: Theme.fsBody
            font.weight: tile.selected ? Font.DemiBold : Font.Normal
        }
        Text {
            text: tile.caption
            color: Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsCaption
            width: tile.width - 20
            elide: Text.ElideRight
        }
    }

    scale: pressed ? 0.985 : 1.0
    Behavior on scale { NumberAnimation { duration: Theme.durShort } }
}
