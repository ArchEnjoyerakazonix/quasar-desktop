pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * BluetoothSubpage.qml — Premium Windows 11-style Bluetooth Device Manager View
 */
Rectangle {
    id: root

    signal backRequested()

    implicitHeight: 400
    implicitWidth: 340
    color: "transparent"
    radius: 16

    readonly property color sectionCard: CCTheme.cardBg
    readonly property color sectionBorder: CCTheme.panelBorder

    function getDeviceIcon(ic, alias) {
        const s = ((ic || "") + " " + (alias || "")).toLowerCase();
        if (s.includes("gamepad") || s.includes("controller") || s.includes("joystick") || s.includes("gaming") || s.includes("dualshock") || s.includes("dualsense")) return "sports_esports";
        if (s.includes("audio") || s.includes("headset") || s.includes("headphone") || s.includes("buds") || s.includes("airpods") || s.includes("earphone")) return "headset";
        if (s.includes("speaker") || s.includes("soundbar") || s.includes("bsp-8") || s.includes("canyon")) return "speaker";
        if (s.includes("keyboard") || s.includes("aula") || s.includes("kb")) return "keyboard";
        if (s.includes("mouse")) return "mouse";
        if (s.includes("phone") || s.includes("infinix") || s.includes("iphone") || s.includes("galaxy") || s.includes("xiaomi") || s.includes("pixel")) return "smartphone";
        if (s.includes("laptop") || s.includes("pc") || s.includes("desktop")) return "laptop";
        return "bluetooth";
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Header Row: Back Button, Title, Discovery Button
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            RippleButton {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                buttonRadius: 16
                colBackground: "transparent"
                colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
                onClicked: root.backRequested()

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "arrow_back"
                    iconSize: 17
                    color: AppearanceService.colOnSurface
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: "Bluetooth"
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: AppearanceService.colOnSurface
            }

            RippleButton {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                buttonRadius: 16
                colBackground: "transparent"
                colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
                onClicked: {
                    if (BluetoothService.discovering) {
                        BluetoothService.stopDiscovery();
                    } else {
                        BluetoothService.startDiscovery();
                    }
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: BluetoothService.discovering ? "sync" : "bluetooth_searching"
                    iconSize: 17
                    color: BluetoothService.discovering ? AppearanceService.colPrimary : AppearanceService.colOnSurface

                    RotationAnimation on rotation {
                        running: BluetoothService.discovering
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 1000
                    }
                }
            }
        }

        // Master Bluetooth Power Card (Windows 11 style)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            radius: 12
            color: root.sectionCard
            border.width: 1
            border.color: root.sectionBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 8
                    color: BluetoothService.enabled ? Qt.alpha(AppearanceService.colPrimary, 0.16) : CCTheme.hoverBg

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: BluetoothService.enabled ? "bluetooth" : "bluetooth_disabled"
                        iconSize: 18
                        color: BluetoothService.enabled ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        text: "Bluetooth"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurface
                    }

                    StyledText {
                        text: {
                            if (!BluetoothService.enabled) return "Off";
                            if (BluetoothService.connectedCount > 0) {
                                if (BluetoothService.connectedCount === 1) {
                                    return BluetoothService.connectedName ? BluetoothService.connectedName : "1 device connected";
                                }
                                return BluetoothService.connectedCount + " devices connected";
                            }
                            return "On";
                        }
                        font.pixelSize: 11
                        color: BluetoothService.connectedCount > 0 ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }
                }

                CCSwitch {
                    checked: BluetoothService.enabled
                    onToggled: BluetoothService.togglePower()
                }
            }
        }

        // Section Label: Paired Devices
        RowLayout {
            Layout.fillWidth: true
            StyledText {
                Layout.fillWidth: true
                text: "Paired Devices"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: AppearanceService.colOnSurfaceVariant
            }

            StyledText {
                visible: BluetoothService.pairedDevices && BluetoothService.pairedDevices.length > 0
                text: (BluetoothService.pairedDevices ? BluetoothService.pairedDevices.length : 0) + " total"
                font.pixelSize: 11
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Scrollable Area for Devices
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: deviceContentCol.implicitHeight

            ColumnLayout {
                id: deviceContentCol
                width: parent.width
                spacing: 6

                // Empty Paired Devices State
                Rectangle {
                    visible: !BluetoothService.pairedDevices || BluetoothService.pairedDevices.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    radius: 12
                    color: root.sectionCard
                    border.width: 1
                    border.color: root.sectionBorder

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        MaterialSymbol {
                            text: "bluetooth"
                            iconSize: 20
                            color: AppearanceService.colOnSurfaceVariant
                        }
                        StyledText {
                            text: "No paired devices found"
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                // Paired Devices List (Windows 11 style)
                Repeater {
                    model: BluetoothService.pairedDevices

                    delegate: Rectangle {
                        id: devItem
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 50
                        radius: 12

                        readonly property bool isConnecting: Boolean(BluetoothService.connectingMac && modelData.mac && BluetoothService.connectingMac.toUpperCase() === modelData.mac.toUpperCase())
                        readonly property bool isConnected: Boolean(modelData.connected)

                        color: isConnected ? Qt.alpha(AppearanceService.colPrimary, 0.12) :
                               (devMouse.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.65) : root.sectionCard)
                        border.width: 1
                        border.color: isConnected ? Qt.alpha(AppearanceService.colPrimary, 0.3) : root.sectionBorder

                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            // Windows 11 Accent Pill on left
                            Rectangle {
                                Layout.preferredWidth: 3
                                Layout.preferredHeight: 20
                                radius: 1.5
                                color: AppearanceService.colPrimary
                                visible: devItem.isConnected
                            }

                            // Device Icon Box
                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 9
                                color: devItem.isConnected ? AppearanceService.colPrimaryContainer : CCTheme.hoverBg

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: root.getDeviceIcon(modelData.icon, modelData.alias)
                                    iconSize: 17
                                    color: devItem.isConnected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                                }
                            }

                            // Device Info (Name & Status / Battery)
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    text: modelData.alias || modelData.mac || "Bluetooth Device"
                                    font.pixelSize: 13
                                    font.weight: devItem.isConnected ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                    color: devItem.isConnected ? AppearanceService.colOnSurface : AppearanceService.colOnSurface
                                }

                                RowLayout {
                                    spacing: 4

                                    StyledText {
                                        text: {
                                            if (devItem.isConnecting) return "Connecting...";
                                            if (devItem.isConnected) return "Connected";
                                            return "Paired";
                                        }
                                        font.pixelSize: 11
                                        font.weight: devItem.isConnected ? Font.DemiBold : Font.Normal
                                        color: devItem.isConnected ? AppearanceService.colPrimary :
                                               (devItem.isConnecting ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant)
                                    }

                                    // Battery Indicator (Only shown if genuinely known!)
                                    RowLayout {
                                        visible: devItem.isConnected && modelData.battery !== null && modelData.battery !== undefined && modelData.battery >= 0
                                        spacing: 2

                                        StyledText {
                                            text: "•"
                                            font.pixelSize: 10
                                            color: AppearanceService.colOnSurfaceVariant
                                        }

                                        MaterialSymbol {
                                            text: {
                                                const bat = modelData.battery || 0;
                                                if (bat >= 90) return "battery_full";
                                                if (bat >= 70) return "battery_6_bar";
                                                if (bat >= 50) return "battery_4_bar";
                                                if (bat >= 30) return "battery_2_bar";
                                                return "battery_alert";
                                            }
                                            iconSize: 12
                                            color: AppearanceService.colPrimary
                                        }

                                        StyledText {
                                            text: (modelData.battery || 0) + "%"
                                            font.family: AppearanceService.fontFamilyMono
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            color: AppearanceService.colOnSurface
                                        }
                                    }
                                }
                            }

                            // Action Button: Windows 11 style Connect / Disconnect pill
                            Rectangle {
                                id: actionPill
                                Layout.preferredHeight: 28
                                implicitWidth: actionLayout.implicitWidth + 16
                                radius: 14

                                readonly property bool btnHover: actionMouse.containsMouse

                                color: {
                                    if (devItem.isConnected) {
                                        return btnHover ? Qt.alpha(AppearanceService.colError, 0.15) : Qt.alpha(AppearanceService.colOnSurface, 0.08);
                                    }
                                    return btnHover ? Qt.alpha(AppearanceService.colPrimary, 0.28) : Qt.alpha(AppearanceService.colPrimary, 0.14);
                                }
                                border.width: 1
                                border.color: {
                                    if (devItem.isConnected) {
                                        return btnHover ? Qt.alpha(AppearanceService.colError, 0.35) : "transparent";
                                    }
                                    return Qt.alpha(AppearanceService.colPrimary, 0.3);
                                }

                                RowLayout {
                                    id: actionLayout
                                    anchors.centerIn: parent
                                    spacing: 4

                                    MaterialSymbol {
                                        text: devItem.isConnecting ? "sync" : (devItem.isConnected ? "link_off" : "link")
                                        iconSize: 14
                                        color: {
                                            if (devItem.isConnecting) return AppearanceService.colPrimary;
                                            if (devItem.isConnected) return actionPill.btnHover ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant;
                                            return AppearanceService.colPrimary;
                                        }

                                        RotationAnimation on rotation {
                                            running: devItem.isConnecting
                                            loops: Animation.Infinite
                                            from: 0
                                            to: 360
                                            duration: 1000
                                        }
                                    }

                                    StyledText {
                                        text: devItem.isConnecting ? "..." : (devItem.isConnected ? "Disconnect" : "Connect")
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        color: {
                                            if (devItem.isConnecting) return AppearanceService.colPrimary;
                                            if (devItem.isConnected) return actionPill.btnHover ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant;
                                            return AppearanceService.colPrimary;
                                        }
                                    }
                                }

                                MouseArea {
                                    id: actionMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (devItem.isConnected) {
                                            BluetoothService.disconnect(modelData.mac);
                                        } else {
                                            BluetoothService.connect(modelData.mac);
                                        }
                                    }
                                }
                            }
                        }

                        // Full Card click
                        MouseArea {
                            id: devMouse
                            anchors.fill: parent
                            anchors.rightMargin: actionPill.width + 12
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (devItem.isConnected) {
                                    BluetoothService.disconnect(modelData.mac);
                                } else {
                                    BluetoothService.connect(modelData.mac);
                                }
                            }
                        }
                    }
                }

                // Section Label: Discovered Devices
                StyledText {
                    visible: BluetoothService.discovering || (BluetoothService.discoveredDevices && BluetoothService.discoveredDevices.length > 0)
                    Layout.topMargin: 6
                    text: "Available Devices"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurfaceVariant
                }

                // Discovered Devices List
                Repeater {
                    model: BluetoothService.discoveredDevices

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 10
                        color: discItemMouse.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.65) : root.sectionCard
                        border.width: 1
                        border.color: root.sectionBorder

                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            MaterialSymbol {
                                text: root.getDeviceIcon(modelData.icon, modelData.alias)
                                iconSize: 15
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: modelData.alias || modelData.mac || "Unknown Device"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                color: AppearanceService.colOnSurface
                            }

                            // Pair pill button
                            Rectangle {
                                implicitWidth: pairLabel.implicitWidth + 18
                                implicitHeight: 24
                                radius: 12
                                color: discItemMouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.25) : Qt.alpha(AppearanceService.colPrimary, 0.15)
                                border.width: 1
                                border.color: Qt.alpha(AppearanceService.colPrimary, 0.35)

                                StyledText {
                                    id: pairLabel
                                    anchors.centerIn: parent
                                    text: "Pair"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: AppearanceService.colPrimary
                                }
                            }
                        }

                        MouseArea {
                            id: discItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: BluetoothService.pair(modelData.mac)
                        }
                    }
                }
            }
        }
    }
}
