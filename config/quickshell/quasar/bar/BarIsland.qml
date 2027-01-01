pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * BarIsland.qml — Aurora Glass floating island container.
 *
 * Single source of "glassness" for the status bar: soft vertical gradient
 * fill, 1px specular highlight inside the top edge, hairline outline, and a
 * gentle brighten while hovered (non-blocking HoverHandler, so nested
 * RippleButton hover states keep working).
 *
 * `dimmed` lowers the fill for secondary islands; `accentTint` mixes a hint
 * of colPrimary into the glass for feature islands.
 */
Rectangle {
    id: root

    property int contentSpacing: 4
    property int contentPaddingH: 8
    property bool dimmed: false
    property bool accentTint: false

    default property alias content: contentRow.data
    readonly property bool hovered: hoverHandler.hovered

    implicitHeight: 26
    implicitWidth: contentRow.implicitWidth + contentPaddingH * 2
    radius: height / 2

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop {
            position: 0.0
            color: root.dimmed
                ? Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.32)
                : Qt.alpha(root.accentTint ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh,
                           root.hovered ? 0.72 : 0.55)
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.normal } }
        }
        GradientStop {
            position: 0.55
            color: root.dimmed
                ? Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.26)
                : Qt.alpha(AppearanceService.colSurfaceContainerLow, root.hovered ? 0.78 : 0.60)
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.normal } }
        }
        GradientStop {
            position: 1.0
            color: root.dimmed
                ? Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.24)
                : Qt.alpha(AppearanceService.colSurfaceContainerLowest, root.hovered ? 0.70 : 0.52)
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.normal } }
        }
    }

    border.width: 1
    border.color: AppearanceService.isLiquidGlass
        ? AppearanceService.glassRim
        : Qt.alpha(AppearanceService.colOutlineVariant, 0.12)

    Rectangle {
        anchors.fill: parent
        visible: AppearanceService.isLiquidGlass
        color: AppearanceService.glassFill
        radius: parent.radius
        z: -1
    }

    LiquidGlassOverlay {
        radius: parent.radius
        sheenOpacity: 0.16
        showBorder: false
        z: -1
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: root.contentSpacing
    }

    HoverHandler { id: hoverHandler }
}
