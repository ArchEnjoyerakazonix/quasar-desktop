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
    property string description: ""
    property color accent: "#7CD9A2"
    property color surfaceColor: "#101413"
    property bool isDark: true
    property bool isBuiltin: false
    property bool isCurrent: false

    readonly property bool isGlassPreset: card.themeId === "liquid-glass"

    signal clicked()
    signal exportRequested()
    signal deleteRequested()

    Rectangle {
        id: body

        anchors.fill: parent
        anchors.margins: 6
        radius: card.isGlassPreset || Theme.isLiquidGlass ? 18 : Theme.radiusCard
        color: Theme.isLiquidGlass ? Qt.rgba(1, 1, 1, 0.08) : Theme.surfaceContainerHigh
        border.width: card.isCurrent ? 2 : 1
        border.color: card.isCurrent
            ? Theme.primary
            : (card.isGlassPreset ? Qt.rgba(1, 1, 1, 0.30) : Theme.outlineVariant)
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
                height: parent.height - 54
                color: card.surfaceColor
                clip: true

                // Rich optical gradient wallpaper for Liquid Glass preview
                Rectangle {
                    anchors.fill: parent
                    visible: card.isGlassPreset
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#0B1E3B" }
                        GradientStop { position: 0.55; color: "#153D6E" }
                        GradientStop { position: 1.0; color: "#0A1B30" }
                    }
                }

                // Soft luminous glow orbs behind the glass preview window
                Rectangle {
                    visible: card.isGlassPreset
                    width: 110
                    height: 110
                    radius: 55
                    x: -14
                    y: -18
                    color: Qt.rgba(0.24, 0.72, 1.0, 0.38)
                }
                Rectangle {
                    visible: card.isGlassPreset
                    width: 120
                    height: 120
                    radius: 60
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -22
                    anchors.bottomMargin: -28
                    color: Qt.rgba(0.45, 0.36, 1.0, 0.34)
                }

                // Miniature floating window
                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        bottom: parent.bottom
                        leftMargin: 16
                        rightMargin: 16
                        topMargin: 14
                        bottomMargin: card.isGlassPreset ? 28 : 14
                    }
                    radius: card.isGlassPreset ? 12 : 6
                    color: card.isGlassPreset
                        ? Qt.rgba(1, 1, 1, 0.16)
                        : (card.isDark ? Qt.lighter(card.surfaceColor, 1.6)
                                       : Qt.darker(card.surfaceColor, 1.06))
                    border.width: card.isGlassPreset ? 1 : 2
                    border.color: card.isGlassPreset ? Qt.rgba(1, 1, 1, 0.48) : card.accent
                    clip: true

                    // Top specular sheen on the glass window
                    Rectangle {
                        visible: card.isGlassPreset
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height * 0.48
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.24) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    // Crisp 1px top highlight line
                    Rectangle {
                        visible: card.isGlassPreset
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 1
                        height: 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0.72) }
                            GradientStop { position: 0.7; color: Qt.rgba(1, 1, 1, 0.40) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Column {
                        anchors { fill: parent; margins: 9 }
                        spacing: 5

                        Rectangle {
                            width: parent.width * 0.52
                            height: 6
                            radius: 3
                            color: card.isGlassPreset ? "#A9E4FF" : card.accent
                        }

                        Repeater {
                            model: 2
                            Rectangle {
                                required property int index
                                width: parent.width * (index === 0 ? 0.84 : 0.58)
                                height: 4
                                radius: 2
                                color: card.isGlassPreset
                                    ? Qt.rgba(1, 1, 1, 0.42)
                                    : (card.isDark ? Qt.rgba(1, 1, 1, 0.22)
                                                   : Qt.rgba(0, 0, 0, 0.18))
                            }
                        }
                    }
                }

                // Miniature floating frosted dock pill for Liquid Glass
                Rectangle {
                    visible: card.isGlassPreset
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    width: 82
                    height: 14
                    radius: 7
                    color: Qt.rgba(1, 1, 1, 0.18)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.46)

                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Repeater {
                            model: 5
                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                color: Qt.rgba(1, 1, 1, 0.78)
                            }
                        }
                    }
                }
            }

            // ---- label row ------------------------------------------------
            Item {
                width: parent.width
                height: 54

                Column {
                    anchors {
                        left: parent.left; leftMargin: 12
                        right: appliedPill.visible ? appliedPill.left : parent.right
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 2

                    Text {
                        width: parent.width
                        text: card.name
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsBody
                        font.family: Theme.fontFamily
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: card.description.length > 0
                            ? card.description
                            : (card.isBuiltin ? qsTr("Built-in") : card.author)
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        visible: text.length > 0
                    }
                }

                Rectangle {
                    id: appliedPill
                    visible: card.isCurrent
                    anchors {
                        right: parent.right; rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    width: appliedLabel.width + 16
                    height: 22
                    radius: 11
                    color: Theme.isLiquidGlass ? Qt.rgba(0.39, 0.82, 1.0, 0.22) : Theme.primaryContainer
                    border.width: Theme.isLiquidGlass ? 1 : 0
                    border.color: Qt.rgba(0.72, 0.90, 1.0, 0.50)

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
