import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Input method engine")

        // Nothing to configure when the daemon is not installed at all (I12).
        SettingRow {
            visible: !ImeModel.daemonInstalled
            symbol: "keyboard"
            heading: qsTr("No input method engine installed")
            subtitle: qsTr("Install fcitx5 to type in languages that need composition, such as Chinese, Japanese or Korean.")
        }

        SettingRow {
            visible: ImeModel.daemonInstalled
            symbol: "keyboard"
            heading: qsTr("Daemon: %1").arg(ImeModel.daemonName)
            subtitle: ImeModel.isRunning
                      ? qsTr("Running · input method group “%1”").arg(ImeModel.currentGroup)
                      : qsTr("Not running — composition input is unavailable")

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    text: qsTr("Restart")
                    enabled: ImeModel.isRunning
                    onClicked: ImeModel.restartDaemon()
                }

                GfButton {
                    text: ImeModel.isRunning ? qsTr("Stop") : qsTr("Start")
                    onClicked: ImeModel.toggleDaemon(!ImeModel.isRunning)
                }
            }
        }
    }

    SettingsGroup {
        visible: ImeModel.isRunning
        title: qsTr("Input methods in this group")

        Repeater {
            model: ImeModel.availableInputMethods

            delegate: SettingRow {
                symbol: modelData.isCurrent ? "check-circle" : "globe"
                heading: modelData.nativeName.length > 0 && modelData.nativeName !== modelData.name
                         ? qsTr("%1 (%2)").arg(modelData.name).arg(modelData.nativeName)
                         : modelData.name
                subtitle: modelData.layout.length > 0
                          ? qsTr("%1 · keyboard layout %2").arg(modelData.id).arg(modelData.layout)
                          : modelData.id

                trailing: GfButton {
                    text: modelData.isCurrent ? qsTr("In use") : qsTr("Use")
                    enabled: !modelData.isCurrent
                    onClicked: ImeModel.setCurrentInputMethod(modelData.id)
                }
            }
        }

        SettingRow {
            visible: ImeModel.availableInputMethods.length === 0
            symbol: "alert-circle"
            heading: qsTr("No input methods enabled")
            subtitle: qsTr("Add one in the fcitx5 configuration tool to make it available here.")
        }
    }

    Connections {
        target: ImeModel
        function onOperationResult(success, message) {
            Settings.showMessage(message, !success)
        }
    }
}
