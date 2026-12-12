import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

TaskbarPageBase {
    id: page


    // =========================================================================
    // Group 5: Taskbar & Applications Dock (Панель задач)
    // =========================================================================
    // The floating dock is its own surface, not part of the bar, so it gets
    // its own group above the bar's taskbar settings.
    SettingsGroup {
        title: qsTr("Floating dock")

        SwitchRow {
            highlightKey: "appearance.dock.enabled"
            id: swFloatingDock
            symbol: "apps"
            heading: qsTr("Separate application dock")
            subtitle: qsTr("A compact island at the bottom of the screen with large icons")
            checked: dockEnabled.value === true
            onToggled: dockEnabled.value = checked

            SettingsValue {
                id: dockEnabled
                path: "appearance.dock.enabled"
                label: qsTr("Floating dock")
            }
        }

        ComboBoxRow {
            highlightKey: "appearance.dock.autohide"
            symbol: "eye"
            heading: qsTr("Visibility & autohide behavior")
            subtitle: qsTr("When the dock stays out and when it slides away")
            enabled: dockEnabled.value === true
            opacity: enabled ? 1.0 : 0.45
            model: [
                "Always Visible",
                "Smart Dodge (slide away while a window is on the workspace)",
                "Always Autohide (slide out when idle, reveal on cursor hover)"
            ]
            currentIndex: {
                const v = dockAutohide.value
                if (v === "dodge") return 1
                if (v === "always") return 2
                return 0
            }
            onActivated: (index) => {
                const modes = ["none", "dodge", "always"]
                dockAutohide.value = modes[index] || "none"
            }

            SettingsValue {
                id: dockAutohide
                path: "appearance.dock.autohide"
                label: qsTr("Dock visibility")
            }
        }

        SliderRow {
            highlightKey: "appearance.dock.iconSize"
            symbol: "sliders"
            heading: qsTr("Icon size")
            enabled: dockEnabled.value === true
            opacity: enabled ? 1.0 : 0.45
            from: 20; to: 64; stepSize: 2
            value: dockIconSize.value ?? 34
            suffix: qsTr(" px")
            onMoved: dockIconSize.value = value

            SettingsValue {
                id: dockIconSize
                path: "appearance.dock.iconSize"
                label: qsTr("Dock icon size")
            }
        }

        // ---- the plate behind the icons ---------------------------------
        SettingsValue {
            id: dockBgMode
            path: "appearance.dock.backgroundMode"
            label: qsTr("Dock background")
        }
        SettingsValue {
            id: dockBgColor
            path: "appearance.dock.backgroundColor"
            label: qsTr("Dock background colour")
        }
        SettingsValue {
            id: dockBgOpacity
            path: "appearance.dock.backgroundOpacity"
            label: qsTr("Dock background opacity")
        }

        readonly property string dockBackgroundMode: dockBgMode.value ?? "system"
        readonly property color dockBackgroundColor: dockBgColor.value ?? "#1E1E2E"

        ComboBoxRow {
            highlightKey: "appearance.dock.backgroundMode"
            symbol: "palette"
            heading: qsTr("Dock background")
            subtitle: qsTr("Follow the system palette, pick a colour of your own, or drop the plate and leave the icons floating")
            enabled: dockEnabled.value === true
            opacity: enabled ? 1.0 : 0.45
            model: [
                qsTr("Follow the system"),
                qsTr("Custom colour"),
                qsTr("No background")
            ]
            currentIndex: {
                const v = dockBgMode.value
                if (v === "custom") return 1
                if (v === "none") return 2
                return 0
            }
            onActivated: (index) => {
                const modes = ["system", "custom", "none"]
                dockBgMode.value = modes[index] || "system"
            }
        }

        SettingRow {
            visible: dockBgMode.value === "custom"
            symbol: "sparkles"
            heading: qsTr("Background colour")
            subtitle: qsTr("Selected colour: %1 — click the swatch to open the colour picker")
                        .arg(String(dockBgColor.value ?? "").toUpperCase())
            enabled: dockEnabled.value === true
            opacity: enabled ? 1.0 : 0.45

            RowLayout {
                spacing: 10
                Layout.rightMargin: 12

                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: dockBgColor.value ?? "#1E1E2E"
                    border.width: 2
                    border.color: Theme.outline
                    scale: dockSwatchArea.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    MouseArea {
                        id: dockSwatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockColorDialog.open()
                    }
                }

                Rectangle {
                    implicitWidth: dockHexLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: dockHexArea.containsMouse ? Theme.surfaceContainerHighest
                                                     : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: dockHexArea.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        GfIcon { name: "edit"; size: 14; color: Theme.primary }

                        Text {
                            id: dockHexLabel
                            text: String(dockBgColor.value ?? "").toUpperCase()
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.onSurfaceColor
                        }
                    }

                    MouseArea {
                        id: dockHexArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockColorDialog.open()
                    }
                }
            }
        }

        Rectangle {
            visible: dockBgMode.value === "custom"
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [
                        { name: "Jet Black", color: "#000000" },
                        { name: "Catppuccin Mocha", color: "#1E1E2E" },
                        { name: "Tokyo Night", color: "#1A1B26" },
                        { name: "Gruvbox Dark", color: "#282828" },
                        { name: "Nord Slate", color: "#2E3440" },
                        { name: "Dracula", color: "#282A36" },
                        { name: "Deep Moss", color: "#1B281E" },
                        { name: "Porcelain", color: "#ECEFF4" }
                    ]

                    delegate: AbstractButton {
                        id: dockPreset
                        implicitWidth: 32
                        implicitHeight: 32
                        hoverEnabled: true

                        readonly property bool isSelected:
                            String(dockBgColor.value ?? "").toUpperCase()
                            === String(modelData.color).toUpperCase()

                        background: Rectangle {
                            radius: 16
                            color: modelData.color
                            border.width: dockPreset.isSelected ? 3 : (dockPreset.hovered ? 2 : 1)
                            border.color: dockPreset.isSelected ? Theme.primary
                                        : (dockPreset.hovered ? Theme.onSurfaceColor : Theme.outlineVariant)
                            scale: dockPreset.pressed ? 0.92 : (dockPreset.hovered ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        onClicked: Settings.setMany({
                            "appearance.dock.backgroundMode": "custom",
                            "appearance.dock.backgroundColor": modelData.color
                        })
                    }
                }
            }
        }

        SliderRow {
            highlightKey: "appearance.dock.backgroundOpacity"
            visible: dockBgMode.value !== "none"
            symbol: "sliders"
            heading: qsTr("Background opacity")
            enabled: dockEnabled.value === true
            opacity: enabled ? 1.0 : 0.45
            from: 0; to: 100; stepSize: 1
            value: dockBgOpacity.value ?? 92
            suffix: qsTr(" %")
            onMoved: dockBgOpacity.value = value
        }

        ColorDialog {
            id: dockColorDialog
            title: qsTr("Pick the dock background colour")
            selectedColor: dockBgColor.value ?? "#1E1E2E"
            onAccepted: Settings.setMany({
                "appearance.dock.backgroundMode": "custom",
                "appearance.dock.backgroundColor": String(selectedColor)
            })
        }
    }

    SettingsGroup {
        title: qsTr("Taskbar & applications dock")

        SwitchRow {
            highlightKey: "appearance.sidebar.showTaskView"
            id: swTaskView
            symbol: "layers"
            heading: qsTr("Task View switcher button")
            subtitle: qsTr("Show 3D / grid overview switcher button on the taskbar dock")
            checked: page.currentShowTaskView
            onToggled: Settings.setValue("appearance.sidebar.showTaskView", swTaskView.checked)
        }

        SwitchRow {
            highlightKey: "appearance.sidebar.showRunningApps"
            id: swRunningApps
            symbol: "apps"
            heading: qsTr("Running applications")
            subtitle: qsTr("Display open running application icons in the center dock")
            checked: page.currentShowRunningApps
            onToggled: Settings.setValue("appearance.sidebar.showRunningApps", swRunningApps.checked)
        }

        SwitchRow {
            highlightKey: "appearance.sidebar.showPinnedApps"
            id: swDockPinnedApps
            symbol: "push_pin"
            heading: qsTr("Pinned applications")
            subtitle: qsTr("Reserve slots for pinned applications in the dock")
            checked: page.currentShowPinnedApps
            onToggled: Settings.setValue("appearance.sidebar.showPinnedApps", swDockPinnedApps.checked)
        }

        Repeater {
            model: [
                { id: "kitty", name: "Kitty Terminal", symbol: "terminal", desc: "GPU-accelerated terminal emulator" },
                { id: "zen-browser", name: "Zen Browser", symbol: "globe", desc: "Fast tab-managed web browser" },
                { id: "dolphin", name: "Dolphin File Manager", symbol: "folder", desc: "KDE file manager and explorer" },
                { id: "telegram-desktop", name: "Telegram Messenger", symbol: "send", desc: "Messaging and chat application" },
                { id: "quasar-control-center", name: "Control Center", symbol: "settings", desc: "System settings and configuration" }
            ]

            delegate: SwitchRow {
                id: swPinnedAppItem
                required property var modelData
                visible: page.currentShowPinnedApps
                symbol: modelData.symbol
                heading: modelData.name
                subtitle: modelData.desc
                checked: page.isAppPinned(modelData.id)
                onToggled: page.togglePinnedApp(modelData.id, swPinnedAppItem.checked)
            }
        }
    }
}
