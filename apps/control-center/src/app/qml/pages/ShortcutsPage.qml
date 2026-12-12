import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Hyprland Keybinds & Conflicts")

        SettingRow {
            symbol: "command"
            heading: qsTr("Registered Keybinds")
            subtitle: qsTr("%1 active binds registered · %2 conflict(s) detected").arg(ShortcutsModel.totalBinds).arg(ShortcutsModel.conflictCount)

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: ShortcutsModel.refresh()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            GfTextField {
                id: searchBox
                Layout.fillWidth: true
                placeholderText: qsTr("Search by key, modifier or command...")
                onTextChanged: ShortcutsModel.searchQuery = text
            }

            GfComboBox {
                model: ShortcutsModel.categories
                Layout.preferredWidth: 180
                onActivated: {
                    ShortcutsModel.filterCategory = currentText
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Keybind List")

        ListView {
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 520)
            clip: true
            model: ShortcutsModel
            spacing: 6

            delegate: Rectangle {
                width: ListView.view.width
                implicitHeight: 54
                radius: Theme.radiusCard
                color: model.conflictState === "conflict" ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.12) : Theme.surfaceContainer
                border.color: model.conflictState === "conflict" ? Theme.danger : "transparent"
                border.width: model.conflictState === "conflict" ? 1 : 0

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14

                    Rectangle {
                        implicitWidth: keyLabel.implicitWidth + 16
                        implicitHeight: 28
                        radius: 6
                        color: Theme.surfaceContainerHighest

                        Text {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: (model.modStr !== "" ? model.modStr + " + " : "") + model.key
                            color: Theme.primary
                            font.pixelSize: Theme.fsBody
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: model.dispatcher + (model.arg !== "" ? "  " + model.arg : "")
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: model.conflictState !== "none"
                            text: model.conflictDetail
                            color: model.conflictState === "conflict" ? Theme.danger : Theme.warning
                            font.pixelSize: Theme.fsCaption
                        }
                    }

                    StatusPill {
                        text: model.category
                        tone: "neutral"
                    }

                    GfButton {
                        text: qsTr("Change…")
                        onClicked: {
                            capture.reset()
                            capture.dispatcher = model.dispatcher
                            capture.arg = model.arg
                            capture.replacing = true
                            captureDialog.open()
                        }
                    }

                    GfButton {
                        variant: "danger"
                        visible: model.isUserCustom
                        text: qsTr("Remove")
                        onClicked: ShortcutsModel.removeBinding(model.modStr, model.key)
                    }
                }
            }
        }
    }

    QtObject {
        id: capture
        property string mods: ""
        property string key: ""
        property string dispatcher: "exec"
        property string arg: ""
        property bool replacing: false

        function reset() {
            mods = ""
            key = ""
            dispatcher = "exec"
            arg = ""
            replacing = false
        }
    }

    Dialog {
        id: captureDialog
        title: capture.replacing ? qsTr("Change shortcut") : qsTr("New shortcut")
        modal: true
        anchors.centerIn: Overlay.overlay
        width: 460
        standardButtons: Dialog.Ok | Dialog.Cancel

        onOpened: keyCatcher.forceActiveFocus()
        onAccepted: ShortcutsModel.setBinding(capture.mods, capture.key,
                                              capture.dispatcher, capture.arg)

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            Text {
                text: qsTr("Press the key combination you want to use.")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsCaption
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            // Focus target that turns a real key press into MODS + KEY.
            Rectangle {
                id: keyCatcher
                Layout.fillWidth: true
                implicitHeight: 56
                radius: Theme.radiusCard
                color: Theme.surfaceContainerHigh
                border.width: activeFocus ? 2 : 1
                border.color: activeFocus ? Theme.primary : Theme.outlineVariant
                focus: true

                Text {
                    anchors.centerIn: parent
                    text: capture.key.length > 0
                          ? (capture.mods.length > 0 ? capture.mods + " + " + capture.key : capture.key)
                          : qsTr("Waiting for a key…")
                    color: capture.key.length > 0 ? Theme.onSurfaceColor : Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsSubtitle
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: keyCatcher.forceActiveFocus()
                }

                Keys.onPressed: event => {
                    // Modifier presses on their own only update the preview.
                    const mods = []
                    if (event.modifiers & Qt.MetaModifier) mods.push("SUPER")
                    if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
                    if (event.modifiers & Qt.AltModifier) mods.push("ALT")
                    if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")
                    capture.mods = mods.join(" ")

                    const modifierKeys = [Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Control,
                                          Qt.Key_Alt, Qt.Key_Shift, Qt.Key_Meta, Qt.Key_AltGr]
                    if (modifierKeys.indexOf(event.key) === -1 && event.text.length > 0) {
                        capture.key = event.text.toUpperCase().trim()
                    } else if (modifierKeys.indexOf(event.key) === -1) {
                        capture.key = String(event.key)
                    }
                    event.accepted = true
                }
            }

            Text {
                visible: capture.key.length > 0 && ShortcutsModel.conflictFor(capture.mods, capture.key).length > 0
                text: qsTr("Currently runs: %1").arg(ShortcutsModel.conflictFor(capture.mods, capture.key))
                color: Theme.warning
                font.pixelSize: Theme.fsCaption
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                GfComboBox {
                    Layout.preferredWidth: 160
                    model: ["exec", "workspace", "global", "killactive", "togglefloating", "fullscreen"]
                    currentIndex: Math.max(0, model.indexOf(capture.dispatcher))
                    onActivated: index => capture.dispatcher = model[index]
                }

                GfTextField {
                    Layout.fillWidth: true
                    placeholderText: qsTr("Argument, e.g. kitty or 3")
                    text: capture.arg
                    onTextChanged: capture.arg = text
                }
            }
        }
    }

    Connections {
        target: ShortcutsModel
        function onBindingResult(success, message) {
            Settings.showMessage(message, !success)
        }
    }
}
