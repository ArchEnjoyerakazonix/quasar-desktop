import QtQuick
import QtQuick.Effects

// One window, in all three styles.
//
// When there is no thumbnail -- synthetic previews, a window that has not
// rendered yet, thumbnails switched off -- it draws a plausible fake window
// instead of an empty box, so the layout always reads correctly.
Item {
    id: card

    property var config: null
    property string appId: ""
    property string title: ""
    property string thumbnail: ""
    property bool minimized: false
    property bool selected: false
    // Styles that print the title themselves -- the Windows-style header
    // row above the thumbnail -- turn the built-in strip off here without
    // touching the global "show titles" setting.
    property bool showTitle: config ? config.showTitles : true

    readonly property color accent: config ? config.accent : "#7CD9A2"
    readonly property int radius: config ? config.radius : 10
    readonly property string selectionMode: config ? config.selection : "outline"

    // Deterministic tint per app: the same app is the same colour every time,
    // which is what makes a fake window feel like a window.
    readonly property color placeholderTint: {
        let hash = 0
        for (let i = 0; i < appId.length; ++i)
            hash = (hash * 31 + appId.charCodeAt(i)) % 360
        return Qt.hsla(hash / 360, 0.35, 0.42, 1.0)
    }

    Rectangle {
        id: body

        anchors.fill: parent
        radius: card.radius
        color: config ? Qt.darker(config.surfaceColor || "#101413", 1.25) : "#0C100F"
        border.width: card.selected && card.selectionMode === "outline" ? 2 : 1
        border.color: card.selected ? card.accent : Qt.rgba(1, 1, 1, 0.10)
        opacity: card.minimized && !card.selected ? 0.55 : 1.0
        clip: true

        Behavior on border.color {
            ColorAnimation { duration: config ? config.durShort : 120 }
        }

        // ---- fake window ------------------------------------------------
        Column {
            anchors.fill: parent
            visible: card.thumbnail.length === 0
            spacing: 0

            Rectangle {
                width: parent.width
                height: Math.max(14, parent.height * 0.13)
                color: card.placeholderTint

                Row {
                    anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                    spacing: 4

                    Repeater {
                        model: 3
                        Rectangle {
                            width: 5; height: 5; radius: 2.5
                            color: Qt.rgba(1, 1, 1, 0.55)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: parent.height - Math.max(14, parent.height * 0.13)
                color: Qt.darker(card.placeholderTint, 2.6)

                Column {
                    anchors {
                        left: parent.left; right: parent.right; top: parent.top
                        margins: 10
                    }
                    spacing: 6

                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            width: parent.width * (index === 3 ? 0.45 : (index === 0 ? 0.7 : 0.9))
                            height: 5
                            radius: 2.5
                            color: Qt.rgba(1, 1, 1, 0.13)
                        }
                    }
                }
            }
        }

        // ---- real thumbnail ----------------------------------------------
        Image {
            anchors.fill: parent
            source: card.thumbnail
            visible: card.thumbnail.length > 0
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
        }

        // Selection fill sits above the content but below the title.
        Rectangle {
            anchors.fill: parent
            visible: card.selected && card.selectionMode === "fill"
            color: card.accent
            opacity: 0.18
        }

        // ---- title strip ---------------------------------------------------
        Rectangle {
            visible: card.showTitle
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 24
            color: Qt.rgba(0, 0, 0, 0.62)

            Row {
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                spacing: 6

                Rectangle {
                    visible: config ? config.showAppIcons : true
                    width: 10; height: 10; radius: 5
                    color: card.placeholderTint
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    width: parent.width - (config && config.showAppIcons ? 22 : 6)
                    text: card.title
                    color: "white"
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Minimized marker: dimming alone is too subtle at small sizes.
        Rectangle {
            visible: card.minimized
            anchors { top: parent.top; right: parent.right; margins: 6 }
            width: 16; height: 16; radius: 8
            color: Qt.rgba(0, 0, 0, 0.55)

            Text {
                anchors.centerIn: parent
                text: "\u2013"
                color: "white"
                font.pixelSize: 11
            }
        }
    }

    // "lift" selection: a drop shadow instead of a border, for styles where an
    // outline would fight with the 3D geometry.
    MultiEffect {
        source: body
        anchors.fill: body
        visible: card.selected && card.selectionMode === "lift"
        shadowEnabled: true
        shadowColor: card.accent
        shadowBlur: 0.9
        shadowVerticalOffset: 6
    }
}
