import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Startup applications")

        SettingRow {
            symbol: "rocket"
            heading: qsTr("Apps that start when you sign in")
            subtitle: qsTr("Entries live in ~/.config/autostart; system-wide entries are only switched off, never edited")

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    variant: "filled"
                    text: qsTr("Add app")
                    icon.name: "plus"
                    onClicked: addDialog.open()
                }

                GfButton {
                    text: qsTr("Refresh")
                    icon.name: "refresh-cw"
                    onClicked: AutostartModel.refresh()
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Configured entries")

        Repeater {
            model: AutostartModel

            delegate: SettingRow {
                required property string appId
                required property string name
                required property bool entryEnabled

                symbol: "rocket"
                heading: name
                subtitle: appId

                trailing: RowLayout {
                    spacing: 10

                    GfButton {
                        variant: "danger"
                        text: qsTr("Remove")
                        onClicked: AutostartModel.removeApplication(appId)
                    }

                    GfSwitch {
                        checked: entryEnabled
                        onToggled: AutostartModel.setEnabled(appId, checked)
                    }
                }
            }
        }

        EmptyState {
            visible: AutostartModel.count === 0
            symbol: "rocket"
            heading: qsTr("Nothing starts automatically")
            message: qsTr("Add an application and it will launch the next time you sign in.")
        }
    }

    Dialog {
        id: addDialog
        title: qsTr("Add a startup application")
        modal: true
        anchors.centerIn: Overlay.overlay
        width: 420
        standardButtons: Dialog.Cancel

        onOpened: {
            filter.text = ""
            appList.model = AutostartModel.candidates()
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            GfTextField {
                id: filter
                Layout.fillWidth: true
                symbol: "search"
                placeholderText: qsTr("Search applications")
            }

            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.preferredHeight: 300
                clip: true
                spacing: 2
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: ItemDelegate {
                    required property var modelData
                    width: ListView.view.width
                    height: visible ? 36 : 0
                    visible: filter.text.length === 0
                             || modelData.name.toLowerCase().indexOf(filter.text.toLowerCase()) !== -1

                    onClicked: {
                        AutostartModel.addApplication(modelData.id)
                        addDialog.close()
                    }

                    background: Rectangle {
                        radius: 6
                        color: parent.hovered ? Theme.hoverLayer : "transparent"
                    }

                    contentItem: Text {
                        text: modelData.name
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsBody
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        leftPadding: 8
                    }
                }
            }
        }
    }

    Connections {
        target: AutostartModel
        function onOperationResult(success, message) {
            Settings.showMessage(message, !success)
        }
    }
}
