import QtQuick
import QtQuick.Layouts
import Quasar.App

ColumnLayout {
    id: group

    property string title: ""
    default property alias rows: rowsColumn.data

    Layout.fillWidth: true
    spacing: 8

    Text {
        text: group.title
        visible: group.title.length > 0
        color: Theme.onSurfaceColor
        font.pixelSize: Theme.fsSubtitle
        font.weight: Font.DemiBold
        Layout.leftMargin: 2
    }

    ColumnLayout {
        id: rowsColumn
        Layout.fillWidth: true
        spacing: Theme.cardGap     // Win11 uses hairline gaps between cards, not dividers
    }
}
