import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // ---- Physical Drive Hero Card ----
    SettingsGroup {
        title: qsTr("Physical storage drive")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 140
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        implicitWidth: 44; implicitHeight: 44; radius: 22
                        color: Theme.surfaceContainerHighest
                        GfIcon {
                            anchors.centerIn: parent
                            name: "storage"
                            size: 22
                            color: Theme.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: qsTr("%1 — %2 GB").arg(StorageModel.physicalDriveName).arg(StorageModel.totalGb.toFixed(1))
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsTitle
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: qsTr("%1 GB used • %2 GB free").arg(StorageModel.usedGb.toFixed(1)).arg(StorageModel.freeGb.toFixed(1))
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                    }

                    Rectangle {
                        implicitWidth: 80; implicitHeight: 28; radius: 14
                        color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.15)
                        border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.3)
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: qsTr("%1% used").arg(Math.round(StorageModel.usedPercent))
                            color: Theme.primary
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                }

                // Total SSD bar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 10
                    radius: 5
                    color: Theme.surfaceContainerHighest
                    clip: true

                    Row {
                        anchors.fill: parent

                        // Root volume used
                        Rectangle {
                            width: parent.width * (StorageModel.rootUsedGb / (StorageModel.totalGb || 1.0))
                            height: parent.height
                            color: StorageModel.rootIsLowSpace ? Theme.warning : Theme.primary
                        }
                        // Home volume used
                        Rectangle {
                            width: parent.width * (StorageModel.homeUsedGb / (StorageModel.totalGb || 1.0))
                            height: parent.height
                            color: "#38BDF8"
                        }
                    }
                }

                // Legend
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    Row {
                        spacing: 6
                        Rectangle { width: 8; height: 8; radius: 4; color: StorageModel.rootIsLowSpace ? Theme.warning : Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: qsTr("Root Volume (/) — %1 GB").arg(StorageModel.rootUsedGb.toFixed(1)); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                    }
                    Row {
                        spacing: 6
                        Rectangle { width: 8; height: 8; radius: 4; color: "#38BDF8"; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: qsTr("Home Volume (/home) — %1 GB").arg(StorageModel.homeUsedGb.toFixed(1)); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        // Пустое поле значит «не знаем», и говорим это словами,
                        // а не молчаливым «•» между двумя пустотами.
                        text: {
                            const parts = []
                            if (StorageModel.driveHealthStr.length > 0)
                                parts.push(StorageModel.driveHealthStr)
                            if (StorageModel.driveTempStr.length > 0)
                                parts.push(StorageModel.driveTempStr)
                            return parts.length > 0
                                ? parts.join(" • ")
                                : qsTr("SMART needs administrator rights")
                        }
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    // ---- Partitions & Volumes (Local Mount Points) ----
    SettingsGroup {
        title: qsTr("Partitions & mount points")

        // Root Partition (/)
        SettingRow {
            symbol: "system"
            heading: qsTr("System Root (/)")
            subtitle: qsTr("%1 GB / %2 GB used • System binaries, packages & OS modules").arg(StorageModel.rootUsedGb.toFixed(1)).arg(StorageModel.rootTotalGb.toFixed(1))
            interactive: true
            onClicked: Nav.navigate("system/storage/temp")

            RowLayout {
                spacing: 10
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: 12

                Rectangle {
                    visible: StorageModel.rootIsLowSpace
                    implicitWidth: 105; implicitHeight: 24; radius: 12
                    color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.15)
                    border.color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.4)
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("⚠️ Low space (%1%)").arg(StorageModel.rootUsedPercent)
                        color: Theme.warning
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    implicitWidth: 100; implicitHeight: 6; radius: 3
                    color: Theme.surfaceContainerHighest
                    clip: true
                    Rectangle {
                        width: parent.width * Math.min(1.0, (StorageModel.rootUsedGb / (StorageModel.rootTotalGb || 1.0)))
                        height: parent.height
                        radius: 3
                        color: StorageModel.rootIsLowSpace ? Theme.warning : Theme.primary
                    }
                }
            }

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // Home Partition (/home)
        SettingRow {
            symbol: "folder"
            heading: qsTr("User Home (/home)")
            subtitle: qsTr("%1 GB / %2 GB used • User documents, media, downloads & Flatpaks").arg(StorageModel.homeUsedGb.toFixed(1)).arg(StorageModel.homeTotalGb.toFixed(1))
            interactive: true
            onClicked: Nav.navigate("system/storage/apps")

            RowLayout {
                spacing: 10
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: 12

                Rectangle {
                    implicitWidth: 65; implicitHeight: 24; radius: 12
                    color: Qt.rgba(0.22, 0.74, 0.97, 0.15)
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("%1% used").arg(StorageModel.homeUsedPercent)
                        color: "#38BDF8"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    implicitWidth: 100; implicitHeight: 6; radius: 3
                    color: Theme.surfaceContainerHighest
                    clip: true
                    Rectangle {
                        width: parent.width * Math.min(1.0, (StorageModel.homeUsedGb / (StorageModel.homeTotalGb || 1.0)))
                        height: parent.height
                        radius: 3
                        color: "#38BDF8"
                    }
                }
            }

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }
    }

    // ---- Storage Breakdown Cards ----
    SettingsGroup {
        title: qsTr("Storage breakdown")

        // Installed Apps
        SettingRow {
            symbol: "apps"
            heading: qsTr("Installed apps")
            subtitle: qsTr("%1 GB • Pacman native packages and Flatpaks").arg(StorageModel.appsGb.toFixed(1))
            interactive: true
            onClicked: Nav.navigate("system/storage/apps")

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // Temporary Files
        SettingRow {
            symbol: "storage"
            heading: qsTr("Temporary files")
            subtitle: qsTr("%1 GB • Pacman cache, system logs & thumbnails").arg(StorageModel.tempGb.toFixed(1))
            interactive: true
            onClicked: Nav.navigate("system/storage/temp")

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // Orphan Packages & Cleanable Space
        SettingRow {
            symbol: "sparkles"
            heading: qsTr("Orphaned packages & unused")
            subtitle: qsTr("%1 GB • Cleanable unneeded dependencies").arg(StorageModel.orphansGb.toFixed(2))
            interactive: true
            onClicked: Nav.navigate("system/storage/cleanup")

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // User Data & Documents
        SettingRow {
            symbol: "folder"
            heading: qsTr("User documents & media")
            subtitle: qsTr("%1 GB • Home directory, downloads, music & pictures").arg(StorageModel.userGb.toFixed(1))
            interactive: true
            onClicked: Nav.navigate("system/storage/cleanup")

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // System & Linux kernel
        SettingRow {
            symbol: "system"
            heading: qsTr("System & Linux kernel")
            subtitle: qsTr("%1 GB • Operating system core in /usr and /boot").arg(StorageModel.systemGb.toFixed(1))
            interactive: false
        }
    }

    // ---- Cloud & Network Storage ----
    SettingsGroup {
        visible: StorageModel.cloudDrives.length > 0
        title: qsTr("Cloud & network storage")

        Repeater {
            model: StorageModel.cloudDrives

            delegate: SettingRow {
                required property var model
                required property int index

                symbol: "folder"
                heading: model.name
                subtitle: qsTr("%1 used of %2 • %3 on %4").arg(model.used).arg(model.size).arg(model.usePercent).arg(model.mountpoint)
                interactive: false

                Rectangle {
                    implicitWidth: 80; implicitHeight: 24; radius: 12
                    color: Qt.rgba(0.22, 0.74, 0.97, 0.15)
                    Layout.rightMargin: 16
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Cloud Fuse")
                        color: "#38BDF8"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    // ---- Storage Management ----
    SettingsGroup {
        title: qsTr("Storage management")

        // Storage Sense
        SettingRow {
            symbol: "sliders"
            heading: qsTr("Storage Sense")
            subtitle: qsTr("Automatically free up space, delete temp files, and manage cache")
            interactive: true
            onClicked: Nav.navigate("system/storage/sense")

            GfSwitch {
                checked: StorageModel.storageSenseEnabled
                onToggled: StorageModel.setStorageSenseEnabled(checked)
                Layout.rightMargin: 10
            }

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // Cleanup Recommendations
        SettingRow {
            symbol: "sparkles"
            heading: qsTr("Cleanup recommendations")
            subtitle: qsTr("Over %1 GB of storage available to reclaim").arg(StorageModel.totalReclaimableGb.toFixed(1))
            interactive: true
            onClicked: Nav.navigate("system/storage/cleanup")

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }

        // Advanced Storage Settings (Disks & Volumes / Storage Spaces)
        SettingRow {
            symbol: "storage"
            heading: qsTr("Advanced storage settings")
            subtitle: qsTr("Physical NVMe/SATA drives, partitions, mount points and SMART health")
            interactive: true
            onClicked: Nav.navigate("system/storage/disks")

            Text {
                text: "›"
                color: Theme.onSurfaceVariantColor
                font.pixelSize: 20
                Layout.rightMargin: 16
            }
        }
    }
}
