import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Workspace behavior")

        ComboBoxRow {
            heading: qsTr("Workspace mode")
            subtitle: qsTr("Dynamic creates and removes workspaces on demand; Fixed locks an exact number")
            symbol: "layout"
            model: [
                { text: qsTr("Dynamic (on demand)"), value: "dynamic" },
                { text: qsTr("Fixed (persistent range)"), value: "fixed" }
            ]
            currentIndex: HyprlandDesktopModel.workspaceMode === "fixed" ? 1 : 0
            onActivated: index => {
                HyprlandDesktopModel.workspaceMode = (index === 1 ? "fixed" : "dynamic")
            }
        }

        SliderRow {
            visible: HyprlandDesktopModel.workspaceMode === "fixed"
            heading: qsTr("Fixed workspace count")
            subtitle: qsTr("Total number of persistent workspaces available")
            symbol: "hash"
            from: 1
            to: 10
            stepSize: 1
            value: HyprlandDesktopModel.workspaceCount
            onMoved: HyprlandDesktopModel.workspaceCount = Math.round(value)
        }

        SwitchRow {
            heading: qsTr("Per-monitor workspaces")
            subtitle: qsTr("Bind unique workspace ranges to each physical display")
            symbol: "monitor"
            checked: HyprlandDesktopModel.perMonitorWorkspaces
            onToggled: HyprlandDesktopModel.perMonitorWorkspaces = checked
        }

        SwitchRow {
            heading: qsTr("Cycle workspaces")
            subtitle: qsTr("Wrap around when scrolling past the first or last workspace")
            symbol: "refresh-cw"
            checked: HyprlandDesktopModel.cycleWorkspaces
            onToggled: HyprlandDesktopModel.cycleWorkspaces = checked
        }
    }

    SettingsGroup {
        title: qsTr("Scratchpad & special workspace")

        SwitchRow {
            heading: qsTr("Enable scratchpad")
            subtitle: qsTr("Dedicated hidden workspace toggled with Super+S")
            symbol: "inbox"
            checked: HyprlandDesktopModel.scratchpadEnabled
            onToggled: HyprlandDesktopModel.scratchpadEnabled = checked
        }
    }

    SettingsGroup {
        title: qsTr("Connected displays")

        Repeater {
            model: MonitorModel

            // Role names are read through `model.` -- `width`/`height` as required
            // properties would collide with the delegate's own Item geometry.
            delegate: SettingRow {
                symbol: "tv"
                heading: model.name
                subtitle: model.disabled
                          ? qsTr("Disabled")
                          : qsTr("%1 x %2 @ %3 Hz").arg(model.width).arg(model.height).arg(Math.round(model.refreshRate))

                trailing: Text {
                    visible: model.focused
                    text: qsTr("Primary")
                    color: Theme.primary
                    font.pixelSize: Theme.fsSmall
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
