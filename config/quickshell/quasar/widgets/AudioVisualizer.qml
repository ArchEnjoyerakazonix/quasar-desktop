pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * AudioVisualizer.qml — Reactive Live Audio Equalizer Indicator
 *
 * Driven by real audio spectrum from CavaService.
 * When audio is playing and audible, bars react to real frequency bands.
 * When audio is paused, silent, or inactive, bars cleanly collapse to minHeight.
 */
Item {
    id: root

    property bool active: false
    property color barColor: AppearanceService.colPrimary
    property real barWidth: 3
    property real maxHeight: 15
    property real minHeight: 3
    property real barSpacing: 2.5

    implicitWidth: 4 * root.barWidth + 3 * root.barSpacing
    implicitHeight: root.maxHeight

    readonly property bool isLive: root.active && root.visible && CavaService.hasAudio

    // Sample 4 distinct frequency bands: Bass (1), Low-Mid (4), High-Mid (8), Treble (13)
    readonly property real h1: isLive && CavaService.values && CavaService.values.length > 1
        ? Math.max(root.minHeight, Math.min(root.maxHeight, root.minHeight + (CavaService.values[1] || 0) / 100.0 * (root.maxHeight - root.minHeight)))
        : root.minHeight
    readonly property real h2: isLive && CavaService.values && CavaService.values.length > 4
        ? Math.max(root.minHeight, Math.min(root.maxHeight, root.minHeight + (CavaService.values[4] || 0) / 100.0 * (root.maxHeight - root.minHeight)))
        : root.minHeight
    readonly property real h3: isLive && CavaService.values && CavaService.values.length > 8
        ? Math.max(root.minHeight, Math.min(root.maxHeight, root.minHeight + (CavaService.values[8] || 0) / 100.0 * (root.maxHeight - root.minHeight)))
        : root.minHeight
    readonly property real h4: isLive && CavaService.values && CavaService.values.length > 13
        ? Math.max(root.minHeight, Math.min(root.maxHeight, root.minHeight + (CavaService.values[13] || 0) / 100.0 * (root.maxHeight - root.minHeight)))
        : root.minHeight

    Row {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: root.barSpacing

        // Bar 1
        Rectangle {
            id: b1
            width: root.barWidth
            height: root.h1
            radius: root.barWidth / 2
            color: root.barColor
            anchors.bottom: parent.bottom

            Behavior on height {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }
        }

        // Bar 2
        Rectangle {
            id: b2
            width: root.barWidth
            height: root.h2
            radius: root.barWidth / 2
            color: root.barColor
            anchors.bottom: parent.bottom

            Behavior on height {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }
        }

        // Bar 3
        Rectangle {
            id: b3
            width: root.barWidth
            height: root.h3
            radius: root.barWidth / 2
            color: root.barColor
            anchors.bottom: parent.bottom

            Behavior on height {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }
        }

        // Bar 4
        Rectangle {
            id: b4
            width: root.barWidth
            height: root.h4
            radius: root.barWidth / 2
            color: root.barColor
            anchors.bottom: parent.bottom

            Behavior on height {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }
        }
    }
}
