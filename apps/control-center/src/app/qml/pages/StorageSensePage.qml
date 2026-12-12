import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Automatic space management")

        SwitchRow {
            symbol: "sliders"
            heading: qsTr("Storage Sense")
            subtitle: qsTr("Automatically free up space when disk space is low by removing unneeded files")
            checked: StorageModel.storageSenseEnabled
            onToggled: StorageModel.setStorageSenseEnabled(checked)
        }
    }

    SettingsGroup {
        title: qsTr("Cleanup schedule & triggers")

        ComboBoxRow {
            symbol: "motion"
            heading: qsTr("Run Storage Sense")
            subtitle: qsTr("When to automatically execute background cleanup")
            model: [
                qsTr("During low free disk space (default)"),
                qsTr("Every day"),
                qsTr("Every week"),
                qsTr("Every month")
            ]
            currentIndex: StorageModel.storageSenseSchedule
            onActivated: (index) => StorageModel.setStorageSenseSchedule(index)
        }

        ComboBoxRow {
            symbol: "storage"
            heading: qsTr("Delete files in Recycle Bin")
            subtitle: qsTr("Permanently delete items in Trash if they have been there for longer than")
            model: [
                qsTr("Never"),
                qsTr("1 day"),
                qsTr("14 days"),
                qsTr("30 days"),
                qsTr("60 days")
            ]
            currentIndex: 3
            onActivated: (index) => {
                const days = [0, 1, 14, 30, 60];
                StorageModel.setStorageSenseTrashDays(days[index]);
            }
        }
    }

    SettingsGroup {
        title: qsTr("Free up space now")

        SettingRow {
            symbol: "sparkles"
            heading: qsTr("Run Storage Sense now")
            subtitle: qsTr("Immediately clean package cache, thumbnail cache, and journal logs")
            interactive: true
            onClicked: StorageModel.cleanSelectedTemp(true, true, true, false)

            Rectangle {
                implicitWidth: 100; implicitHeight: 32; radius: 16
                color: Theme.primary
                Layout.rightMargin: 16

                Text {
                    anchors.centerIn: parent
                    text: qsTr("Run now")
                    color: "#1E1E1E"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
