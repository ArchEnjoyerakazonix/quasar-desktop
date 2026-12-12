import QtQuick
import QtQuick.Layouts
import Quasar.App

/// One empty state for the whole app: nothing detected, nothing configured,
/// nothing supported. Pages used to spell this out in three different ways.
Rectangle {
    id: root

    property string symbol: "info"
    property string heading: ""
    property string message: ""

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 40
    radius: Theme.radiusCard
    color: Theme.surfaceContainer

    ColumnLayout {
        id: column
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 420)
        spacing: 6

        GfIcon {
            name: root.symbol
            size: 28
            color: Theme.onSurfaceVariantColor
            Layout.alignment: Qt.AlignHCenter
        }

        Text {
            text: root.heading
            visible: text.length > 0
            color: Theme.onSurfaceColor
            font.pixelSize: Theme.fsSubtitle
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
        }

        Text {
            text: root.message
            visible: text.length > 0
            color: Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsCaption
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
        }
    }
}
