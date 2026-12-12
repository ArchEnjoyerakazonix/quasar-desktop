import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

// A theme, drawn as a tiny desktop.
//
// Swatch rows tell you a theme has a green accent; a miniature window tells you
// what the accent, the surface, the corner radius and the borders look like
// together, which is the thing you are actually choosing.
Item {
    id: card

    property string themeId: ""
    property string name: ""
    property string author: ""
    property color accent: "#7CD9A2"
    property color surfaceColor: "#101413"
    property bool isDark: true
    property bool isBuiltin: false
    property bool isCurrent: false

    signal clicked()
    signal exportRequested()
    signal deleteRequested()

    Rectangle {
        id: body

        anchors.fill: parent
        anchors.margins: 5
        radius: Theme.radiusCard
        color: Theme.surfaceContainerHigh
        border.width: card.isCurrent ? 2 : 1
        border.color: card.isCurrent ? Theme.primary : Theme.outlineVariant
        clip: true

        scale: hover.hovered && !Theme.reduceMotion ? 1.02 : 1.0
        Behavior on scale {
            NumberAnimation { duration: Theme.durShort; easing.type: Easing.OutCubic }
        }

        Column {
            anchors.fill: parent
            spacing: 0

            // ---- miniature desktop ---------------------------------------
            Rectangle {
                width: parent.width
                height: parent.height - 42
                color: card.surfaceColor

                Rectangle {
                    anchors {
                        fill: parent
                        margins: 14
                    }
                    radius: 6
                    color: card.isDark ? Qt.lighter(card.surfaceColor, 1.6)
                                       : Qt.darker(card.surfaceColor, 1.06)
                    border.width: 2
                    border.color: card.accent

                    Column {
                        anchors { fill: parent; margins: 8 }
                        spacing: 5

                        Rectangle {
                            width: parent.width * 0.55
                            height: 6
                            radius: 3
                            color: card.accent
                        }

                        Repeater {
                            model: 2
                            Rectangle {
                                required property int index
                                width: parent.width * (index === 0 ? 0.85 : 0.6)
                                height: 4
                                radius: 2
                                color: card.isDark ? Qt.rgba(1, 1, 1, 0.22)
                                                   : Qt.rgba(0, 0, 0, 0.18)
                            }
                        }
                    }
                }
            }

            // ---- label row ------------------------------------------------
            Item {
                width: parent.width
                height: 42

                Column {
                    anchors {
                        left: parent.left; leftMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 1

                    Text {
                        text: card.name
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsBody
                        font.family: Theme.fontFamily
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: card.isBuiltin ? qsTr("Built-in") : card.author
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                        font.family: Theme.fontFamily
                        visible: text.length > 0
                    }
                }

                Rectangle {
                    visible: card.isCurrent
                    anchors {
                        right: parent.right; rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    width: appliedLabel.width + 16
                    height: 20
                    radius: 10
                    color: Theme.primaryContainer

                    Text {
                        id: appliedLabel
                        anchors.centerIn: parent
                        text: qsTr("Applied")
                        color: Theme.primary
                        font.pixelSize: 10
                        font.family: Theme.fontFamily
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        HoverHandler { id: hover }

        TapHandler {
            onTapped: card.clicked()
        }

        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: contextMenu.popup()
        }
    }

    Menu {
        id: contextMenu

        MenuItem {
            text: qsTr("Export\u2026")
            onTriggered: card.exportRequested()
        }

        MenuItem {
            text: qsTr("Delete")
            // Built-ins must always exist, so this is disabled rather than
            // hidden -- the reason stays visible.
            enabled: !card.isBuiltin
            onTriggered: card.deleteRequested()
        }
    }
}
