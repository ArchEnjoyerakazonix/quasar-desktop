import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Automount policy")

        SwitchRow {
            heading: qsTr("Automatically mount removable media")
            subtitle: qsTr("Mount USB drives, flash cards and optical media upon insertion")
            symbol: "disc"
            checked: RemovableMediaModel.automountEnabled
            onToggled: RemovableMediaModel.automountEnabled = checked
        }

        SwitchRow {
            heading: qsTr("Open file manager after mounting")
            subtitle: qsTr("Launch the default file manager directly to the mounted folder")
            symbol: "folder"
            checked: RemovableMediaModel.openFolderOnMount
            onToggled: RemovableMediaModel.openFolderOnMount = checked
        }
    }

    SettingsGroup {
        title: qsTr("Detected storage devices (UDisks2)")

        Repeater {
            model: RemovableMediaModel.devices

            delegate: ExpanderRow {
                symbol: modelData.isRemovable ? "usb" : "hard-drive"
                heading: modelData.label + " (" + modelData.sizeGb + ")"
                subtitle: modelData.device + (modelData.isMounted ? (" \u00b7 " + modelData.mountPoint)
                                                                 : (" \u00b7 " + qsTr("Not mounted")))

                primary: StatusPill {
                    text: modelData.isMounted ? qsTr("Mounted") : qsTr("Idle")
                    tone: modelData.isMounted ? "success" : "neutral"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    GfButton {
                        visible: !modelData.isMounted
                        variant: "filled"
                        text: qsTr("Mount")
                        onClicked: RemovableMediaModel.mountDevice(modelData.path)
                    }

                    GfButton {
                        visible: modelData.isMounted
                        text: qsTr("Unmount")
                        onClicked: RemovableMediaModel.unmountDevice(modelData.path)
                    }

                    GfButton {
                        visible: modelData.isRemovable
                        icon.name: "eject"
                        text: qsTr("Eject safely")
                        onClicked: RemovableMediaModel.ejectDevice(modelData.path)
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        EmptyState {
            visible: RemovableMediaModel.devices.length === 0
            symbol: "usb"
            heading: qsTr("No storage devices detected")
            message: qsTr("Removable drives appear here as soon as they are plugged in.")
        }
    }
}
