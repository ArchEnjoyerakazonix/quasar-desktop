import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

AbstractButton {
    id: control

    property string symbol: ""
    property string tooltip: ""

    /// Round rather than a rounded square. At this size a squarish plate reads
    /// as a box someone forgot to finish; a circle reads as a target.
    property bool round: true
    property int diameter: 30
    property int iconSize: 18

    /// Carry a surface at rest. Window chrome needs it: a bare stroke floating
    /// on the background reads as a mark on the wallpaper rather than as
    /// something you can press, and at this size the stroke is a pixel and a
    /// half wide, which is not enough on its own.
    property bool filled: false

    /// Closing is destructive; the standard place to say so is the hover.
    property bool danger: false

    implicitWidth: control.diameter
    implicitHeight: control.diameter
    hoverEnabled: true
    opacity: enabled ? 1.0 : 0.32

    background: Rectangle {
        radius: control.round ? height / 2 : Theme.radiusCard

        readonly property color restColor: control.filled
            ? Theme.surfaceContainerHigh : "transparent"

        color: control.danger && (control.hovered || control.pressed)
                 ? (control.pressed ? Qt.rgba(0.90, 0.25, 0.28, 0.35) : Qt.rgba(0.90, 0.25, 0.28, 0.20))
             : control.pressed ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10))
             : control.hovered ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))
             : restColor

        border.width: control.filled ? 1 : 0
        border.color: Theme.outlineVariant

        Behavior on color { ColorAnimation { duration: Theme.durShort } }
    }

    scale: control.pressed ? 0.93 : 1.0
    Behavior on scale { NumberAnimation { duration: Theme.durShort } }

    contentItem: GfIcon {
        name: control.symbol
        color: control.danger && control.hovered ? (Theme.dark ? "#ff8085" : "#e53e3e")
             : control.hovered ? Theme.onSurfaceColor
                               : Theme.onSurfaceVariantColor
        size: control.iconSize
        Behavior on color { ColorAnimation { duration: Theme.durShort } }
    }

    ToolTip.visible: control.hovered && control.tooltip.length > 0
    ToolTip.text: control.tooltip
    ToolTip.delay: 500
}
