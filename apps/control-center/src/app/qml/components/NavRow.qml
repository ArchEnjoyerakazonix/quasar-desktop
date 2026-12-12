// qml/components/NavRow.qml — drills into a sub-page
import QtQuick
import Quasar.App
import Quasar.Core

SettingRow {
    property string target: ""
    interactive: true
    showChevron: true
    onClicked: if (target.length > 0) Nav.navigate(target)
}
