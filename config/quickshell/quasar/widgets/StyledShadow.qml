pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

/**
 * StyledShadow.qml — Quasar Hardware-Accelerated Drop Shadow
 *
 * Provides configurable parameters with Material Design 3 token defaults.
 */
MultiEffect {
    id: root

    required property Item target

    property alias blur: root.shadowBlur
    property alias verticalOffset: root.shadowVerticalOffset
    property alias horizontalOffset: root.shadowHorizontalOffset
    property alias color: root.shadowColor
    property alias shadowOpacity: root.shadowOpacity

    anchors.fill: target
    source: target
    shadowEnabled: true
    shadowBlur: 0.5
    shadowColor: "#000000"
    shadowOpacity: 0.45
    shadowVerticalOffset: 6
    shadowHorizontalOffset: 0
    z: -1
}


