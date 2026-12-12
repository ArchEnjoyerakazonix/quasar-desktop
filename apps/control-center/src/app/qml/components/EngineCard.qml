import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App

/// A large pick-one card, used where two engines or modes sit side by side and
/// the choice deserves more than a line in a drop-down.
AbstractButton {
    id: card

    property string symbol: ""
    property string title: ""
    property string description: ""
    property string note: ""
    property bool selected: false

    implicitHeight: content.implicitHeight + 28
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    background: Rectangle {
        radius: Theme.radiusCard
        color: card.selected ? Theme.selectedLayer
             : card.hovered ? Theme.surfaceContainerHigh
                            : Theme.surfaceContainer
        border.width: card.selected || card.activeFocus ? 2 : 1
        border.color: card.selected || card.activeFocus ? Theme.primary : Theme.outlineVariant
        Behavior on color { ColorAnimation { duration: Theme.durShort } }
    }

    contentItem: ColumnLayout {
        id: content
        spacing: 3

        RowLayout {
            spacing: 8
            Layout.leftMargin: 4

            GfIcon {
                name: card.symbol
                size: 18
                color: card.selected ? Theme.primary : Theme.onSurfaceColor
            }

            Text {
                text: card.title
                color: Theme.onSurfaceColor
                font.pixelSize: Theme.fsBody
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Text {
            text: card.description
            color: Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsCaption
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.leftMargin: 4
        }

        Text {
            visible: card.note.length > 0
            text: card.note
            color: Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsSmall
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.leftMargin: 4
        }
    }
}
