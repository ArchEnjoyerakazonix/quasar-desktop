pragma ComponentBehavior: Bound

// ─────────────────────────────────────────────────────────────────────────────
//  CCSwitch — native macOS toggle (NSSwitch): 38×22 pill, 18px white knob,
//  accent-filled track when on. Controlled component: it never mutates
//  `checked` itself, it only emits toggled(value) so your service stays the
//  single source of truth.
// ─────────────────────────────────────────────────────────────────────────────

import QtQuick
import "../services"

Item {
    id: root

    property bool checked: false
    property bool interactive: true
    signal toggled(bool value)

    implicitWidth: CCTheme.switchWidth
    implicitHeight: CCTheme.switchHeight
    opacity: root.interactive ? 1.0 : 0.45

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        antialiasing: true
        color: root.checked ? CCTheme.accent : CCTheme.switchOff
        border.width: root.checked ? 0 : CCTheme.hairlineWidth
        border.color: CCTheme.hairline

        Behavior on color {
            ColorAnimation { duration: CCTheme.durFast; easing.type: CCTheme.easeStandard }
        }
    }

    // Knob shadow (very subtle, like AppKit)
    Rectangle {
        anchors.fill: knob
        anchors.margins: -1
        anchors.topMargin: 0
        radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.18)
        opacity: 0.6
        z: 0
    }

    Rectangle {
        id: knob
        width: parent.height - 4
        height: width
        radius: width / 2
        y: 2
        x: root.checked ? parent.width - width - 2 : 2
        color: CCTheme.switchKnob
        antialiasing: true
        z: 1

        Behavior on x {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -3
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
