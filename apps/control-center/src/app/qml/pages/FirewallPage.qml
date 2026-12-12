import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    property string inputPort: ""
    property string selectedProto: "tcp"
    property string selectedAction: "allow"

    // --- Active Rollback Safety Banner ---
    Rectangle {
        visible: FirewallModel.rollbackActive
        Layout.fillWidth: true
        implicitHeight: rollbackCol.implicitHeight + 24
        radius: Theme.radiusCard
        color: "#3D2600"
        border.width: 1
        border.color: "#FFB020"

        ColumnLayout {
            id: rollbackCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                spacing: 8
                Text {
                    text: qsTr("⚠ Safety Rollback Timer Active:")
                    color: "#FFD060"
                    font.pixelSize: Theme.fsSubtitle
                    font.weight: Font.Bold
                }
                Text {
                    text: qsTr("Auto-reverting in %1 seconds unless confirmed!").arg(FirewallModel.rollbackSecondsRemaining)
                    color: "#FFFFFF"
                    font.pixelSize: Theme.fsBody
                    font.weight: Font.DemiBold
                }
            }

            RowLayout {
                spacing: 12
                GfButton {
                    text: qsTr("Keep changes (Confirm)")
                    onClicked: FirewallModel.confirmTransaction()
                }
                GfButton {
                    text: qsTr("Revert now (Rollback)")
                    onClicked: FirewallModel.rollbackTransaction()
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Firewall status (UFW)")

        SettingRow {
            visible: !FirewallModel.unlocked
            symbol: "lock"
            heading: qsTr("Firewall configuration is locked")
            subtitle: qsTr("Administrative privileges (Polkit) are required to inspect and modify firewall rules")

            trailing: GfButton {
                text: qsTr("Unlock")
                onClicked: FirewallModel.unlock()
            }
        }

        SwitchRow {
            visible: FirewallModel.unlocked
            heading: qsTr("Firewall protection")
            subtitle: FirewallModel.enabled ? qsTr("Active • Incoming traffic is strictly filtered") : qsTr("Disabled • System ports are unfiltered")
            symbol: "shield"
            checked: FirewallModel.enabled
            onToggled: FirewallModel.setFirewallEnabled(checked)
        }

        ComboBoxRow {
            visible: FirewallModel.unlocked
            heading: qsTr("Default incoming policy")
            subtitle: qsTr("Deny silently drops incoming packets; Reject replies with ICMP unreachable")
            symbol: "shield-alert"
            model: [
                { text: qsTr("Deny (Silent drop, recommended)"), value: "deny" },
                { text: qsTr("Reject (Send ICMP port-unreachable)"), value: "reject" },
                { text: qsTr("Allow (Permissive)"), value: "allow" }
            ]
            currentIndex: FirewallModel.defaultIncoming === "reject" ? 1 : (FirewallModel.defaultIncoming === "allow" ? 2 : 0)
            onActivated: index => {
                const map = ["deny", "reject", "allow"]
                FirewallModel.setDefaultPolicy(map[index], FirewallModel.defaultOutgoing)
            }
        }
    }

    // --- SSH Lockout Warning Banner ---
    Rectangle {
        visible: FirewallModel.sshLockoutWarning
        Layout.fillWidth: true
        implicitHeight: lockoutCol.implicitHeight + 20
        radius: Theme.radiusCard
        color: "#421010"
        border.width: 1
        border.color: "#FF4444"

        ColumnLayout {
            id: lockoutCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            Text {
                text: qsTr("⛔ DANGER: Potential SSH Lockout Detected!")
                color: "#FF8888"
                font.pixelSize: Theme.fsSubtitle
                font.weight: Font.Bold
            }
            Text {
                text: qsTr("This action will block or remove port 22 (SSH). If you are accessing this machine remotely over SSH, your current session and remote management will be permanently severed.")
                color: "#FFFFFF"
                font.pixelSize: Theme.fsSmall
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }

    // --- Pending Action Preview ---
    Rectangle {
        visible: FirewallModel.pendingActionPreview.length > 0
        Layout.fillWidth: true
        implicitHeight: previewCol.implicitHeight + 20
        radius: Theme.radiusCard
        color: Theme.surfaceContainerLow
        border.width: 1
        border.color: Theme.primary

        ColumnLayout {
            id: previewCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Text {
                text: qsTr("Staged firewall modification:")
                color: Theme.primary
                font.pixelSize: Theme.fsSmall
                font.weight: Font.DemiBold
            }
            Text {
                text: FirewallModel.pendingActionPreview
                color: Theme.onSurfaceColor
                font.pixelSize: Theme.fsBody
                font.family: "monospace"
            }
            RowLayout {
                spacing: 8
                GfButton {
                    variant: "filled"
                    text: qsTr("Apply with 30s rollback safety")
                    onClicked: FirewallModel.applyStagedRule()
                }
                GfButton {
                    text: qsTr("Cancel")
                    onClicked: FirewallModel.cancelStagedRule()
                }
            }
        }
    }

    SettingsGroup {
        visible: FirewallModel.unlocked
        title: qsTr("Add port rule")

        SettingRow {
            symbol: "plus-circle"
            heading: qsTr("Rule parameters")
            subtitle: qsTr("Specify port number, protocol and firewall filter action")

            trailing: RowLayout {
                spacing: 8

                GfTextField {
                    id: portField
                    placeholderText: qsTr("Port (e.g. 8080)")
                    implicitWidth: 120
                }

                GfComboBox {
                    id: protoCombo
                    model: ["tcp", "udp"]
                    currentIndex: 0
                }

                GfComboBox {
                    id: actionCombo
                    model: [
                        { text: qsTr("ALLOW"), value: "allow" },
                        { text: qsTr("DENY"), value: "deny" },
                        { text: qsTr("REJECT"), value: "reject" }
                    ]
                    textRole: "text"
                    valueRole: "value"
                    currentIndex: 0
                }

                GfButton {
                    text: qsTr("Stage rule")
                    enabled: portField.text.trim().length > 0
                    onClicked: {
                        FirewallModel.stageAddRule(portField.text.trim(), protoCombo.currentText, actionCombo.currentValue)
                        portField.text = ""
                    }
                }
            }
        }
    }

    SettingsGroup {
        visible: FirewallModel.unlocked
        title: qsTr("Active firewall rules (numbered)")

        Repeater {
            model: FirewallModel.rules

            delegate: SettingRow {
                symbol: modelData.action === "ALLOW" ? "check-circle" : "slash"
                heading: "[" + modelData.number + "] " + modelData.to
                subtitle: modelData.action + " • From: " + modelData.from

                trailing: IconButton {
                    symbol: "trash-2"
                    tooltip: qsTr("Delete rule")
                    onClicked: FirewallModel.stageDeleteRule(modelData.number)
                }
            }
        }

        Item {
            visible: FirewallModel.rules.length === 0
            Layout.fillWidth: true
            implicitHeight: 60

            Text {
                anchors.centerIn: parent
                text: qsTr("No custom firewall rules active.")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsBody
            }
        }
    }
}
