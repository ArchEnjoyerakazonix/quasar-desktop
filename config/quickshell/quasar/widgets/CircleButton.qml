pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * CircleButton.qml — a small round icon button for popover chrome.
 *
 * Nothing at rest, a fill under the pointer, the same as everything else in
 * this shell that can be clicked.
 */
Rectangle {
    id: root

    property string symbol: ""
    property bool active: false
    signal activated()

    implicitWidth: 24
    implicitHeight: 24
    radius: height / 2

    color: root.active ? Qt.alpha(AppearanceService.colPrimary, 0.22)
         : hover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
         : "transparent"

    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

    scale: tap.pressed ? 0.92 : 1.0
    Behavior on scale {
        NumberAnimation {
            duration: AppearanceService.anim.fast
            easing.type: Easing.Bezier
            easing.bezierCurve: AppearanceService.anim.springCurve
        }
    }

    MaterialSymbol {
        anchors.centerIn: parent
        iconSize: 15
        text: root.symbol
        color: root.active ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        onTapped: root.activated()
    }
}
