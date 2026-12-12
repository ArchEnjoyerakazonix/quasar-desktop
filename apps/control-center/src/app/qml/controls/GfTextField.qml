import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

/// Text input with the same surface, radius and focus ring as every other
/// control, and an optional leading icon.
TextField {
    id: control

    property string symbol: ""

    implicitHeight: 32
    leftPadding: symbol.length > 0 ? 30 : 10
    rightPadding: 10
    color: Theme.onSurfaceColor
    placeholderTextColor: Theme.onSurfaceVariantColor
    font.pixelSize: Theme.fsBody
    selectByMouse: true
    selectionColor: Theme.primary
    selectedTextColor: Theme.onPrimaryColor

    background: Rectangle {
        radius: Theme.radiusCard
        color: Theme.surfaceContainerHigh
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? Theme.primary : Theme.outlineVariant
        Behavior on border.color { ColorAnimation { duration: Theme.durShort } }
    }

    GfIcon {
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        visible: control.symbol.length > 0
        name: control.symbol
        size: 15
        color: Theme.onSurfaceVariantColor
    }
}
