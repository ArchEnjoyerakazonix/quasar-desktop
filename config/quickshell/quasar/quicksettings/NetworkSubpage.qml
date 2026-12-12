pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * NetworkSubpage.qml — Premium Windows 11-style Wi-Fi Network Selector & Connection View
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

    property string selectedSsid: ""
    property bool showPasswordInput: false
    property bool showPasswordText: false

    readonly property var connectedNetworks: {
        if (!NetworkService.wifiEnabled || !NetworkService.availableNetworks) return [];
        return NetworkService.availableNetworks.filter(n => Boolean(n.active || (NetworkService.activeSsid !== "" && n.ssid === NetworkService.activeSsid)));
    }

    readonly property var otherNetworks: {
        if (!NetworkService.wifiEnabled || !NetworkService.availableNetworks) return [];
        return NetworkService.availableNetworks.filter(n => !Boolean(n.active || (NetworkService.activeSsid !== "" && n.ssid === NetworkService.activeSsid)));
    }

    function getWifiIcon(sig) {
        let s = Number(sig) || 0;
        if (s > 0 && s <= 1.0) s = Math.round(s * 100);
        else s = Math.round(s);
        if (s >= 75) return "wifi";
        if (s >= 50) return "wifi_2_bar";
        if (s >= 25) return "wifi_1_bar";
        return "wifi_1_bar";
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Header Row: Back Button, Title, Scan/Refresh Button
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
                text: "Wi-Fi"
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
                onClicked: NetworkService.scan()

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: NetworkService.scanning ? "sync" : "refresh"
                    iconSize: 17
                    color: NetworkService.scanning ? AppearanceService.colPrimary : AppearanceService.colOnSurface

                    RotationAnimation on rotation {
                        running: NetworkService.scanning
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 1000
                    }
                }
            }
        }

        // Master Wi-Fi Power Card (Windows 11 style)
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
                    color: NetworkService.wifiEnabled ? Qt.alpha(AppearanceService.colPrimary, 0.16) : CCTheme.hoverBg

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: NetworkService.wifiEnabled ? "wifi" : "wifi_off"
                        iconSize: 18
                        color: NetworkService.wifiEnabled ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        text: "Wi-Fi"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurface
                    }

                    StyledText {
                        text: {
                            if (!NetworkService.wifiEnabled) return "Off";
                            if (NetworkService.activeSsid !== "") {
                                return "Connected to " + NetworkService.activeSsid;
                            }
                            return "Available";
                        }
                        font.pixelSize: 11
                        color: NetworkService.activeSsid !== "" ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }
                }

                CCSwitch {
                    checked: NetworkService.wifiEnabled
                    onToggled: NetworkService.toggleWifi()
                }
            }
        }

        // Scrollable Area for Wi-Fi Networks
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: networkContentCol.implicitHeight

            ColumnLayout {
                id: networkContentCol
                width: parent.width
                spacing: 6

                // Wi-Fi Disabled State
                Rectangle {
                    visible: !NetworkService.wifiEnabled
                    Layout.fillWidth: true
                    Layout.preferredHeight: 70
                    radius: 12
                    color: root.sectionCard
                    border.width: 1
                    border.color: root.sectionBorder

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 10
                        MaterialSymbol {
                            text: "wifi_off"
                            iconSize: 22
                            color: AppearanceService.colOnSurfaceVariant
                        }
                        ColumnLayout {
                            spacing: 2
                            StyledText {
                                text: "Wi-Fi is turned off"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                            }
                            StyledText {
                                text: "Turn on Wi-Fi to find and connect to networks"
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }
                    }
                }

                // Empty / Searching Networks State
                Rectangle {
                    visible: NetworkService.wifiEnabled && (!NetworkService.availableNetworks || NetworkService.availableNetworks.length === 0)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 70
                    radius: 12
                    color: root.sectionCard
                    border.width: 1
                    border.color: root.sectionBorder

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 10
                        MaterialSymbol {
                            text: NetworkService.scanning ? "sync" : "wifi_find"
                            iconSize: 22
                            color: NetworkService.scanning ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant

                            RotationAnimation on rotation {
                                running: NetworkService.scanning
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 1000
                            }
                        }
                        ColumnLayout {
                            spacing: 2
                            StyledText {
                                text: NetworkService.scanning ? "Scanning for networks..." : "No Wi-Fi networks found"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                            }
                            StyledText {
                                text: NetworkService.scanning ? "Searching nearby wireless access points" : "Click refresh to scan again"
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }
                    }
                }

                // 1. Connected Section (Clean Windows 11 style)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: NetworkService.wifiEnabled && root.connectedNetworks.length > 0

                    StyledText {
                        Layout.fillWidth: true
                        text: LocaleService.t("network.current_network", "Current Network")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colPrimary
                    }
                }

                Repeater {
                    model: NetworkService.wifiEnabled ? root.connectedNetworks : []
                    delegate: netDelegate
                }

                // Section Spacing Divider
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    visible: NetworkService.wifiEnabled && root.connectedNetworks.length > 0 && root.otherNetworks.length > 0
                }

                // 2. Others / Available Section
                RowLayout {
                    Layout.fillWidth: true
                    visible: NetworkService.wifiEnabled && root.otherNetworks.length > 0

                    StyledText {
                        Layout.fillWidth: true
                        text: root.connectedNetworks.length > 0
                            ? LocaleService.t("network.others", "Other Networks")
                            : LocaleService.t("network.available", "Available Networks")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    StyledText {
                        text: root.otherNetworks.length + " " + LocaleService.t("network.found", "found")
                        font.pixelSize: 10
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }

                Repeater {
                    model: NetworkService.wifiEnabled ? root.otherNetworks : []
                    delegate: netDelegate
                }
            }
        }
    }

    Component {
        id: netDelegate

        Rectangle {
            id: netItem
            required property var modelData
            Layout.fillWidth: true

            readonly property bool isConnected: Boolean(modelData.active || (NetworkService.activeSsid !== "" && modelData.ssid === NetworkService.activeSsid))
            readonly property bool isConnecting: Boolean(NetworkService.connectingSsid && modelData.ssid && NetworkService.connectingSsid === modelData.ssid)
            readonly property bool isPasswordOpen: Boolean(root.showPasswordInput && root.selectedSsid === modelData.ssid)

            implicitHeight: isPasswordOpen ? 128 : 50
            radius: 12

            color: isConnected ? Qt.alpha(AppearanceService.colPrimary, 0.12) :
                   (netMouse.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.65) : root.sectionCard)
            border.width: 1
            border.color: isConnected ? Qt.alpha(AppearanceService.colPrimary, 0.3) :
                         (isPasswordOpen ? Qt.alpha(AppearanceService.colPrimary, 0.5) : root.sectionBorder)

            Behavior on implicitHeight { NumberAnimation { duration: AppearanceService.anim.fast; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                // Main Row: Icon, SSID, Details, Lock, Action Button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Windows 11 Accent Left Pill
                    Rectangle {
                        Layout.preferredWidth: 3
                        Layout.preferredHeight: 20
                        radius: 1.5
                        color: AppearanceService.colPrimary
                        visible: netItem.isConnected
                    }

                    // Signal Icon Box
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 9
                        color: netItem.isConnected ? AppearanceService.colPrimaryContainer : CCTheme.hoverBg

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: root.getWifiIcon(modelData.signal)
                            iconSize: 18
                            color: netItem.isConnected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                        }
                    }

                    // SSID & Info Column
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.ssid || "Hidden Network"
                            font.pixelSize: 13
                            font.weight: netItem.isConnected ? Font.DemiBold : Font.Medium
                            elide: Text.ElideRight
                            color: AppearanceService.colOnSurface
                        }

                        RowLayout {
                            spacing: 4

                            StyledText {
                                text: {
                                    if (netItem.isConnecting) return LocaleService.t("network.connecting", "Connecting…");
                                    if (netItem.isConnected) return LocaleService.t("network.connected", "Connected");
                                    return (modelData.security && modelData.security !== "Open")
                                        ? LocaleService.t("network.secured", "Secured")
                                        : LocaleService.t("network.open", "Open");
                                }
                                font.pixelSize: 11
                                font.weight: netItem.isConnected ? Font.DemiBold : Font.Normal
                                color: netItem.isConnected ? AppearanceService.colPrimary :
                                       (netItem.isConnecting ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant)
                            }

                            StyledText {
                                visible: modelData.signal !== undefined && modelData.signal > 0
                                text: {
                                    let s = Number(modelData.signal) || 0;
                                    let val = (s > 0 && s <= 1.0) ? Math.round(s * 100) : Math.round(s);
                                    return "• " + val + "%";
                                }
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }
                    }

                    // Symmetrical Lock Icon (normal size 16px, vertically centered with Connect button)
                    MaterialSymbol {
                        visible: Boolean(modelData.security && modelData.security !== "Open" && modelData.security !== "")
                        text: "lock"
                        iconSize: 16
                        color: AppearanceService.colOnSurfaceVariant
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: 4
                    }

                    // Action Button: Windows 11 style Connect / Disconnect pill
                    Rectangle {
                        id: actionPill
                        Layout.preferredHeight: 28
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: actionLayout.implicitWidth + 16
                        radius: 14

                        readonly property bool btnHover: actionMouse.containsMouse

                        color: {
                            if (netItem.isConnected) {
                                return btnHover ? Qt.alpha(AppearanceService.colError, 0.15) : Qt.alpha(AppearanceService.colOnSurface, 0.08);
                            }
                            return btnHover ? Qt.alpha(AppearanceService.colPrimary, 0.28) : Qt.alpha(AppearanceService.colPrimary, 0.14);
                        }
                        border.width: 1
                        border.color: {
                            if (netItem.isConnected) {
                                return btnHover ? Qt.alpha(AppearanceService.colError, 0.35) : "transparent";
                            }
                            return Qt.alpha(AppearanceService.colPrimary, 0.3);
                        }

                        RowLayout {
                            id: actionLayout
                            anchors.centerIn: parent
                            spacing: 4

                            MaterialSymbol {
                                text: netItem.isConnecting ? "sync" : (netItem.isConnected ? "link_off" : "link")
                                iconSize: 14
                                color: {
                                    if (netItem.isConnecting) return AppearanceService.colPrimary;
                                    if (netItem.isConnected) return actionPill.btnHover ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant;
                                    return AppearanceService.colPrimary;
                                }

                                RotationAnimation on rotation {
                                    running: netItem.isConnecting
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: 1000
                                }
                            }

                            StyledText {
                                text: netItem.isConnecting ? "..." : (netItem.isConnected ? LocaleService.t("network.disconnect", "Disconnect") : LocaleService.t("network.connect", "Connect"))
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: {
                                    if (netItem.isConnecting) return AppearanceService.colPrimary;
                                    if (netItem.isConnected) return actionPill.btnHover ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant;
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
                                if (netItem.isConnected) {
                                    NetworkService.disconnect();
                                } else if (!modelData.security || modelData.security === "Open" || modelData.security === "") {
                                    NetworkService.connect(modelData.ssid, "");
                                } else {
                                    if (netItem.isPasswordOpen) {
                                        root.showPasswordInput = false;
                                        root.selectedSsid = "";
                                    } else {
                                        root.selectedSsid = modelData.ssid;
                                        root.showPasswordInput = true;
                                        root.showPasswordText = false;
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline Windows 11 Password Entry Accordion
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: netItem.isPasswordOpen
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Password Input Field Box
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 8
                            color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.75)
                            border.width: 1
                            border.color: passwordInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOutline

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 4
                                spacing: 4

                                MaterialSymbol {
                                    text: "key"
                                    iconSize: 14
                                    color: AppearanceService.colOnSurfaceVariant
                                }

                                TextInput {
                                    id: passwordInput
                                    Layout.fillWidth: true
                                    echoMode: root.showPasswordText ? TextInput.Normal : TextInput.Password
                                    font.pixelSize: 12
                                    color: AppearanceService.colOnSurface
                                    clip: true
                                    focus: netItem.isPasswordOpen
                                    onAccepted: {
                                        NetworkService.connect(modelData.ssid, passwordInput.text);
                                        root.showPasswordInput = false;
                                        passwordInput.text = "";
                                    }

                                    StyledText {
                                        visible: !passwordInput.text && !passwordInput.activeFocus
                                        anchors.fill: parent
                                        text: "Enter security key"
                                        font.pixelSize: 11
                                        color: AppearanceService.colOnSurfaceVariant
                                    }
                                }

                                // Show / Hide Password toggle
                                RippleButton {
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    buttonRadius: 12
                                    colBackground: "transparent"
                                    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.8)
                                    onClicked: root.showPasswordText = !root.showPasswordText

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: root.showPasswordText ? "visibility_off" : "visibility"
                                        iconSize: 14
                                        color: AppearanceService.colOnSurfaceVariant
                                    }
                                }
                            }
                        }

                        // Connect Button Pill
                        Rectangle {
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 32
                            radius: 8
                            color: AppearanceService.colPrimary

                            StyledText {
                                anchors.centerIn: parent
                                text: LocaleService.t("network.connect", "Connect")
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnPrimary
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    NetworkService.connect(modelData.ssid, passwordInput.text);
                                    root.showPasswordInput = false;
                                    passwordInput.text = "";
                                }
                            }
                        }

                        // Cancel Button
                        RippleButton {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            buttonRadius: 8
                            colBackground: "transparent"
                            colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
                            onClicked: {
                                root.showPasswordInput = false;
                                root.selectedSsid = "";
                                passwordInput.text = "";
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 14
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }
                    }
                }
            }

            // Full Card click
            MouseArea {
                id: netMouse
                anchors.fill: parent
                anchors.rightMargin: actionPill.width + 36
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                visible: !netItem.isPasswordOpen
                onClicked: {
                    if (netItem.isConnected) {
                        NetworkService.disconnect();
                    } else if (!modelData.security || modelData.security === "Open" || modelData.security === "") {
                        NetworkService.connect(modelData.ssid, "");
                    } else {
                        root.selectedSsid = modelData.ssid;
                        root.showPasswordInput = true;
                        root.showPasswordText = false;
                    }
                }
            }
        }
    }
}
