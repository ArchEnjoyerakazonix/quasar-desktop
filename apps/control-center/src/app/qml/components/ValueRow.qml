// qml/components/ValueRow.qml
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App

SettingRow {
    id: r
    property string valueText: ""
    property bool copyable: false
    signal copied()

    Text {
        visible: r.valueText.length > 0
        text: r.valueText
        color: Theme.onSurfaceColor
        font.pixelSize: Theme.fsBody
        font.weight: Font.Normal
        horizontalAlignment: Text.AlignRight
        Layout.rightMargin: r.copyable ? 4 : 16
        Layout.alignment: Qt.AlignVCenter
    }

    IconButton {
        visible: r.copyable
        symbol: "shortcuts"
        tooltip: qsTr("Copy to clipboard")
        Layout.rightMargin: 8
        onClicked: {
            r.copied()
        }
    }
}
