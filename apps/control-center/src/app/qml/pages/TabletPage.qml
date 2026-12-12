import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Drawing Tablet & Stylus")

        // Capability-driven empty state (I12)
        EmptyState {
            visible: !TabletModel.hasTablet
            symbol: "pen-tool"
            heading: qsTr("No drawing tablet detected")
            message: qsTr("Connect a graphics tablet over USB or Bluetooth to configure its mapping and buttons.")
        }

        // Active Tablet Controls
        ColumnLayout {
            visible: TabletModel.hasTablet
            Layout.fillWidth: true
            spacing: 8

            SettingRow {
                symbol: "pen-tool"
                heading: TabletModel.tabletName
                subtitle: qsTr("Hardware device detected via Hyprland input manager")
            }

            SettingRow {
                symbol: "monitor"
                heading: qsTr("Map Tablet to Output")
                subtitle: qsTr("Restrict stylus coordinate space to a specific physical display")

                trailing: GfComboBox {
                    model: TabletModel.availableOutputs
                    Layout.preferredWidth: 180
                    onActivated: TabletModel.mappedOutput = currentText
                }
            }

            SwitchRow {
                heading: qsTr("Left-Handed Orientation")
                subtitle: qsTr("Invert tablet tracking coordinates 180 degrees for left-handed drawing")
                symbol: "rotate-cw"
                checked: TabletModel.leftHanded
                onToggled: TabletModel.leftHanded = checked
            }
        }
    }
}
