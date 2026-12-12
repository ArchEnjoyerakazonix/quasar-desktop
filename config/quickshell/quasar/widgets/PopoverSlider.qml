pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * PopoverSlider.qml — a labelled track you can actually aim at.
 *
 * Thick enough to grab, with the value on the right where the eye already is
 * after reading the label. Dragging is continuous; the fill follows the
 * pointer rather than waiting for release, because a control that updates on
 * release feels broken even when it isn't.
 */
ColumnLayout {
    id: root

    property string label: ""
    property string symbol: ""
    property real value: 0
    property real maxValue: 1.0
    property bool muted: false
    signal moved(real value)
    signal symbolActivated()

    spacing: 5

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        CircleButton {
            symbol: root.symbol
            active: root.muted
            onActivated: root.symbolActivated()
        }

        StyledText {
            Layout.fillWidth: true
            text: root.label
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurfaceVariant
        }

        StyledText {
            text: Math.round(root.value * 100) + "%"
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: AppearanceService.fontSize.small
            color: root.muted ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                              : AppearanceService.colOnSurface
        }
    }

    Rectangle {
        id: track
        Layout.fillWidth: true
        implicitHeight: 10
        radius: height / 2
        color: AppearanceService.colSurfaceContainerHighest

        Rectangle {
            width: Math.max(height, track.width * Math.max(0, Math.min(1, root.value / root.maxValue)))
            height: parent.height
            radius: parent.radius
            color: root.muted ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.45)
                              : AppearanceService.colPrimary
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
            Behavior on width {
                enabled: !drag.active
                NumberAnimation { duration: AppearanceService.anim.fast }
            }
        }

        HoverHandler { cursorShape: Qt.PointingHandCursor }

        TapHandler {
            onTapped: (point) => root.moved(Math.max(0, Math.min(root.maxValue, (point.position.x / track.width) * root.maxValue)))
        }

        DragHandler {
            id: drag
            target: null
            xAxis.enabled: true
            yAxis.enabled: false
            onCentroidChanged: {
                if (drag.active)
                    root.moved(Math.max(0, Math.min(root.maxValue, (drag.centroid.position.x / track.width) * root.maxValue)));
            }
        }
    }
}
