pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../services"
import "../widgets"

RippleButton {
    id: root

    required property string screenName
    readonly property string menuId: "network"
    readonly property bool menuOpen: MenuBarService.isOpen(root.menuId, root.screenName)

    readonly property bool isConnected: (typeof NetworkService !== "undefined") && (NetworkService.isEthernetConnected || NetworkService.activeSsid !== "")
    readonly property string connectedSsid: (typeof NetworkService !== "undefined") ? NetworkService.activeSsid : ""
    readonly property bool wifiEnabled: (typeof NetworkService !== "undefined") ? NetworkService.wifiEnabled : true
    readonly property var availableNetworks: (typeof NetworkService !== "undefined") ? NetworkService.availableNetworks : []

    function wifiIconForStrength(strength) {
        if (strength > 75) return "wifi";
        if (strength > 50) return "wifi_2_bar";
        if (strength > 25) return "wifi_1_bar";
        return "wifi_1_bar";
    }

    implicitHeight: 22
    implicitWidth: 22
    buttonRadius: 7
    colBackground: root.menuOpen
        ? Qt.alpha(AppearanceService.colPrimary, 0.18)
        : (root.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55) : "transparent")
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.fast } }
    onClicked: MenuBarService.toggle(root.menuId, root.screenName)


    MaterialSymbol {
        anchors.centerIn: parent
        text: !root.wifiEnabled ? "wifi_off" : (root.isConnected ? "wifi" : "wifi_1_bar")
        iconSize: 15
        color: !root.wifiEnabled
            ? AppearanceService.colOnSurfaceVariant
            : (root.isConnected ? ((root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurface) : AppearanceService.colOutline)
        Behavior on color { ColorAnimation { duration: AppearanceService.anim.normal } }
    }

    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 296
        cardPadding: 12
        contentSpacing: 10
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            PopupHeader {
                icon: "wifi"
                title: "Wi-Fi"
                onCloseRequested: MenuBarService.closeAll()
            },

            // ── Hero: connection state + master switch ────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 72
                radius: 14
                color: Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.60)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.18)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: 20
                        color: root.isConnected && root.wifiEnabled
                            ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                            : Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: !root.wifiEnabled ? "wifi_off" : (root.isConnected ? "wifi" : "wifi_searching")
                            iconSize: 21
                            color: root.isConnected && root.wifiEnabled ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        StyledText {
                            Layout.fillWidth: true
                            text: root.isConnected && root.wifiEnabled
                                ? (root.connectedSsid || "Connected")
                                : (root.wifiEnabled ? "Not Connected" : "Wi-Fi Off")
                            font.pixelSize: AppearanceService.fontSize.normal
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            color: AppearanceService.colOnSurface
                        }

                        StyledText {
                            text: {
                                if (!root.wifiEnabled) return "Radio disabled";
                                if (root.isConnected) return "Signal " + NetworkService.signalStrength + "%";
                                return "Choose a network below";
                            }
                            font.family: AppearanceService.fontFamilyMono
                            font.pixelSize: AppearanceService.fontSize.tiny + 1
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    Switch {
                        checked: root.wifiEnabled
                        onToggled: {
                            if (typeof NetworkService !== "undefined") NetworkService.toggleWifi();
                        }
                    }
                }
            },

            MenuSeparator {},

            // Available Networks Header
            RowLayout {
                Layout.fillWidth: true
                visible: root.wifiEnabled
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    text: "Available Networks"
                    font.pixelSize: AppearanceService.fontSize.tiny + 1
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurfaceVariant
                }

                RippleButton {
                    implicitWidth: 24
                    implicitHeight: 24
                    buttonRadius: 12
                    colBackground: "transparent"
                    colBackgroundHover: AppearanceService.colSurfaceContainerHigh
                    onClicked: {
                        if (typeof NetworkService !== "undefined") NetworkService.scan();
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "refresh"
                        iconSize: 15
                        color: AppearanceService.colPrimary

                        rotation: NetworkService.scanning ? 360 : 0
                        Behavior on rotation {
                            NumberAnimation { duration: 1000; loops: Animation.Infinite }
                        }
                    }
                }
            },

            // Capped list of available networks
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.wifiEnabled
                spacing: 2

                Repeater {
                    model: Math.min(5, (root.availableNetworks || []).length)

                    delegate: MenuItemRow {
                        id: netRow
                        required property int index
                        readonly property var netData: root.availableNetworks[netRow.index]
                        readonly property bool isActive: netData && netData.ssid === root.connectedSsid

                        icon: (netRow.netData && netRow.netData.signal > 50) ? "wifi" : "wifi_1_bar"
                        accent: netRow.isActive ? AppearanceService.colPrimary : AppearanceService.colSecondary
                        label: (netRow.netData && netRow.netData.ssid) ? netRow.netData.ssid : "Network"
                        detail: netRow.isActive
                            ? "Active"
                            : ((netRow.netData && netRow.netData.signal > 0) ? netRow.netData.signal + "%" : "")
                        strong: netRow.isActive
                        onTriggered: {
                            if (typeof NetworkService !== "undefined" && netRow.netData && netRow.netData.ssid) {
                                NetworkService.connect(netRow.netData.ssid, "");
                            }
                        }
                    }
                }
            },

            MenuSeparator {},

            MenuItemRow {
                icon: "tune"
                label: "Network & Wi-Fi Settings..."
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["quasar-control-center", "quasar-settings://network_internet/wifi"]);
                }
            }
        ]
    }
}
