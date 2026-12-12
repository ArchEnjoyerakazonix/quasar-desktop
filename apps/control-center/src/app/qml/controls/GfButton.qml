import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

/// The one button in the app. `variant` picks the emphasis:
///   filled  -- the primary action of a row or dialog
///   tonal   -- a secondary action that still needs a surface (the default)
///   text    -- a low-emphasis action inside dense lists
///   danger  -- destructive: uninstall, forget, reset
Button {
    id: control

    property string variant: "tonal"

    readonly property bool _filled: variant === "filled"
    readonly property bool _text: variant === "text"
    readonly property bool _danger: variant === "danger"

    implicitHeight: 32
    leftPadding: 14
    rightPadding: 14
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1.0 : 0.38

    readonly property color _base: _filled ? Theme.primary
                                 : _danger ? Theme.errorContainer
                                 : _text   ? "transparent"
                                           : Theme.surfaceContainerHigh

    background: Rectangle {
        radius: Theme.radiusCard
        color: control.pressed ? Qt.darker(control._base, 1.15)
             : control.hovered ? (control._text ? Theme.hoverLayer : Qt.lighter(control._base, 1.12))
                               : control._base
        border.width: control.activeFocus ? 2 : (control._text || control._filled || control._danger ? 0 : 1)
        border.color: control.activeFocus ? Theme.primary : Theme.outlineVariant
        Behavior on color { ColorAnimation { duration: Theme.durShort } }
    }

    contentItem: Row {
        spacing: 6

        GfIcon {
            visible: control.icon.name.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: control.icon.name
            size: 15
            color: control._filled ? Theme.onPrimaryColor
                 : control._danger ? Theme.error
                                   : Theme.onSurfaceColor
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: control.text
            font.pixelSize: Theme.fsBody
            font.weight: control._filled ? Font.DemiBold : Font.Normal
            color: control._filled ? Theme.onPrimaryColor
                 : control._danger ? Theme.error
                                   : Theme.onSurfaceColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
