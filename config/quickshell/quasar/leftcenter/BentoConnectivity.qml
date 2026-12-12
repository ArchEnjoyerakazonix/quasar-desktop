pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * BentoConnectivity.qml — 2-column modular cards for Wi-Fi and Bluetooth.
 *
 * Provides instant status: SSID and signal for Wi-Fi, paired/connected device for BT.
 * Direct single tap toggles power; visual feedback on hover and active states.
 */
RowLayout {
    id: root

    Layout.fillWidth: true
    spacing: 10

    // ---- 1. Wi-Fi Card -----------------------------------------------------
    Rectangle {
        id: wifiCard
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 68
        radius: 16
        color: NetworkService.wifiEnabled
               ? AppearanceService.colSurfaceContainerHigh
               : Qt.rgba(1, 1, 1, 0.03)
        border.width: 1
        border.color: NetworkService.wifiEnabled
                      ? Qt.rgba(1, 1, 1, 0.08)
                      : Qt.rgba(1, 1, 1, 0.04)

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Icon Circle
            Rectangle {
                implicitWidth: 40
                implicitHeight: 40
                radius: height / 2
                color: NetworkService.wifiEnabled
                       ? (NetworkService.activeSsid.length > 0 ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHighest)
                       : Qt.rgba(1, 1, 1, 0.05)

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: NetworkService.wifiEnabled ? "wifi" : "wifi_off"
                    iconSize: 20
                    color: NetworkService.wifiEnabled
                           ? (NetworkService.activeSsid.length > 0 ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface)
                           : AppearanceService.colOnSurfaceVariant
                }
            }

            // Labels
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: NetworkService.wifiEnabled
                          ? (NetworkService.activeSsid.length > 0 ? NetworkService.activeSsid : "Wi-Fi Connected")
                          : "Wi-Fi Off"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: NetworkService.wifiEnabled
                          ? (NetworkService.activeSignal > 0 ? `${NetworkService.activeSignal}% Signal` : "Active")
                          : "Tap to enable"
                    font.pixelSize: 11
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                    elide: Text.ElideRight
                }
            }
        }

        HoverHandler { id: wifiHover }
        TapHandler { onTapped: NetworkService.toggleWifi() }
    }

    // ---- 2. Bluetooth Card -------------------------------------------------
    Rectangle {
        id: btCard
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 68
        radius: 16
        color: BluetoothService.powered
               ? AppearanceService.colSurfaceContainerHigh
               : Qt.rgba(1, 1, 1, 0.03)
        border.width: 1
        border.color: BluetoothService.powered
                      ? Qt.rgba(1, 1, 1, 0.08)
                      : Qt.rgba(1, 1, 1, 0.04)

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Icon Circle
            Rectangle {
                implicitWidth: 40
                implicitHeight: 40
                radius: height / 2
                color: BluetoothService.powered
                       ? (BluetoothService.connectedCount > 0 ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHighest)
                       : Qt.rgba(1, 1, 1, 0.05)

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: BluetoothService.powered ? "bluetooth" : "bluetooth_disabled"
                    iconSize: 20
                    color: BluetoothService.powered
                           ? (BluetoothService.connectedCount > 0 ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface)
                           : AppearanceService.colOnSurfaceVariant
                }
            }

            // Labels
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: BluetoothService.powered
                          ? (BluetoothService.connectedName ? BluetoothService.connectedName : (BluetoothService.connectedCount > 0 ? `${BluetoothService.connectedCount} Connected` : "Bluetooth"))
                          : "Bluetooth Off"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: BluetoothService.powered
                          ? (BluetoothService.connectedCount > 0 ? "Paired & active" : "Ready to pair")
                          : "Tap to enable"
                    font.pixelSize: 11
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                    elide: Text.ElideRight
                }
            }
        }

        HoverHandler { id: btHover }
        TapHandler { onTapped: BluetoothService.togglePower() }
    }
}
