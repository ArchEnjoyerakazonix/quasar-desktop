import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Keyboard Layouts")

        Repeater {
            model: KeyboardModel.activeLayouts

            delegate: SettingRow {
                symbol: "languages"
                heading: modelData.name
                subtitle: qsTr("XKB Code: %1%2").arg(modelData.code).arg(index === 0 ? qsTr(" · Primary Layout") : "")

                trailing: RowLayout {
                    spacing: 6

                    GfButton {
                        text: "↑"
                        enabled: index > 0
                        onClicked: KeyboardModel.moveLayout(index, index - 1)
                    }

                    GfButton {
                        text: "↓"
                        enabled: index < KeyboardModel.activeLayouts.length - 1
                        onClicked: KeyboardModel.moveLayout(index, index + 1)
                    }

                    GfButton {
                        variant: "danger"
                        text: qsTr("Remove")
                        enabled: KeyboardModel.activeLayouts.length > 1
                        onClicked: KeyboardModel.removeLayout(index)
                    }
                }
            }
        }

        SettingRow {
            symbol: "plus-circle"
            heading: qsTr("Add Keyboard Layout")
            subtitle: qsTr("Select an available layout definition from the XKB catalog")

            trailing: GfComboBox {
                id: addLayoutCombo
                model: KeyboardModel.catalogLayouts
                textRole: "name"
                valueRole: "code"
                Layout.preferredWidth: 200

                onActivated: {
                    KeyboardModel.addLayout(currentValue)
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Switching & Shortcuts")

        SettingRow {
            symbol: "command"
            heading: qsTr("Switch Layout Shortcut")
            subtitle: qsTr("Hardware keyboard combination to toggle between configured layouts")

            trailing: GfComboBox {
                model: [
                    { name: "Alt + Shift", value: "grp:alt_shift_toggle" },
                    { name: "Super + Space", value: "grp:win_space_toggle" },
                    { name: "Ctrl + Shift", value: "grp:ctrl_shift_toggle" },
                    { name: "Caps Lock", value: "grp:caps_toggle" }
                ]
                textRole: "name"
                valueRole: "value"
                Layout.preferredWidth: 200

                currentIndex: {
                    for (let i = 0; i < count; ++i) {
                        if (model[i].value === KeyboardModel.switchOption) return i
                    }
                    return 0
                }

                onActivated: {
                    KeyboardModel.switchOption = model[currentIndex].value
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Typing & Key Repeat")

        SliderRow {
            heading: qsTr("Key Repeat Rate")
            subtitle: qsTr("Number of character repetitions generated per second")
            symbol: "sliders"
            from: 10
            to: 60
            stepSize: 1
            value: KeyboardModel.repeatRate
            suffix: " cps"
            onMoved: KeyboardModel.repeatRate = value
        }

        SliderRow {
            heading: qsTr("Repeat Delay")
            subtitle: qsTr("Delay before key repeats begin when holding a key down")
            symbol: "clock"
            from: 200
            to: 1000
            stepSize: 50
            value: KeyboardModel.repeatDelay
            suffix: " ms"
            onMoved: KeyboardModel.repeatDelay = value
        }

        SwitchRow {
            heading: qsTr("NumLock on Startup")
            subtitle: qsTr("Automatically enable the numeric keypad when logging into the desktop")
            symbol: "hash"
            checked: KeyboardModel.numlockOnBoot
            onToggled: KeyboardModel.numlockOnBoot = checked
        }
    }
}
