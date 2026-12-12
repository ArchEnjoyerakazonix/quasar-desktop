import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    property string renameVal: ""

    // ---- Device Hero Card ----
    SettingsGroup {
        title: qsTr("System identity")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 125
            radius: Theme.radiusCard
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.primaryContainer }
                GradientStop { position: 1.0; color: Theme.surfaceContainer }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 18

                Rectangle {
                    implicitWidth: 64; implicitHeight: 64; radius: 32
                    color: Theme.surfaceContainerHighest
                    GfIcon {
                        anchors.centerIn: parent
                        name: "system"
                        size: 30
                        color: Theme.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: 10
                        Text {
                            text: SystemInfo.hostName
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsDisplay
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            implicitWidth: 80; implicitHeight: 24; radius: 12
                            color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)
                            Text {
                                anchors.centerIn: parent
                                text: qsTr("Rename")
                                color: Theme.primary
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    page.renameVal = SystemInfo.hostName;
                                    renamePopup.open();
                                }
                            }
                        }
                    }

                    Text {
                        text: SystemInfo.deviceVendor + " • " + SystemInfo.deviceModel
                        color: "#ffffff"
                        font.pixelSize: Theme.fsBody
                    }

                    Text {
                        text: SystemInfo.distro + " • " + SystemInfo.session + " • Quasar 0.1.0"
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                    }
                }
            }
        }
    }

    // ---- Actions & updates ----
    SettingsGroup {
        title: qsTr("Actions & updates")

        SettingRow {
            id: copyRow
            symbol: "clipboard-copy"
            heading: qsTr("Copy system specifications")
            subtitle: copyStatusText
            interactive: false

            property string copyStatusText: qsTr("Copies full hardware and OS specifications to clipboard")
            property bool justCopied: false

            Timer {
                id: resetTimer
                interval: 3000
                onTriggered: {
                    copyRow.justCopied = false;
                    copyRow.copyStatusText = qsTr("Copies full hardware and OS specifications to clipboard");
                }
            }

            Rectangle {
                implicitWidth: copyLabel.implicitWidth + 24
                implicitHeight: 32
                radius: 6
                color: copyRow.justCopied ? Theme.primary : Theme.surfaceContainerHighest
                Layout.rightMargin: 12

                Text {
                    id: copyLabel
                    anchors.centerIn: parent
                    text: copyRow.justCopied ? qsTr("Copied!") : qsTr("Copy specs")
                    color: copyRow.justCopied ? "#1E1E1E" : Theme.onSurfaceColor
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        SystemInfo.copyToClipboard(SystemInfo.getFullSpecs());
                        copyRow.justCopied = true;
                        copyRow.copyStatusText = qsTr("✓ Copied full specifications to clipboard!");
                        resetTimer.restart();
                    }
                }
            }
        }

        SettingRow {
            id: updatesRow
            symbol: "package-check"
            heading: qsTr("System updates")
            subtitle: SystemInfo.isCheckingUpdates 
                      ? qsTr("Scanning Pacman, AUR (yay/paru), and Flatpak repositories...") 
                      : SystemInfo.updatesSummary
            interactive: false

            RowLayout {
                spacing: 8
                Layout.rightMargin: 12

                // Check updates button
                Rectangle {
                    implicitWidth: checkLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: Theme.surfaceContainerHighest

                    Text {
                        id: checkLabel
                        anchors.centerIn: parent
                        text: SystemInfo.isCheckingUpdates ? qsTr("Checking...") : qsTr("Check updates")
                        color: Theme.onSurfaceColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !SystemInfo.isCheckingUpdates
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: SystemInfo.checkUpdates()
                    }
                }

                // Update all button (when updates > 0)
                Rectangle {
                    visible: SystemInfo.availableUpdatesCount > 0
                    implicitWidth: upgradeLabel.implicitWidth + 24
                    implicitHeight: 32
                    radius: 6
                    color: Theme.primary

                    Text {
                        id: upgradeLabel
                        anchors.centerIn: parent
                        text: qsTr("Update all (%1)").arg(SystemInfo.availableUpdatesCount)
                        color: "#1E1E1E"
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemInfo.performSystemUpgrade()
                    }
                }
            }
        }
    }

    // ---- Hardware Specifications ----
    // These four keys used to sit inside the desktop bar's settings tree, where
    // nothing could reach them; they describe this window, not the bar.
    SettingsGroup {
        title: qsTr("This app")

        SettingsValue { id: navMode; path: "appearance.controlCenter.mode" }
        SettingsValue { id: navWidth; path: "appearance.controlCenter.width" }
        SettingsValue { id: navProfile; path: "appearance.controlCenter.showProfile" }
        SettingsValue { id: navSearch; path: "appearance.controlCenter.showSearch" }

        ComboBoxRow {
            highlightKey: "appearance.controlCenter.mode"
            symbol: "layout"
            heading: qsTr("Navigation pane")
            subtitle: qsTr("Whether the category list follows the window size or stays fixed")
            model: [qsTr("Automatic (follows window width)"), qsTr("Always icons only"), qsTr("Always expanded")]
            currentIndex: navMode.value === "compact" ? 1 : (navMode.value === "expanded" ? 2 : 0)
            onActivated: index => {
                const modes = ["auto", "compact", "expanded"]
                Settings.setValue("appearance.controlCenter.mode", modes[index] || "auto")
            }
        }

        SliderRow {
            highlightKey: "appearance.controlCenter.width"
            symbol: "ruler"
            heading: qsTr("Navigation pane width")
            subtitle: qsTr("Width of the expanded category list")
            from: 200
            to: 360
            stepSize: 10
            value: navWidth.value || 240
            suffix: " px"
            onMoved: Settings.setValue("appearance.controlCenter.width", Math.round(value))
        }

        SwitchRow {
            highlightKey: "appearance.controlCenter.showProfile"
            heading: qsTr("Show the account card")
            subtitle: qsTr("User name and host name above the category list")
            symbol: "accounts"
            checked: (navProfile.value !== undefined) ? navProfile.value : true
            onToggled: Settings.setValue("appearance.controlCenter.showProfile", checked)
        }

        SwitchRow {
            highlightKey: "appearance.controlCenter.showSearch"
            heading: qsTr("Show the search box")
            subtitle: qsTr("Ctrl+F and / still work when it is hidden")
            symbol: "search"
            checked: (navSearch.value !== undefined) ? navSearch.value : true
            onToggled: Settings.setValue("appearance.controlCenter.showSearch", checked)
        }
    }

    SettingsGroup {
        title: qsTr("Hardware specifications")

        ValueRow {
            symbol: "laptop"
            heading: qsTr("Device model")
            subtitle: SystemInfo.deviceVendor
            valueText: SystemInfo.deviceModel
        }

        ValueRow {
            symbol: "cpu"
            heading: qsTr("Processor")
            subtitle: qsTr("CPU architecture and model")
            valueText: SystemInfo.cpuModel
        }

        ValueRow {
            symbol: "memory-stick"
            heading: qsTr("Installed memory (RAM)")
            subtitle: qsTr("System physical memory")
            valueText: SystemInfo.ramAmount
        }

        // Graphics Cards (Supports 1, 2, or 3+ GPUs)
        Repeater {
            model: SystemInfo.gpuList

            delegate: ValueRow {
                required property var model
                required property int index

                symbol: "circuit-board"
                heading: (SystemInfo.gpuList.length > 1) ? qsTr("Graphics (GPU %1)").arg(index + 1) : qsTr("Graphics acceleration")
                subtitle: model.isDiscrete ? qsTr("Dedicated discrete GPU") : qsTr("Integrated GPU")
                valueText: model.name + " (" + model.vram + ")"
            }
        }

        ValueRow {
            symbol: "binary"
            heading: qsTr("Firmware / BIOS")
            subtitle: qsTr("System UEFI firmware version")
            valueText: SystemInfo.biosVersion
        }
    }

    // ---- Software Specifications ----
    SettingsGroup {
        title: qsTr("Software specifications")

        ValueRow {
            symbol: "info"
            heading: qsTr("Operating system")
            subtitle: qsTr("Linux distribution release")
            valueText: SystemInfo.distro
        }

        ValueRow {
            symbol: "git-branch"
            heading: qsTr("Kernel version")
            subtitle: qsTr("Active running Linux kernel")
            valueText: SystemInfo.kernel
        }

        ValueRow {
            symbol: "layers"
            heading: qsTr("Window compositor")
            subtitle: qsTr("Wayland display server")
            valueText: SystemInfo.session
        }

        ValueRow {
            symbol: "clock"
            heading: qsTr("System uptime")
            subtitle: qsTr("Time since last system boot")
            valueText: SystemInfo.uptime
        }
    }

    // ---- Rename Hostname Popup ----
    Popup {
        id: renamePopup
        anchors.centerIn: Overlay.overlay
        width: 380
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            color: Theme.surfaceContainer
            radius: Theme.radiusCard
            border.color: Theme.primary
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 14

            Text {
                text: qsTr("Rename PC")
                color: "#ffffff"
                font.pixelSize: Theme.fsTitle
                font.weight: Font.Bold
            }

            Text {
                text: qsTr("Change your computer network hostname")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsCaption
            }

            GfTextField {
                Layout.fillWidth: true
                text: page.renameVal
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.renameVal = text.trim()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Item { Layout.fillWidth: true }

                GfButton {
                    text: qsTr("Cancel")
                    onClicked: renamePopup.close()
                }

                Rectangle {
                    implicitWidth: 90; implicitHeight: 34; radius: 6
                    color: page.renameVal.length > 0 ? Theme.primary : Theme.surfaceContainerHighest

                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Save")
                        color: page.renameVal.length > 0 ? "#1E1E1E" : Theme.onSurfaceVariantColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: page.renameVal.length > 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            SystemInfo.setHostName(page.renameVal);
                            renamePopup.close();
                        }
                    }
                }
            }
        }
    }
}
