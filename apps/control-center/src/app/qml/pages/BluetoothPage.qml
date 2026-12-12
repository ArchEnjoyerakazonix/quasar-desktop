import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Bluetooth adapter")

        SwitchRow {
            heading: qsTr("Bluetooth power")
            subtitle: BluetoothModel.adapterAddress.length > 0 ? (BluetoothModel.adapterName + " (" + BluetoothModel.adapterAddress + ")") : qsTr("No Bluetooth controller detected")
            symbol: "bluetooth"
            checked: BluetoothModel.powered
            onToggled: BluetoothModel.powered = checked
        }

        SwitchRow {
            visible: BluetoothModel.powered
            heading: qsTr("Pairable")
            subtitle: qsTr("Allow nearby devices to find and initiate pairing with this PC")
            symbol: "share-2"
            checked: BluetoothModel.pairable
            onToggled: BluetoothModel.pairable = checked
        }

        SettingRow {
            visible: BluetoothModel.powered
            symbol: "refresh-cw"
            heading: BluetoothModel.discovering ? qsTr("Scanning for nearby devices...") : qsTr("Discover devices")
            subtitle: qsTr("Search for Bluetooth headphones, keyboards, mice, and gamepads")

            trailing: GfButton {
                text: BluetoothModel.discovering ? qsTr("Stop scanning") : qsTr("Scan")
                onClicked: {
                    if (BluetoothModel.discovering)
                        BluetoothModel.stopDiscovery()
                    else
                        BluetoothModel.startDiscovery()
                }
            }
        }
    }

    function mapBtIcon(icon) {
        if (!icon) return "bluetooth"
        if (icon.indexOf("headphone") !== -1 || icon.indexOf("audio") !== -1) return "headphones"
        if (icon.indexOf("game") !== -1 || icon.indexOf("controller") !== -1) return "gamepad-2"
        if (icon.indexOf("keyboard") !== -1) return "keyboard"
        if (icon.indexOf("mouse") !== -1) return "mouse"
        if (icon.indexOf("phone") !== -1) return "smartphone"
        return "bluetooth"
    }

    SettingsGroup {
        title: qsTr("Paired and discovered devices")

        Repeater {
            model: BluetoothModel.devices

            delegate: SettingRow {
                symbol: page.mapBtIcon(modelData.icon)
                heading: modelData.name
                subtitle: modelData.address + (modelData.connected ? (" • " + qsTr("Connected")) : (modelData.paired ? (" • " + qsTr("Paired")) : ""))

                trailing: RowLayout {
                    spacing: 8

                    GfButton {
                        variant: "danger"
                        visible: modelData.connected
                        text: qsTr("Disconnect")
                        onClicked: BluetoothModel.disconnectDevice(modelData.address)
                    }

                    GfButton {
                        variant: "filled"
                        visible: !modelData.connected && modelData.paired
                        text: qsTr("Connect")
                        onClicked: BluetoothModel.connectDevice(modelData.address)
                    }

                    GfButton {
                        variant: "filled"
                        visible: !modelData.paired
                        text: qsTr("Pair")
                        onClicked: BluetoothModel.pairDevice(modelData.address)
                    }

                    IconButton {
                        symbol: "trash-2"
                        tooltip: qsTr("Remove device")
                        onClicked: BluetoothModel.removeDevice(modelData.address)
                    }
                }
            }
        }

        Item {
            visible: BluetoothModel.devices.length === 0
            Layout.fillWidth: true
            implicitHeight: 60

            Text {
                anchors.centerIn: parent
                text: BluetoothModel.powered ? qsTr("No devices found yet. Click Scan to search.") : qsTr("Bluetooth is turned off.")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsBody
            }
        }
    }
}
