import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Wired connections")

        SettingRow {
            symbol: "cable"
            heading: qsTr("Ethernet adapters")
            subtitle: qsTr("Link state and IP configuration of each wired interface")

            trailing: GfButton {
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: NetworkModel.refreshWired()
            }
        }

        Repeater {
            model: NetworkModel.wiredInterfaces

            delegate: ExpanderRow {
                id: adapter

                property var ipConfig: ({})

                symbol: "cable"
                heading: modelData.device + (modelData.connection.length > 0
                                             ? (" · " + modelData.connection) : "")
                subtitle: modelData.connected ? qsTr("Connected · %1").arg(modelData.state)
                                              : qsTr("Not connected · %1").arg(modelData.state)

                onExpandedChanged: if (expanded && modelData.connection.length > 0)
                                       adapter.ipConfig = NetworkModel.ipConfiguration(modelData.connection)

                primary: StatusPill {
                    text: modelData.connected ? qsTr("Active") : qsTr("Unplugged")
                    tone: modelData.connected ? "success" : "neutral"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        visible: modelData.connection.length === 0
                        text: qsTr("This interface has no NetworkManager profile yet, so there is nothing to configure.")
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        visible: modelData.connection.length > 0
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: qsTr("IPv4")
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.DemiBold
                        }

                        GfComboBox {
                            id: methodCombo
                            Layout.preferredWidth: 200
                            model: [qsTr("Automatic (DHCP)"), qsTr("Manual")]
                            currentIndex: adapter.ipConfig.ipv4Method === "manual" ? 1 : 0
                        }

                        Text {
                            text: qsTr("IPv6: %1").arg(adapter.ipConfig.ipv6Method || qsTr("automatic"))
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }

                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        visible: modelData.connection.length > 0 && methodCombo.currentIndex === 1
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 8

                        Text {
                            text: qsTr("Address")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                        GfTextField {
                            id: addressField
                            Layout.fillWidth: true
                            placeholderText: "192.168.1.50/24"
                            text: adapter.ipConfig.ipv4Address || ""
                        }

                        Text {
                            text: qsTr("Gateway")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                        GfTextField {
                            id: gatewayField
                            Layout.fillWidth: true
                            placeholderText: "192.168.1.1"
                            text: adapter.ipConfig.ipv4Gateway || ""
                        }

                        Text {
                            text: qsTr("DNS")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                        GfTextField {
                            id: dnsField
                            Layout.fillWidth: true
                            placeholderText: "1.1.1.1,9.9.9.9"
                            text: adapter.ipConfig.ipv4Dns || ""
                        }
                    }

                    RowLayout {
                        visible: modelData.connection.length > 0
                        Layout.fillWidth: true
                        spacing: 8

                        GfButton {
                            variant: "filled"
                            text: qsTr("Apply")
                            onClicked: {
                                if (methodCombo.currentIndex === 1) {
                                    NetworkModel.setIpv4Manual(modelData.connection,
                                                               addressField.text.trim(),
                                                               gatewayField.text.trim(),
                                                               dnsField.text.trim())
                                } else {
                                    NetworkModel.setIpv4Automatic(modelData.connection)
                                }
                                adapter.ipConfig = NetworkModel.ipConfiguration(modelData.connection)
                            }
                        }

                        Text {
                            text: qsTr("Changes apply the next time the interface comes up")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsSmall
                        }

                        Item { Layout.fillWidth: true }
                    }
                }
            }
        }

        EmptyState {
            visible: NetworkModel.wiredInterfaces.length === 0
            symbol: "cable"
            heading: qsTr("No wired adapters detected")
            message: qsTr("Connect an Ethernet cable or a USB network adapter.")
        }
    }

    Component.onCompleted: NetworkModel.refreshWired()

    Connections {
        target: NetworkModel
        function onConnectionResult(ssid, success, message) {
            Settings.showMessage(message, !success)
        }
    }
}
