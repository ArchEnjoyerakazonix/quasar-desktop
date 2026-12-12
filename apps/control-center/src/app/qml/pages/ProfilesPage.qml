import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Configuration profiles")

        SettingRow {
            symbol: "layers"
            heading: qsTr("Snapshots of your whole configuration")
            subtitle: qsTr("Save what you have now, try something else, and come back to it in one step")

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    variant: "filled"
                    text: qsTr("Save current")
                    icon.name: "plus"
                    onClicked: { nameField.text = ""; saveDialog.open() }
                }

                GfButton {
                    text: qsTr("Import…")
                    onClicked: importDialog.open()
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Saved profiles")

        Repeater {
            model: ProfilesModel.profiles

            delegate: ExpanderRow {
                symbol: modelData.icon
                heading: modelData.name
                subtitle: modelData.description

                primary: RowLayout {
                    spacing: 8

                    StatusPill {
                        visible: modelData.isActive
                        text: qsTr("Active")
                        tone: "accent"
                    }

                    GfButton {
                        variant: "filled"
                        visible: !modelData.isActive
                        text: qsTr("Apply")
                        onClicked: ProfilesModel.switchProfile(modelData.id)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    GfButton {
                        text: qsTr("Rename…")
                        onClicked: {
                            renameDialog.profileId = modelData.id
                            renameField.text = modelData.name
                            renameDialog.open()
                        }
                    }

                    GfButton {
                        text: qsTr("Export…")
                        onClicked: {
                            exportDialog.profileId = modelData.id
                            exportDialog.selectedFile = "file://" + modelData.id + ".json"
                            exportDialog.open()
                        }
                    }

                    GfButton {
                        variant: "danger"
                        text: qsTr("Delete")
                        onClicked: {
                            deleteDialog.profileId = modelData.id
                            deleteDialog.profileName = modelData.name
                            deleteDialog.open()
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        EmptyState {
            visible: ProfilesModel.profiles.length === 0
            symbol: "layers"
            heading: qsTr("No profiles saved yet")
            message: qsTr("“Save current” takes a snapshot of every setting you have changed.")
        }
    }

    Dialog {
        id: saveDialog
        title: qsTr("Save current configuration")
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: ProfilesModel.saveCurrentAs(nameField.text)

        GfTextField {
            id: nameField
            width: 300
            placeholderText: qsTr("Profile name")
        }
    }

    Dialog {
        id: renameDialog
        property string profileId: ""
        title: qsTr("Rename profile")
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: ProfilesModel.renameProfile(renameDialog.profileId, renameField.text)

        GfTextField {
            id: renameField
            width: 300
        }
    }

    Dialog {
        id: deleteDialog
        property string profileId: ""
        property string profileName: ""
        title: qsTr("Delete “%1”?").arg(deleteDialog.profileName)
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: ProfilesModel.deleteProfile(deleteDialog.profileId)

        Text {
            width: 320
            wrapMode: Text.WordWrap
            color: Theme.onSurfaceColor
            text: qsTr("The snapshot file is removed. Your current settings are not changed.")
        }
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import a profile")
        nameFilters: ["JSON files (*.json)"]
        onAccepted: ProfilesModel.importProfile(selectedFile)
    }

    FileDialog {
        id: exportDialog
        property string profileId: ""
        title: qsTr("Export profile")
        fileMode: FileDialog.SaveFile
        nameFilters: ["JSON files (*.json)"]
        onAccepted: ProfilesModel.exportProfile(exportDialog.profileId, selectedFile)
    }

    Connections {
        target: ProfilesModel
        function onProfileSwitched(success, message) {
            Settings.showMessage(message, !success)
        }
    }
}
