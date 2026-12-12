pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../services"

/**
 * ConnectivityPage.qml — Network (Wi-Fi / Ethernet) & Bluetooth Management
 */
ScrollView {
    id: root

    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: root.availableWidth
        spacing: 16

        // Header
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: "Network & Bluetooth"
                font.pixelSize: 18
                font.bold: true
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Manage wireless connections, Ethernet status, and Bluetooth peripherals."
                font.pixelSize: 12
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Card 1: Wi-Fi Section
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: wifiLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: wifiLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: NetworkService.wifiEnabled ? "📶" : "❌"
                        font.pixelSize: 22
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Wi-Fi Networking"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: NetworkService.wifiEnabled
                                  ? (NetworkService.activeSsid ? `Connected to "${NetworkService.activeSsid}" (${NetworkService.signalStrength}%)` : "Enabled (Disconnected)")
                                  : "Disabled"
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 80
                        Layout.preferredHeight: 30
                        radius: 15
                        color: NetworkService.wifiEnabled ? AppearanceService.colPrimary : AppearanceService.colSurfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: NetworkService.wifiEnabled ? "Turn Off" : "Turn On"
                            font.pixelSize: 11
                            font.bold: true
                            color: NetworkService.wifiEnabled ? AppearanceService.colOnPrimary : AppearanceService.colOnSurface
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                NetworkService.toggleWifi();
                            }
                        }
                    }
                }
            }
        }

        // Card 2: Bluetooth Section
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: btLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: btLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: BluetoothService.enabled ? "ᛒ" : "❌"
                        font.pixelSize: 22
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Bluetooth Adapter"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: {
                                if (!BluetoothService.enabled) return "Disabled";
                                if (BluetoothService.connectedName !== "")
                                    return `Connected to "${BluetoothService.connectedName}"`;
                                if (BluetoothService.connectedCount > 0)
                                    return BluetoothService.connectedCount + " devices connected";
                                return "Enabled (Ready)";
                            }
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 80
                        Layout.preferredHeight: 30
                        radius: 15
                        color: BluetoothService.enabled ? AppearanceService.colPrimary : AppearanceService.colSurfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: BluetoothService.enabled ? "Turn Off" : "Turn On"
                            font.pixelSize: 11
                            font.bold: true
                            color: BluetoothService.enabled ? AppearanceService.colOnPrimary : AppearanceService.colOnSurface
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                BluetoothService.togglePower();
                            }
                        }
                    }
                }
            }
        }
    }
}
