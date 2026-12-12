import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    property string selectedSsid: ""
    property string wifiPassword: ""

    Component.onCompleted: NetworkModel.refreshSavedNetworks()

    SettingsGroup {
        title: qsTr("Wi-Fi hardware")

        SwitchRow {
            heading: qsTr("Wi-Fi radio")
            subtitle: NetworkModel.wifiEnabled ? (NetworkModel.activeSsid.length > 0 ? (qsTr("Connected to ") + NetworkModel.activeSsid) : qsTr("Enabled, not connected")) : qsTr("Wi-Fi adapter is turned off")
            symbol: "wifi"
            checked: NetworkModel.wifiEnabled
            onToggled: NetworkModel.wifiEnabled = checked
        }

        SettingRow {
            visible: NetworkModel.wifiEnabled
            symbol: "refresh-cw"
            heading: NetworkModel.scanning ? qsTr("Scanning wireless networks...") : qsTr("Available networks")
            subtitle: qsTr("Detect nearby 2.4 GHz and 5 GHz access points")

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Scan")
                icon.name: "refresh-cw"
                enabled: !NetworkModel.scanning
                onClicked: NetworkModel.refresh()
            }
        }
    }

    SettingsGroup {
        visible: NetworkModel.wifiEnabled
        title: qsTr("Wireless networks")

        Repeater {
            model: NetworkModel

            delegate: SettingRow {
                symbol: model.active ? "check-circle" : (model.security && model.security.indexOf("WPA") !== -1 ? "lock" : "wifi")
                heading: model.ssid + (model.active ? (" • " + qsTr("Connected")) : "")
                subtitle: (model.security || qsTr("Open")) + " • " + model.signal + "% " + qsTr("signal")

                trailing: RowLayout {
                    spacing: 8

                    GfButton {
                        variant: "danger"
                        visible: model.active
                        text: qsTr("Disconnect")
                        onClicked: NetworkModel.disconnectNetwork(model.ssid)
                    }

                    GfButton {
                        variant: "filled"
                        visible: !model.active
                        text: qsTr("Connect")
                        onClicked: {
                            page.selectedSsid = model.ssid
                            if (model.security && model.security !== "--" && model.security.length > 0) {
                                passwordDialog.open()
                            } else {
                                NetworkModel.connectToNetwork(model.ssid)
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        visible: NetworkModel.wifiEnabled
        title: qsTr("Saved networks")

        Repeater {
            model: NetworkModel.savedNetworks

            delegate: ExpanderRow {
                symbol: modelData.active ? "check-circle" : "wifi"
                heading: modelData.name
                subtitle: modelData.autoconnect ? qsTr("Connects automatically when in range")
                                                : qsTr("Only connects when you ask")

                primary: StatusPill {
                    visible: modelData.active
                    text: qsTr("Connected")
                    tone: "success"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    SwitchRow {
                        Layout.fillWidth: true
                        heading: qsTr("Connect automatically")
                        subtitle: qsTr("Join this network whenever it is in range")
                        symbol: "refresh-cw"
                        checked: modelData.autoconnect
                        onToggled: NetworkModel.setAutoconnect(modelData.name, checked)
                    }

                    GfButton {
                        variant: "danger"
                        text: qsTr("Forget")
                        onClicked: NetworkModel.forgetNetwork(modelData.name)
                    }
                }
            }
        }

        EmptyState {
            visible: NetworkModel.savedNetworks.length === 0
            symbol: "wifi"
            heading: qsTr("No saved networks")
            message: qsTr("Networks you connect to are remembered here.")
        }

        SettingRow {
            symbol: "eye"
            heading: qsTr("Hidden network")
            subtitle: qsTr("Join a network that does not broadcast its name")

            trailing: GfButton {
                text: qsTr("Connect…")
                onClicked: { hiddenSsid.text = ""; hiddenPass.text = ""; hiddenDialog.open() }
            }
        }
    }

    Dialog {
        id: hiddenDialog
        title: qsTr("Connect to a hidden network")
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: NetworkModel.connectToHidden(hiddenSsid.text.trim(), hiddenPass.text)

        ColumnLayout {
            spacing: 10

            GfTextField {
                id: hiddenSsid
                Layout.preferredWidth: 280
                placeholderText: qsTr("Network name (SSID)")
            }

            GfTextField {
                id: hiddenPass
                Layout.preferredWidth: 280
                echoMode: TextInput.Password
                placeholderText: qsTr("Password (leave empty if open)")
            }
        }
    }

    Connections {
        target: NetworkModel
        function onConnectionResult(ssid, success, message) {
            Settings.showMessage(message, !success)
        }
    }

    Dialog {
        id: passwordDialog
        title: qsTr("Connect to ") + page.selectedSsid
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent

        ColumnLayout {
            spacing: 12

            Text {
                text: qsTr("Enter the Wi-Fi security key:")
                color: Theme.onSurfaceColor
                font.pixelSize: Theme.fsBody
            }

            GfTextField {
                id: passField
                echoMode: TextInput.Password
                placeholderText: qsTr("Password")
                Layout.preferredWidth: 260
            }
        }

        onAccepted: {
            NetworkModel.connectToNetwork(page.selectedSsid, passField.text)
            passField.text = ""
        }
    }
}
