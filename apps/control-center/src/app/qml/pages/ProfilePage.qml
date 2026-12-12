import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    FileDialog {
        id: avatarDialog
        title: qsTr("Select Avatar Image")
        nameFilters: ["Images (*.png *.jpg *.jpeg *.svg)"]
        onAccepted: ProfileModel.setAvatar(selectedFile)
    }

    SettingsGroup {
        title: qsTr("User Profile")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 140
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            RowLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 20

                Rectangle {
                    implicitWidth: 80
                    implicitHeight: 80
                    radius: 40
                    color: Theme.surfaceContainerHighest
                    border.color: Theme.primary
                    border.width: 2
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: ProfileModel.avatarPath !== "" ? "file://" + ProfileModel.avatarPath : ""
                        visible: ProfileModel.avatarPath !== ""
                        fillMode: Image.PreserveAspectCrop
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: ProfileModel.avatarPath === ""
                        text: ProfileModel.username.length > 0 ? ProfileModel.username.substring(0, 1).toUpperCase() : "U"
                        color: Theme.primary
                        font.pixelSize: 32
                        font.bold: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: ProfileModel.realName !== "" ? ProfileModel.realName : ProfileModel.username
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsTitle
                        font.bold: true
                    }

                    Text {
                        text: "@" + ProfileModel.username + " · " + ProfileModel.hostName
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                    }

                    Text {
                        text: qsTr("Home: %1 · Shell: %2").arg(ProfileModel.homeDir).arg(ProfileModel.shell)
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: 11
                    }
                }

                GfButton {
                    text: qsTr("Change Avatar...")
                    onClicked: avatarDialog.open()
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Display Details")

        SettingRow {
            symbol: "user"
            heading: qsTr("Full Name")
            subtitle: qsTr("Real name displayed on system greeters and lock screen")

            trailing: RowLayout {
                spacing: 8

                GfTextField {
                    id: realNameEdit
                    text: ProfileModel.realName
                    Layout.preferredWidth: 200
                }

                GfButton {
                    variant: "filled"
                    text: qsTr("Save")
                    onClicked: ProfileModel.setRealName(realNameEdit.text)
                }
            }
        }
    }
}
