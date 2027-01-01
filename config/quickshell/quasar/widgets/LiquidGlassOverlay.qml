pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * LiquidGlassOverlay.qml — Apple Liquid Glass optical refraction & specular sheen overlay.
 *
 * Non-interactive overlay rendered only when AppearanceService.isLiquidGlass is active.
 * Adds a luminous top sheen, 1px horizontal specular highlight rim, subtle bottom bounce,
 * and optional crisp white inner hairline border.
 */
Item {
    id: root

    anchors.fill: parent
    visible: AppearanceService.isLiquidGlass
    enabled: false

    property real radius: 16
    property real topLeftRadius: root.radius
    property real topRightRadius: root.radius
    property real bottomLeftRadius: root.radius
    property real bottomRightRadius: root.radius
    property real sheenOpacity: 0.16
    property bool showBorder: true
    property color rimColor: AppearanceService.glassRim

    // Outer/inner optical glass hairline
    Rectangle {
        anchors.fill: parent
        visible: root.showBorder
        color: "transparent"
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        border.width: 1
        border.color: root.rimColor
    }

    // Luminous top refraction sheen (upper 45% of surface)
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.max(10, Math.round(parent.height * 0.46))
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: 0
        bottomRightRadius: 0
        clip: true

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.sheenOpacity) }
            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, root.sheenOpacity * 0.22) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Crisp 1px top specular highlight edge
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 1
        anchors.leftMargin: Math.max(8, Math.round(Math.max(root.topLeftRadius, 0) * 0.6))
        anchors.rightMargin: Math.max(8, Math.round(Math.max(root.topRightRadius, 0) * 0.6))
        height: 1
        visible: root.width > 24

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.22; color: Qt.rgba(1, 1, 1, 0.52) }
            GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.24) }
            GradientStop { position: 0.78; color: Qt.rgba(1, 1, 1, 0.52) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Subtle bottom luminous bounce rim
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottomMargin: 1
        anchors.leftMargin: Math.max(10, Math.round(Math.max(root.bottomLeftRadius, 0) * 0.65))
        anchors.rightMargin: Math.max(10, Math.round(Math.max(root.bottomRightRadius, 0) * 0.65))
        height: 1
        visible: root.height > 20 && root.width > 30
        color: Qt.rgba(1, 1, 1, 0.12)
    }
}
