import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

// One wallpaper in the gallery.
//
// Placeholder first, thumbnail fades in when the shared cache produces it.
// Nothing here ever blocks on a decode, so scrolling stays smooth even the
// first time a folder is opened.
Item {
    id: tile

    property string thumbUrl: ""
    property string displayName: ""
    property string resolution: ""
    property bool isCurrent: false

    signal clicked()
    signal previewRequested()

    Rectangle {
        id: body

        anchors.fill: parent
        anchors.margins: 4
        radius: Theme.radiusCard
        color: Theme.surfaceContainerHigh
        border.width: tile.isCurrent ? 2 : 1
        border.color: tile.isCurrent ? Theme.primary : Theme.outlineVariant
        clip: true

        scale: hover.hovered && !Theme.reduceMotion ? 1.02 : 1.0
        Behavior on scale {
            NumberAnimation { duration: Theme.durShort; easing.type: Easing.OutCubic }
        }

        // Placeholder: visible until the thumbnail is ready.
        Rectangle {
            anchors.fill: parent
            color: Theme.surfaceContainer
            visible: thumbnail.status !== Image.Ready

            Text {
                anchors.centerIn: parent
                text: "\u25a6"
                color: Theme.outline
                font.pixelSize: 24
            }
        }

        Image {
            id: thumbnail
            anchors.fill: parent
            source: tile.thumbUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            opacity: status === Image.Ready ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: Theme.durMedium }
            }
        }

        // Hover scrim with its own tap target, so Preview does not also apply.
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 26
            color: Qt.rgba(0, 0, 0, 0.6)
            opacity: hover.hovered ? 1.0 : 0.0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.durShort }
            }

            Text {
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                width: parent.width - 70
                text: tile.displayName
                color: "white"
                font.pixelSize: Theme.fsCaption
                font.family: Theme.fontFamily
                elide: Text.ElideRight
            }

            Text {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: qsTr("Preview")
                color: Theme.primary
                font.pixelSize: Theme.fsCaption
                font.family: Theme.fontFamily

                TapHandler {
                    onTapped: tile.previewRequested()
                }
            }
        }

        // Applied marker.
        Rectangle {
            visible: tile.isCurrent
            anchors { top: parent.top; right: parent.right; margins: 6 }
            width: 22; height: 22; radius: 11
            color: Theme.primary

            Text {
                anchors.centerIn: parent
                text: "\u2713"
                color: Theme.onPrimaryColor
                font.pixelSize: 13
                font.bold: true
            }
        }

        HoverHandler { id: hover }

        TapHandler {
            onTapped: tile.clicked()
        }
    }

    ToolTip.visible: hover.hovered && tile.resolution.length > 0
    ToolTip.delay: 600
    ToolTip.text: tile.displayName + "  \u2014  " + tile.resolution
}
