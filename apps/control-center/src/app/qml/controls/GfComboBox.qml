import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

/// Drop-down with the app's surface, radius, focus ring and chevron, for the
/// places a full ComboBoxRow does not fit (dialogs, inline forms, list rows).
ComboBox {
    id: control

    implicitHeight: 32

    background: Rectangle {
        radius: Theme.radiusCard
        color: control.pressed ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? Theme.primary : Theme.outlineVariant
        Behavior on border.color { ColorAnimation { duration: Theme.durShort } }
    }

    contentItem: Text {
        leftPadding: 10
        rightPadding: control.indicator.width + 10
        text: control.displayText
        font.pixelSize: Theme.fsBody
        color: Theme.onSurfaceColor
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: GfIcon {
        x: control.width - width - 8
        y: control.topPadding + (control.availableHeight - height) / 2
        name: "chevron-right"
        size: 14
        color: Theme.onSurfaceVariantColor
        rotation: control.popup.visible ? 90 : 0
        Behavior on rotation { NumberAnimation { duration: Theme.durShort } }
    }

    delegate: ItemDelegate {
        id: comboItem
        width: control.width
        height: 32
        highlighted: control.highlightedIndex === index

        contentItem: Text {
            text: control.textRole.length > 0
                  ? (Array.isArray(control.model) ? control.model[index][control.textRole]
                                                  : model[control.textRole])
                  : String(Array.isArray(control.model) ? control.model[index] : modelData)
            color: Theme.onSurfaceColor
            font.pixelSize: Theme.fsBody
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            leftPadding: 8
        }

        background: Rectangle {
            radius: 6
            color: comboItem.highlighted ? Theme.selectedLayer
                 : comboItem.hovered ? Theme.hoverLayer
                                     : "transparent"
        }
    }

    popup: Popup {
        y: control.height + 4
        width: Math.max(control.width, 180)
        implicitHeight: Math.min(300, contentItem.implicitHeight + 12)
        padding: 6

        background: Rectangle {
            radius: Theme.radiusCard
            color: Theme.surfaceContainerHigh
            border.width: 1
            border.color: Theme.outlineVariant
        }

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.delegateModel
            currentIndex: control.highlightedIndex
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        }
    }
}
