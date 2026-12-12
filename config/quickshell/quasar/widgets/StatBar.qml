pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * StatBar.qml — Aurora Glass stat rail (CPU / RAM / Swap).
 * Glass track, vertical gradient fill, mono percentage.
 */
ColumnLayout {
    id: root

    property string label: ""
    property real value: 0            // 0..1
    property string detail: ""
    property color barColor: AppearanceService.colPrimary

    readonly property real clamped: Math.max(0, Math.min(1, root.value))

    Layout.fillWidth: true
    spacing: 5

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        StyledText {
            Layout.fillWidth: true
            text: root.label
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurface
        }

        StyledText {
            text: root.detail.length > 0 ? root.detail : `${Math.round(root.clamped * 100)}%`
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: AppearanceService.fontSize.tiny + 1
            font.weight: Font.DemiBold
            color: AppearanceService.colOnSurfaceVariant
        }
    }

    Rectangle {
        id: track
        Layout.fillWidth: true
        implicitHeight: 6
        radius: height / 2
        color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.85)
        border.width: 1
        border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

        Rectangle {
            width: Math.max(track.height - 2, (track.width - 2) * root.clamped)
            height: track.height - 2
            x: 1
            y: 1
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.lighter(root.barColor, 1.18) }
                GradientStop { position: 1.0; color: root.barColor }
            }
            Behavior on width {
                NumberAnimation { duration: AppearanceService.anim.slow; easing.type: Easing.OutCubic }
            }
        }
    }
}
