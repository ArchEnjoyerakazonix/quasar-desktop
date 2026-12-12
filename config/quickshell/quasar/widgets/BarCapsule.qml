pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * BarCapsule.qml — Quasar Island Status Bar Capsule Container
 *
 * Provides:
 * - Rounded capsule background using Material Design 3 tokens
 * - Hardware-accelerated drop shadow via StyledShadow
 * - Automatic horizontal Row container with M3 token spacing for children
 */
Item {
    id: root

    property int radius: AppearanceService.rounding.full
    property color color: AppearanceService.colSurfaceContainer
    property int borderWidth: 1
    property color borderColor: AppearanceService.colOutlineVariant

    default property alias content: contentRow.data

    implicitHeight: Math.max(32, contentRow.implicitHeight + (AppearanceService.spacing.tight * 2))
    implicitWidth: contentRow.implicitWidth + (AppearanceService.spacing.loose * 2)

    StyledShadow {
        target: surface
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: root.radius
        color: root.color
        border.width: root.borderWidth
        border.color: root.borderColor

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: AppearanceService.spacing.normal
        }
    }
}
