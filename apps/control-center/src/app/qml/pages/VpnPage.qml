import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // I5: refresh real kill switch state from nftables ruleset on load
    Component.onCompleted: {
        NetworkModel.refreshKillSwitchState()
        NetworkModel.refreshVpn()
    }

    // Show kill switch operation result as a transient banner
    property string statusMessage: ""
    property bool statusIsError: false

    Connections {
        target: NetworkModel
        function onKillSwitchResult(success, message) {
            page.statusMessage = message
            page.statusIsError = !success
            statusClearTimer.restart()
        }
    }

    Timer {
        id: statusClearTimer
        interval: 4000
        onTriggered: page.statusMessage = ""
    }

    // Status banner
    Rectangle {
        visible: page.statusMessage !== ""
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 8
        color: page.statusIsError ? "#3BCC2020" : "#3B20CC60"

        Text {
            anchors.centerIn: parent
            text: page.statusMessage
            color: page.statusIsError ? "#FF6B6B" : "#6BFFAA"
            font.pixelSize: Theme.fsBody
        }
    }

    SettingsGroup {
        title: qsTr("VPN Kill Switch")

        SwitchRow {
            heading: qsTr("Kill Switch")
            // I5: reflect actual ruleset state, not stored bool
            subtitle: NetworkModel.killSwitchActive
                ? qsTr("Active — all non-VPN traffic is dropped (nftables: quasar_ks)")
                    + (NetworkModel.vpnInterface !== "" ? qsTr(" · via %1").arg(NetworkModel.vpnInterface) : "")
                : qsTr("Inactive — block all traffic if VPN drops unexpectedly")
            symbol: "shield"
            checked: NetworkModel.killSwitchActive
            onToggled: NetworkModel.vpnKillSwitch = checked
        }

        SettingRow {
            symbol: "info"
            heading: qsTr("Kill Switch Status")
            subtitle: NetworkModel.killSwitchActive
                ? qsTr("nftables table quasar_ks is active")
                : qsTr("No kill switch rules in ruleset")

            trailing: GfButton {
                text: qsTr("Verify")
                onClicked: NetworkModel.refreshKillSwitchState()
            }
        }
    }

    SettingsGroup {
        title: qsTr("VPN Connections (WireGuard & OpenVPN)")

        SettingRow {
            symbol: "refresh-cw"
            heading: qsTr("NetworkManager VPN tunnels")
            subtitle: NetworkModel.hasActiveVpn
                ? qsTr("VPN tunnel is actively connected")
                : qsTr("No active VPN tunnels")

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: NetworkModel.refreshVpn()
            }
        }

        Repeater {
            model: NetworkModel.vpnConnections

            delegate: SettingRow {
                symbol: "shield"
                heading: modelData.name + " (" + modelData.type + ")"
                subtitle: qsTr("Active on device ") + modelData.device

                trailing: GfButton {
                              variant: "danger"
                    text: qsTr("Disconnect")
                    onClicked: NetworkModel.toggleVpn(modelData.name, false)
                }
            }
        }

        Item {
            visible: NetworkModel.vpnConnections.length === 0
            Layout.fillWidth: true
            implicitHeight: 60

            Text {
                anchors.centerIn: parent
                text: qsTr("No active VPN connections found in NetworkManager.")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsBody
            }
        }
    }
}
