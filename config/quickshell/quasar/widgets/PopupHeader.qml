pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * PopupHeader.qml — Aurora Glass popup section header.
 * Icon rides in a small accent-tinted tile; close button is a quiet circle.
 */
RowLayout {
    id: root

    property string icon: ""
    property string title: ""
    signal closeRequested()

    Layout.fillWidth: true
    spacing: 8

    Rectangle {
        visible: root.icon.length > 0
        implicitWidth: 24
        implicitHeight: 24
        radius: 8
        color: Qt.alpha(AppearanceService.colPrimary, 0.14)

        MaterialSymbol {
            anchors.centerIn: parent
            visible: root.icon.length > 0
            text: root.icon
            iconSize: 15
            color: AppearanceService.colPrimary
        }
    }

    StyledText {
        Layout.fillWidth: true
        text: root.title
        font.pixelSize: AppearanceService.fontSize.normal - 1
        font.weight: AppearanceService.fontWeight.cardTitle
        color: AppearanceService.colOnSurface
    }

    RippleButton {
        implicitWidth: 22
        implicitHeight: 22
        buttonRadius: AppearanceService.rounding.full
        colBackground: "transparent"
        colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
        onClicked: root.closeRequested()

        MaterialSymbol {
            anchors.centerIn: parent
            text: "close"
            iconSize: 14
            color: AppearanceService.colOnSurfaceVariant
        }
    }
}
