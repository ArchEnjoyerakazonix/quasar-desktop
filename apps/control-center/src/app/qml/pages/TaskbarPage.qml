import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

TaskbarPageBase {
    id: page

    SettingsGroup {
        title: qsTr("Taskbar")

        NavRow {
            symbol: "layout-panel-top"
            heading: qsTr("Position & behaviour")
            subtitle: qsTr("Screen edge, autohide and bar height")
            target: "personalization/taskbar/layout"
        }

        NavRow {
            symbol: "palette"
            heading: qsTr("Appearance")
            subtitle: qsTr("Background, colours, transparency and shape")
            target: "personalization/taskbar/appearance"
        }

        NavRow {
            symbol: "layout-grid"
            heading: qsTr("Widgets & modules")
            subtitle: qsTr("Which blocks the bar shows and what they report")
            target: "personalization/taskbar/widgets"
        }

        NavRow {
            symbol: "apps"
            heading: qsTr("Dock & applications")
            subtitle: qsTr("Task view, running apps and pinned apps")
            target: "personalization/taskbar/dock"
        }
    }


    // =========================================================================
    // Group 6: Reset
    // =========================================================================
    SettingsGroup {
        title: qsTr("Reset")

        SettingRow {
            symbol: "motion"
            heading: qsTr("Restore default bar & sidebar settings")
            subtitle: qsTr("Reset position, autohide, opacity, and active modules to system defaults")
            interactive: true

            GfButton {
                text: qsTr("Restore defaults")
                Layout.rightMargin: 12
                onClicked: {
                    Settings.setMany({
                        "appearance.sidebar.position": "top",
                        "appearance.sidebar.autohide": "none",
                        "appearance.sidebar.opacity": 100,
                        "appearance.sidebar.colorMode": "default",
                        "appearance.sidebar.customColor": "#0a130c",
                        "appearance.sidebar.widgetColorMode": "default",
                        "appearance.sidebar.widgetColor": "#8da877",
                        "appearance.sidebar.border": true,
                        "appearance.sidebar.showDividers": true,
                        "appearance.sidebar.showWindowContent": true,
                        "appearance.sidebar.windowTitleWidth": 280,
                        "appearance.sidebar.showTaskView": true,
                        "appearance.sidebar.showRunningApps": true,
                        "appearance.sidebar.showPinnedApps": true,
                        "appearance.sidebar.workspacesCount": 5,
                        "appearance.sidebar.modules": ["workspaces", "menus", "windowTitle", "media", "telemetry", "pinnedApps", "launcher"],
                        // Сброс возвращает набор по умолчанию, и это правильно.
                        // Оговорка на будущее: ai, companion и tasks в него не
                        // входят намеренно — они выключены по умолчанию, но
                        // теперь их хотя бы есть чем включить обратно.
                        "appearance.sidebar.pinnedApps": ["kitty", "zen-browser", "dolphin", "telegram-desktop"],
                        "appearance.sidebar.telemetryModules": ["cpu", "temp", "ram", "swap", "volume", "network", "brightness", "battery", "clock"]
                    })
                }
            }
        }
    }
}
