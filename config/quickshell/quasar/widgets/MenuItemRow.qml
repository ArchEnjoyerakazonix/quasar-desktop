pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * MenuItemRow.qml — Aurora Glass menu row.
 *
 * Frameless hover capsule (state carried by fill only), quiet accent icon,
 * mono-spaced detail values.
 */
Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string sequence: ""
    property string detail: ""          // right-aligned value text (used by Info/Network)
    property bool danger: false
    property bool strong: false
    property bool interactive: true
    property color accent: AppearanceService.colPrimary

    readonly property bool hovered: mouse.containsMouse && root.interactive
    readonly property color contentColor: root.danger
        ? (root.hovered ? AppearanceService.colOnErrorContainer : AppearanceService.colError)
        : AppearanceService.colOnSurface

    signal triggered()

    Layout.fillWidth: true
    implicitHeight: AppearanceService.popup.itemHeight
    radius: AppearanceService.popup.itemRadius
    color: root.hovered
        ? (root.danger ? Qt.rgba(0.95, 0.25, 0.35, 0.22) : Qt.rgba(1, 1, 1, 0.09))
        : "transparent"
    border.width: root.hovered ? 1 : 0
    border.color: root.danger ? Qt.rgba(0.95, 0.25, 0.35, 0.35) : Qt.rgba(1, 1, 1, 0.10)
    opacity: root.interactive ? 1 : 0.5

    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
    Behavior on border.color { ColorAnimation { duration: AppearanceService.anim.fast } }

    transformOrigin: Item.Center
    scale: mouse.pressed ? 0.985 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        spacing: 8

        MaterialSymbol {
            visible: root.icon.length > 0
            text: root.icon
            iconSize: 16
            color: root.danger ? root.contentColor : (root.strong || root.hovered ? AppearanceService.colPrimary : "#ffffff")
        }

        StyledText {
            // Not fillWidth: that pushed the shortcut chips to the far edge and
            // left a lake between a five-letter label and its keys. The label
            // takes what it needs, the spacer after it gives way, and the keys
            // sit where they can be read against the row they belong to.
            Layout.fillWidth: (root.sequence.length === 0 && root.detail.length === 0)
            Layout.maximumWidth: (root.sequence.length > 0 || root.detail.length > 0) ? (root.width - 96) : (root.width - 44)
            text: root.label
            font.pixelSize: AppearanceService.fontSize.small
            font.weight: root.strong ? AppearanceService.fontWeight.itemStrong
                                     : AppearanceService.fontWeight.item
            color: root.contentColor
            elide: Text.ElideRight
        }

        // Capped: the keys belong to the row they are on, and pinning them to
        // the far edge left a lake between a five-letter label and its
        // shortcut. Past this the space goes to the right of the keys instead.
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: 8
            Layout.maximumWidth: 26
        }

        Item { Layout.fillWidth: true }

        StyledText {
            visible: root.detail.length > 0
            text: root.detail
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: AppearanceService.fontSize.tiny + 1
            font.weight: Font.DemiBold
            color: root.danger ? root.contentColor : AppearanceService.colOnSurfaceVariant
        }

        KeyChips {
            Layout.alignment: Qt.AlignVCenter
            sequence: root.sequence
            chipColor: (root.danger && root.hovered)
                ? Qt.rgba(0, 0, 0, 0.18)
                : Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
            textColor: root.danger ? root.contentColor : AppearanceService.colOnSurfaceVariant
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        onClicked: root.triggered()
    }
}
