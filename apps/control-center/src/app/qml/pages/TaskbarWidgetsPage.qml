import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

TaskbarPageBase {
    id: page

    // =========================================================================
    // Group 3: Widget Modules (Categories)
    // =========================================================================
    SettingsGroup {
        title: qsTr("Widget categories & modules")

        SwitchRow {
            id: swWorkspaces
            symbol: "grid"
            heading: qsTr("Workspaces pager")
            subtitle: qsTr("Numbered workspace selector pills [ 1 2 3 4 5 ]")
            checked: page.isModuleActive("workspaces")
            onToggled: page.toggleModule("workspaces", swWorkspaces.checked)
        }

        SliderRow {
            highlightKey: "appearance.sidebar.workspacesCount"
            visible: page.isModuleActive("workspaces")
            symbol: "grid"
            heading: qsTr("Workspaces count")
            subtitle: qsTr("Number of workspace selector pills (up to 9): %1").arg(Math.round(value))
            from: 1
            to: 9
            stepSize: 1
            value: page.currentWorkspacesCount
            onMoved: Settings.setValue("appearance.sidebar.workspacesCount", Math.round(value))
        }

        SwitchRow {
            id: swMenus
            symbol: "menu"
            heading: qsTr("Global dropdown menus")
            subtitle: qsTr("Files, Window, Shortcuts, and Info quick access menus")
            checked: page.isModuleActive("menus")
            onToggled: page.toggleModule("menus", swMenus.checked)
        }

        SwitchRow {
            id: swTasks
            symbol: "check-square"
            heading: qsTr("Task planner")
            subtitle: qsTr("Tasks button with a due-count badge, opening the planner panel")
            checked: page.isModuleActive("tasks")
            onToggled: page.toggleModule("tasks", swTasks.checked)
        }

        // Бар умеет показывать оба, и в settings.json они попадали руками:
        // здесь их не было вовсе, поэтому включить или вернуть после сброса
        // было нечем, а сам сброс их молча выкидывал.
        SwitchRow {
            id: swAi
            symbol: "sparkles"
            heading: qsTr("AI menu")
            subtitle: qsTr("Bar entry that opens the assistant panel")
            checked: page.isModuleActive("ai")
            onToggled: page.toggleModule("ai", swAi.checked)
        }

        SwitchRow {
            id: swCompanion
            symbol: "audio-lines"
            heading: qsTr("Voice companion")
            subtitle: qsTr("Bar entry for push-to-talk and the companion daemon")
            checked: page.isModuleActive("companion")
            onToggled: page.toggleModule("companion", swCompanion.checked)
        }

        SwitchRow {
            id: swAudiobook
            symbol: "headphones"
            heading: qsTr("Audio & Audiobook menu")
            subtitle: qsTr("Bar dropdown menu for audiobooks, MPV playback, and chapters queue")
            checked: page.isModuleActive("audiobook")
            onToggled: page.toggleModule("audiobook", swAudiobook.checked)
        }

        SwitchRow {
            id: swWindowTitle
            symbol: "app-window"
            heading: qsTr("Active window title")
            subtitle: qsTr("Real-time title indicator |[T]| active_app")
            checked: page.isModuleActive("windowTitle")
            onToggled: page.toggleModule("windowTitle", swWindowTitle.checked)
        }

        SwitchRow {
            id: swMedia
            symbol: "music"
            heading: qsTr("Media player / progress bar")
            subtitle: qsTr("Audio playback track bar [ ________ ] and MPRIS play/pause")
            checked: page.isModuleActive("media")
            onToggled: page.toggleModule("media", swMedia.checked)
        }

        SwitchRow {
            id: swTelemetry
            symbol: "activity"
            heading: qsTr("Telemetry capsules")
            subtitle: qsTr("Clock, CPU, RAM, Battery, Network, and Audio status capsules")
            checked: page.isModuleActive("telemetry")
            onToggled: page.toggleModule("telemetry", swTelemetry.checked)
        }

        SwitchRow {
            id: swPinnedApps
            symbol: "rocket"
            heading: qsTr("Pinned applications row")
            subtitle: qsTr("Favorite quick-launch application icons on the bar")
            checked: page.isModuleActive("pinnedApps")
            onToggled: page.toggleModule("pinnedApps", swPinnedApps.checked)
        }

        SwitchRow {
            id: swLauncher
            symbol: "power"
            heading: qsTr("Launcher & system trigger")
            subtitle: qsTr("Arch icon [ 󰣇 ] triggering Quasar quick panel / settings")
            checked: page.isModuleActive("launcher")
            onToggled: page.toggleModule("launcher", swLauncher.checked)
        }
    }

    // =========================================================================
    // Group 4: Telemetry Capsules & Sensors
    // =========================================================================
    SettingsGroup {
        visible: page.isModuleActive("telemetry")
        title: qsTr("Telemetry capsules & sensors")

        Repeater {
            model: [
                { id: "cpu", name: qsTr("CPU usage capsule"), symbol: "cpu", desc: qsTr("Processor load [ 9%  ]") },
                { id: "temp", name: qsTr("CPU temperature capsule"), symbol: "thermometer", desc: qsTr("Thermal sensor reading [ 92°C  ]") },
                { id: "ram", name: qsTr("Memory (RAM) capsule"), symbol: "database", desc: qsTr("RAM utilization [ 43%  ]") },
                { id: "swap", name: qsTr("Swap / Disk capsule"), symbol: "hard-drive", desc: qsTr("Swap and storage space usage [ 53% 󰍛 ]") },
                { id: "volume", name: qsTr("Audio volume & mute"), symbol: "volume-2", desc: qsTr("Audio output level and mute [ 87% 󰕾 ]") },
                { id: "network", name: qsTr("Network bandwidth speed"), symbol: "wifi", desc: qsTr("Real-time network transfer rate [ 0.1kB/s 󰕒 ]") },
                { id: "brightness", name: qsTr("Screen brightness"), symbol: "sun", desc: qsTr("Display backlight adjustment [ 100% 󰖨 ]") },
                { id: "battery", name: qsTr("Battery & power status"), symbol: "battery-charging", desc: qsTr("Battery percentage & power [ 19% 󰁹 ]") },
                { id: "clock", name: qsTr("Clock capsule"), symbol: "clock", desc: qsTr("Digital time display [ |hh:mm| ]") },
                // Бар рисует её по ключу "keyboard", но в этом списке ключа не
                // было, значит капсулу нельзя было включить ничем.
                { id: "keyboard", name: qsTr("Keyboard layout capsule"), symbol: "keyboard", desc: qsTr("Active input layout [ EN ]") }
            ]

            delegate: SwitchRow {
                id: swTelemetryItem
                required property var modelData
                symbol: modelData.symbol
                heading: modelData.name
                subtitle: modelData.desc
                checked: page.isTelemetryActive(modelData.id)
                onToggled: page.toggleTelemetryModule(modelData.id, swTelemetryItem.checked)
            }
        }
    }
}
