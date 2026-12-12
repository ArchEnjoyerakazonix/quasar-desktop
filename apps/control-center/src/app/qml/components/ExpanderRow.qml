import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App

/// A row that can open to reveal secondary actions, the way Windows 11's
/// expanders work. The row keeps its primary action visible; everything else
/// lives inside instead of crowding the line and overflowing on narrow windows.
ColumnLayout {
    id: root

    property string symbol: ""
    property string heading: ""
    property string subtitle: ""
    property bool expanded: false

    /// Shown on the header line, next to the chevron.
    property alias primary: primaryRow.data
    /// Revealed when the row is open.
    default property alias content: contentColumn.data

    Layout.fillWidth: true
    spacing: 0

    SettingRow {
        id: header
        symbol: root.symbol
        heading: root.heading
        subtitle: root.subtitle
        interactive: true
        onClicked: root.expanded = !root.expanded

        RowLayout {
            id: primaryRow
            spacing: 8
            Layout.alignment: Qt.AlignVCenter
        }

        GfIcon {
            name: "chevron-right"
            size: 16
            color: Theme.onSurfaceVariantColor
            rotation: root.expanded ? 90 : 0
            Layout.rightMargin: 10
            Layout.alignment: Qt.AlignVCenter
            Behavior on rotation { NumberAnimation { duration: Theme.durShort } }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: root.expanded ? Theme.cardGap : 0
        implicitHeight: root.expanded ? contentColumn.implicitHeight + 24 : 0
        clip: true
        radius: Theme.radiusCard
        color: Theme.surfaceContainerHigh
        visible: implicitHeight > 0

        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.durMedium
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.emphasized
            }
        }

        ColumnLayout {
            id: contentColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 12
            spacing: 8
        }
    }
}
