import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    property string currentPassVal: ""
    property string newPassVal: ""
    property string confirmPassVal: ""
    property string addUsername: ""
    property string addRealName: ""
    property string addPassword: ""
    property bool addIsAdmin: false
    property string statusMessage: ""

    Connections {
        target: UserModel
        function onOperationFinished(message, success) {
            page.statusMessage = message;
        }
    }

    // ---- Top Header: User Accounts & Add Button ----
    SettingsGroup {
        title: qsTr("User accounts")

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: qsTr("Manage local accounts, passwords and authentication")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsCaption
                Layout.fillWidth: true
            }

            Rectangle {
                implicitWidth: 110; implicitHeight: 34; radius: 17
                color: Theme.primary

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6
                    GfIcon { name: "accounts"; size: 14; color: "#1E1E1E" }
                    Text {
                        text: qsTr("Add User...")
                        color: "#1E1E1E"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: addUserPopup.open()
                }
            }
        }
    }

    // ---- Accounts List (Selector) ----
    SettingsGroup {
        title: qsTr("Accounts on this device")

        Repeater {
            model: UserModel.users

            delegate: Rectangle {
                required property var model
                required property int index

                readonly property bool isSelected: (index === UserModel.selectedIndex)

                Layout.fillWidth: true
                implicitHeight: 68
                radius: Theme.radiusCard
                color: isSelected ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12) : Theme.surfaceContainer
                border.color: isSelected ? Theme.primary : "transparent"
                border.width: isSelected ? 1 : 0

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 14

                    // User Initials Circle
                    Rectangle {
                        implicitWidth: 40; implicitHeight: 40; radius: 20
                        color: isSelected ? Theme.primary : Theme.surfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: model.initial
                            color: isSelected ? "#1E1E1E" : Theme.onSurfaceColor
                            font.pixelSize: 16
                            font.weight: Font.Bold
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8
                            Text {
                                text: model.realName
                                color: "#ffffff"
                                font.pixelSize: Theme.fsBody
                                font.weight: Font.DemiBold
                            }
                            Rectangle {
                                visible: model.isCurrent
                                implicitWidth: 85; implicitHeight: 20; radius: 10
                                color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.2)
                                Text {
                                    anchors.centerIn: parent
                                    text: qsTr("Your Account")
                                    color: Theme.primary
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        Text {
                            text: "@" + model.username + " • " + model.accountType
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                    }

                    // Account Type Badge
                    Rectangle {
                        implicitWidth: 90; implicitHeight: 26; radius: 13
                        color: model.isAdministrator ? Qt.rgba(0.5, 0.8, 1.0, 0.15) : Theme.surfaceContainerHighest
                        Text {
                            anchors.centerIn: parent
                            text: model.accountType
                            color: model.isAdministrator ? "#38BDF8" : Theme.onSurfaceVariantColor
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UserModel.selectedIndex = index
                }
            }
        }
    }

    // ---- Selected User Profile Details ----
    SettingsGroup {
        title: qsTr("Account profile — @%1").arg(UserModel.selectedUser.username || "")

        // Avatar & Info Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: profileCol.implicitHeight + 36
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            ColumnLayout {
                id: profileCol
                anchors.fill: parent
                anchors.margins: 20
                spacing: 18

                // Header with big Avatar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18

                    Rectangle {
                        implicitWidth: 64; implicitHeight: 64; radius: 32
                        color: Theme.surfaceContainerHighest
                        border.color: Theme.primary
                        border.width: 2

                        Text {
                            anchors.centerIn: parent
                            text: UserModel.selectedUser.initial || "U"
                            color: Theme.primary
                            font.pixelSize: 26
                            font.weight: Font.Bold
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: UserModel.selectedUser.realName || ""
                            color: "#ffffff"
                            font.pixelSize: Theme.fsTitle
                            font.weight: Font.Bold
                        }
                        Text {
                            text: qsTr("Username: @%1 • UID: %2").arg(UserModel.selectedUser.username || "").arg(UserModel.selectedUser.uid || "")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                        Text {
                            text: qsTr("Login shell: %1 • Home: %2").arg(UserModel.selectedUser.shell || "/bin/bash").arg(UserModel.selectedUser.home || "/home")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                // Full Name Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        implicitWidth: 130
                        Text { text: qsTr("Full Name"); color: Theme.onSurfaceColor; font.pixelSize: Theme.fsBody; font.weight: Font.Medium }
                        Text { text: qsTr("Display name on login"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                    }

                    GfTextField {
                        id: realNameField
                        Layout.fillWidth: true
                        text: UserModel.selectedUser.realName || ""
                        color: "#ffffff"
                        font.pixelSize: Theme.fsBody
                        background: Rectangle {
                            color: Theme.surfaceContainerHighest
                            radius: 6
                            border.color: realNameField.activeFocus ? Theme.primary : "transparent"
                        }
                    }

                    Rectangle {
                        implicitWidth: 70; implicitHeight: 34; radius: 6
                        color: Theme.primary
                        Text {
                            anchors.centerIn: parent
                            text: qsTr("Save")
                            color: "#1E1E1E"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: UserModel.setRealName(UserModel.selectedUser.username, realNameField.text)
                        }
                    }
                }

                // Account Type Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        implicitWidth: 130
                        Text { text: qsTr("Account Type"); color: Theme.onSurfaceColor; font.pixelSize: Theme.fsBody; font.weight: Font.Medium }
                        Text { text: qsTr("Privilege level"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                    }

                    GfComboBox {
                        id: typeBox
                        Layout.fillWidth: true
                        model: [qsTr("Administrator (wheel)"), qsTr("Standard User")]
                        currentIndex: UserModel.selectedUser.isAdministrator ? 0 : 1
                        onActivated: (index) => {
                            UserModel.setAccountType(UserModel.selectedUser.username, index === 0);
                        }
                    }
                }

                // Password & Delete Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        implicitWidth: 140; implicitHeight: 36; radius: 18
                        color: Theme.surfaceContainerHighest
                        border.color: Qt.rgba(1, 1, 1, 0.15)
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            GfIcon { name: "lock"; size: 14; color: Theme.onSurfaceColor }
                            Text {
                                text: qsTr("Change Password")
                                color: Theme.onSurfaceColor
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                page.newPassVal = "";
                                page.confirmPassVal = "";
                                passwordPopup.open();
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: !UserModel.selectedUser.isCurrent
                        implicitWidth: 120; implicitHeight: 36; radius: 18
                        color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.15)
                        border.color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.4)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: qsTr("Delete User...")
                            color: Theme.danger
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: UserModel.deleteUser(UserModel.selectedUser.username, true)
                        }
                    }
                }
            }
        }
    }

    // ---- Biometrics & Authentication ----
    SettingsGroup {
        title: qsTr("Biometrics & authentication")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 90
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            RowLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                Rectangle {
                    implicitWidth: 44; implicitHeight: 44; radius: 22
                    color: Theme.surfaceContainerHighest
                    GfIcon {
                        anchors.centerIn: parent
                        name: "lock"
                        size: 20
                        color: Theme.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: qsTr("Configure Fingerprint Authentication")
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsBody
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: qsTr("Fingerprints can be used in place of a password when unlocking the screen and granting admin permissions")
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    implicitWidth: 140; implicitHeight: 36; radius: 18
                    color: Theme.primary

                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Enroll Fingerprint")
                        color: "#1E1E1E"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: UserModel.enrollFingerprint(UserModel.selectedUser.username)
                    }
                }
            }
        }
    }

    // ---- Password Change Popup ----
    Popup {
        id: passwordPopup
        anchors.centerIn: Overlay.overlay
        width: 380
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            color: Theme.surfaceContainer
            radius: Theme.radiusCard
            border.color: Theme.primary
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 14

            Text {
                text: qsTr("Change Password for @%1").arg(UserModel.selectedUser.username || "")
                color: "#ffffff"
                font.pixelSize: Theme.fsTitle
                font.weight: Font.Bold
            }

            // Current Password (shown for current user)
            GfTextField {
                id: curPassField
                visible: Boolean(UserModel.selectedUser && UserModel.selectedUser.isCurrent)
                Layout.fillWidth: true
                placeholderText: qsTr("Current password")
                echoMode: TextInput.Password
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.currentPassVal = text
            }

            GfTextField {
                id: newPassField
                Layout.fillWidth: true
                placeholderText: qsTr("New password")
                echoMode: TextInput.Password
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.newPassVal = text
            }

            GfTextField {
                id: confPassField
                Layout.fillWidth: true
                placeholderText: qsTr("Confirm new password")
                echoMode: TextInput.Password
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.confirmPassVal = text
            }

            Text {
                visible: page.newPassVal.length > 0 && page.confirmPassVal.length > 0 && page.newPassVal !== page.confirmPassVal
                text: qsTr("Passwords do not match")
                color: Theme.danger
                font.pixelSize: 11
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Item { Layout.fillWidth: true }

                GfButton {
                    text: qsTr("Cancel")
                    onClicked: passwordPopup.close()
                }

                Rectangle {
                    readonly property bool canSubmit: (UserModel.selectedUser.isCurrent ? page.currentPassVal.length > 0 : true) &&
                                                      page.newPassVal.length > 0 && 
                                                      page.newPassVal === page.confirmPassVal

                    implicitWidth: 90; implicitHeight: 34; radius: 6
                    color: canSubmit ? Theme.primary : Theme.surfaceContainerHighest

                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Change")
                        color: parent.canSubmit ? "#1E1E1E" : Theme.onSurfaceVariantColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: parent.canSubmit
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            UserModel.changePassword(UserModel.selectedUser.username, page.currentPassVal, page.newPassVal);
                            passwordPopup.close();
                        }
                    }
                }
            }
        }
    }

    // ---- Add User Popup ----
    Popup {
        id: addUserPopup
        anchors.centerIn: Overlay.overlay
        width: 400
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            color: Theme.surfaceContainer
            radius: Theme.radiusCard
            border.color: Theme.primary
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 12

            Text {
                text: qsTr("Create New User Account")
                color: "#ffffff"
                font.pixelSize: Theme.fsTitle
                font.weight: Font.Bold
            }

            GfTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("Username (e.g. alex)")
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.addUsername = text.trim()
            }

            GfTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("Full Name (e.g. Alex Smith)")
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.addRealName = text
            }

            GfTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("Password")
                echoMode: TextInput.Password
                color: "#ffffff"
                background: Rectangle { color: Theme.surfaceContainerHighest; radius: 6 }
                onTextChanged: page.addPassword = text
            }

            CheckBox {
                text: qsTr("Grant Administrator (sudo / wheel) privileges")
                checked: page.addIsAdmin
                onToggled: page.addIsAdmin = checked
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Item { Layout.fillWidth: true }

                GfButton {
                    text: qsTr("Cancel")
                    onClicked: addUserPopup.close()
                }

                Rectangle {
                    implicitWidth: 100; implicitHeight: 34; radius: 6
                    color: page.addUsername.length > 0 ? Theme.primary : Theme.surfaceContainerHighest

                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Create")
                        color: page.addUsername.length > 0 ? "#1E1E1E" : Theme.onSurfaceVariantColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: page.addUsername.length > 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            UserModel.addNewUser(page.addUsername, page.addRealName, page.addPassword, page.addIsAdmin);
                            addUserPopup.close();
                        }
                    }
                }
            }
        }
    }
}
