import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Reset Quasar to Defaults")

        SettingRow {
            symbol: "rotate-ccw"
            heading: qsTr("Reset Quasar Preferences")
            subtitle: qsTr("Safely purge user layer ~/.config/quasar/settings.json and revert to built-in vendor defaults")

            trailing: GfButton {
                          variant: "danger"
                text: qsTr("Reset Preferences...")
                onClicked: confirmDialog.open()
            }
        }
    }

    SettingsGroup {
        title: qsTr("Sectional Defaults")

        Repeater {
            model: ResetCoordinator.resetTargets

            delegate: SettingRow {
                symbol: "refresh-cw"
                heading: modelData.title
                subtitle: modelData.description

                trailing: GfButton {
                              variant: "danger"
                    text: qsTr("Reset")
                    onClicked: {
                        sectionDialog.sectionId = modelData.id
                        sectionDialog.sectionTitle = modelData.title
                        sectionDialog.sectionDescription = modelData.description
                        sectionDialog.open()
                    }
                }
            }
        }
    }

    Dialog {
        id: confirmDialog
        title: qsTr("Reset Quasar Preferences?")
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: Overlay.overlay
        modal: true

        Text {
            text: qsTr("This will revert all your customized themes, gaps, wallpaper settings, and shortcuts to vendor defaults. System files and application data will not be affected.")
            color: Theme.onSurfaceColor
            wrapMode: Text.WordWrap
            width: 320
        }

        onAccepted: ResetCoordinator.resetAllQuasarPreferences()
    }

    Dialog {
        id: sectionDialog

        property string sectionId: ""
        property string sectionTitle: ""
        property string sectionDescription: ""

        title: qsTr("Reset \u201c%1\u201d?").arg(sectionTitle)
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: Overlay.overlay
        modal: true

        Text {
            text: qsTr("%1\n\nOnly settings owned by Quasar are reverted to their defaults. Files belonging to the system or to other applications are left untouched.")
                  .arg(sectionDialog.sectionDescription)
            color: Theme.onSurfaceColor
            wrapMode: Text.WordWrap
            width: 320
        }

        onAccepted: ResetCoordinator.resetSection(sectionDialog.sectionId)
    }
}
