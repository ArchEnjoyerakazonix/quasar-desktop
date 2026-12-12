import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // The same switch lives on the Colours page. Settings.value() is a call,
    // not a property, so a plain binding would never notice the other copy
    // being flipped -- two switches for one setting that disagree are worse
    // than one switch in a place you have to go looking for. Mirrored here and
    // kept honest from the change signal.
    property bool themeSyncEnabled: Settings.value("appearance.themeSync.enabled") !== false

    Connections {
        target: Settings
        function onValueChanged(path, value) {
            if (path === "appearance.themeSync.enabled")
                page.themeSyncEnabled = (value !== false)
        }
    }

    // ---- device card ----
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: deviceRow.implicitHeight + 36
        radius: Theme.radiusCard
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.primaryContainer }
            GradientStop { position: 1.0; color: Theme.surfaceContainer }
        }

        RowLayout {
            id: deviceRow
            anchors.fill: parent
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 18

            Rectangle {
                implicitWidth: 56; implicitHeight: 56; radius: 28
                color: Qt.rgba(Theme.onSurfaceColor.r, Theme.onSurfaceColor.g, Theme.onSurfaceColor.b, 0.10)

                Text {
                    anchors.centerIn: parent
                    text: SystemInfo.userName.substring(0, 1).toUpperCase()
                    color: Theme.onSurfaceColor
                    font.pixelSize: 24
                    font.weight: Font.Black
                }
            }

            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true

                Text {
                    text: SystemInfo.hostName
                    color: Theme.onSurfaceColor
                    font.pixelSize: Theme.fsTitle
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: SystemInfo.deviceVendor.length > 0
                          ? qsTr("%1 %2").arg(SystemInfo.deviceVendor).arg(SystemInfo.deviceModel)
                          : SystemInfo.cpuModel
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsCaption
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: qsTr("%1 · %2 · up %3").arg(SystemInfo.distro).arg(SystemInfo.ramAmount).arg(SystemInfo.uptime)
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsSmall
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            GfButton {
                text: qsTr("About this system")
                onClicked: Nav.navigate("system/about")
            }
        }
    }

    // ---- status at a glance ----
    SettingsGroup {
        title: qsTr("At a glance")

        NavRow {
            symbol: "wifi"
            heading: qsTr("Network")
            subtitle: NetworkModel.activeSsid.length > 0
                      ? qsTr("Connected to %1").arg(NetworkModel.activeSsid)
                      : (NetworkModel.wifiEnabled ? qsTr("Wi-Fi on, not connected") : qsTr("Wi-Fi off"))
            target: "network/wifi"

            StatusPill {
                text: NetworkModel.hasActiveVpn ? qsTr("VPN") : (NetworkModel.activeSsid.length > 0 ? qsTr("Online") : qsTr("Offline"))
                tone: NetworkModel.activeSsid.length > 0 ? "success" : "neutral"
            }
        }

        NavRow {
            symbol: "sound"
            heading: qsTr("Sound")
            subtitle: AudioModel.muted ? qsTr("Muted")
                                       : qsTr("Volume %1%").arg(Math.round(AudioModel.volume * 100))
            target: "system/sound"
        }

        NavRow {
            symbol: "bluetooth"
            heading: qsTr("Bluetooth")
            subtitle: BluetoothModel.powered ? BluetoothModel.adapterName : qsTr("Turned off")
            target: "devices/bluetooth"

            StatusPill {
                text: BluetoothModel.powered ? qsTr("On") : qsTr("Off")
                tone: BluetoothModel.powered ? "success" : "neutral"
            }
        }

        NavRow {
            visible: PowerModel.hasBattery
            symbol: "zap"
            heading: qsTr("Battery")
            subtitle: qsTr("%1% · %2").arg(PowerModel.batteryPercentage).arg(PowerModel.timeRemaining)
            target: "system/power"

            StatusPill {
                text: PowerModel.batteryState
                tone: PowerModel.batteryPercentage < 20 ? "warning" : "neutral"
            }
        }

        NavRow {
            symbol: "hard-drive"
            heading: qsTr("Storage")
            subtitle: SystemInfo.diskUsage
            target: "system/storage"

            StatusPill {
                visible: SystemInfo.diskTotalGb > 0 && SystemInfo.diskFreeGb / SystemInfo.diskTotalGb < 0.1
                text: qsTr("Low space")
                tone: "warning"
            }
        }

        NavRow {
            symbol: "package"
            heading: qsTr("Updates")
            subtitle: SystemInfo.isCheckingUpdates ? qsTr("Checking…") : SystemInfo.updatesSummary
            target: "system/about"

            StatusPill {
                visible: SystemInfo.availableUpdatesCount > 0
                text: qsTr("%1 available").arg(SystemInfo.availableUpdatesCount)
                tone: "accent"
            }
        }
    }

    // ---- quick toggles ----
    SettingsGroup {
        title: qsTr("Quick settings")

        SwitchRow {
            symbol: "moon"
            heading: qsTr("Dark mode")
            subtitle: qsTr("Applies to the shell and to this app")
            checked: Theme.dark
            onToggled: Theme.toggleDark()
        }

        SwitchRow {
            symbol: "motion"
            heading: qsTr("Reduce motion")
            subtitle: qsTr("Shortens or removes transitions everywhere")
            checked: AccessibilityModel.reduceMotion
            onToggled: AccessibilityModel.reduceMotion = checked
        }

        SwitchRow {
            symbol: "sparkles"
            heading: qsTr("Dynamic colour")
            subtitle: qsTr("Regenerate the palette whenever the wallpaper changes. Per-target switches are on the Colours page.")
            checked: page.themeSyncEnabled
            onToggled: Settings.setValue("appearance.themeSync.enabled", checked)
        }
    }

    // ---- where you have been ----
    SettingsGroup {
        visible: Nav.recentPages.length > 0
        title: qsTr("Recently visited")

        Repeater {
            model: Nav.recentPages

            delegate: NavRow {
                symbol: modelData.icon
                heading: modelData.title
                subtitle: modelData.subtitle
                target: modelData.id
            }
        }
    }

    SettingsGroup {
        title: qsTr("Recommended")

        NavRow {
            symbol: "wallpaper"
            heading: qsTr("Wallpaper")
            subtitle: qsTr("Gallery, slideshow and per-monitor assignment")
            target: "personalization/wallpaper"
        }

        NavRow {
            symbol: "layout-panel-top"
            heading: qsTr("Taskbar")
            subtitle: qsTr("Position, colours, widgets and dock")
            target: "personalization/taskbar"
        }

        NavRow {
            symbol: "shortcuts"
            heading: qsTr("Shortcuts")
            subtitle: qsTr("Review keybinds and resolve conflicts")
            target: "input/shortcuts"
        }
    }

    Component.onCompleted: AudioModel.refresh()
}
