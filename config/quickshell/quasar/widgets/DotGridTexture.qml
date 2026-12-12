pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * DotGridTexture.qml — Lightweight Minimalist Dot Grid Background Pattern
 *
 * Pure declarative scene-graph implementation (zero Canvas/QEventLoop overhead).
 */
Item {
    id: root

    property int dotSpacing: 18
    property real dotOpacity: 0.08

    clip: true

    Row {
        anchors.centerIn: parent
        spacing: root.dotSpacing

        Repeater {
            model: Math.max(0, Math.floor(root.width / root.dotSpacing))

            Rectangle {
                width: 1.5
                height: 1.5
                radius: 1
                color: AppearanceService.colOnSurface
                opacity: root.dotOpacity
            }
        }
    }
}
