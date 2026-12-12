// qml/components/SwitchRow.qml
import QtQuick
import QtQuick.Layouts
import Quasar.App

SettingRow {
    id: r
    checkable: true
    interactive: true

    GfSwitch {
        id: sw
        checked: r.checked
        Layout.rightMargin: 12
        onToggled: {
            if (r.checked !== checked) {
                r.checked = checked
                r.toggled()
            }
        }
    }
}
