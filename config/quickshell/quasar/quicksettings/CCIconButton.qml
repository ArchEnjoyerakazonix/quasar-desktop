pragma ComponentBehavior: Bound

// ─────────────────────────────────────────────────────────────────────────────
//  CCIconButton — borderless circular glyph button (header actions, media
//  transport). Hover reveals a soft circle, press gives a 0.94 scale tap.
// ─────────────────────────────────────────────────────────────────────────────

import QtQuick
import "../services"

import "../widgets"

Rectangle {
    id: root

    property string glyph: ""
    property int glyphSize: CCTheme.iconMd
    property color glyphColor: CCTheme.textPrimary
    property bool accented: false
    property bool flat: false          // no hover circle
    property int size: 28
    property string tooltip: ""

    signal clicked()

    implicitWidth: root.size
    implicitHeight: root.size
    radius: root.size / 2
    antialiasing: true

    color: root.accented
           ? CCTheme.accent
           : (mouse.containsMouse && !root.flat ? CCTheme.hoverStrong : "transparent")

    border.width: root.accented ? 1 : (mouse.containsMouse && !root.flat ? 1 : 0)
    border.color: root.accented
        ? CCTheme.accentGlow
        : (mouse.containsMouse && !root.flat ? Qt.rgba(1, 1, 1, 0.15) : "transparent")

    scale: mouse.pressed ? 0.90 : (mouse.containsMouse && !root.flat ? 1.06 : 1.0)

    Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
    Behavior on border.color { ColorAnimation { duration: CCTheme.durFast } }
    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

    MaterialSymbol {
        anchors.centerIn: parent
        text: root.glyph
        iconSize: root.glyphSize
        color: root.accented ? CCTheme.onAccent : root.glyphColor
        Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
