import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App

Flickable {
    id: scaffold

    default property alias content: column.data
    property var meta: ({})

    contentWidth: width
    contentHeight: column.implicitHeight + 2 * Theme.gutter
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    ColumnLayout {
        id: column
        x: Math.max(Theme.gutter, (scaffold.width - Theme.contentMaxWidth) / 2)
        y: 4
        width: Math.min(scaffold.width - 2 * Theme.gutter, Theme.contentMaxWidth)
        spacing: 20
    }
}
