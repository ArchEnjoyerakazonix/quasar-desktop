import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Primary mouse settings")

        SliderRow {
            heading: qsTr("Pointer speed")
            subtitle: qsTr("Cursor movement sensitivity")
            symbol: "mouse-pointer"
            from: -1.0
            to: 1.0
            stepSize: 0.1
            value: InputDeviceModel.mouseSensitivity
            onMoved: InputDeviceModel.mouseSensitivity = value
        }

        ComboBoxRow {
            heading: qsTr("Acceleration profile")
            subtitle: qsTr("Adaptive dynamically scales speed with hand velocity; Flat preserves 1:1 raw input")
            symbol: "zap"
            model: [
                { text: qsTr("Adaptive (Default)"), value: "adaptive" },
                { text: qsTr("Flat (Raw 1:1, ideal for gaming)"), value: "flat" },
                { text: qsTr("Custom"), value: "custom" }
            ]
            currentIndex: InputDeviceModel.mouseAccelProfile === "flat" ? 1 : (InputDeviceModel.mouseAccelProfile === "custom" ? 2 : 0)
            onActivated: index => {
                const arr = ["adaptive", "flat", "custom"]
                InputDeviceModel.mouseAccelProfile = arr[index]
            }
        }

        SwitchRow {
            heading: qsTr("Primary button")
            subtitle: qsTr("Swap left and right buttons for left-handed use")
            symbol: "repeat"
            checked: InputDeviceModel.mouseLeftHanded
            onToggled: InputDeviceModel.mouseLeftHanded = checked
        }

        SwitchRow {
            heading: qsTr("Middle click emulation")
            subtitle: qsTr("Clicking both left and right buttons simultaneously acts as middle click")
            symbol: "sliders"
            checked: InputDeviceModel.mouseMiddleEmulation
            onToggled: InputDeviceModel.mouseMiddleEmulation = checked
        }
    }

    SettingsGroup {
        title: qsTr("Scrolling")

        SliderRow {
            heading: qsTr("Mouse wheel scroll speed")
            subtitle: qsTr("Multiplier applied to mouse scroll wheel ticks")
            symbol: "arrow-up-down"
            from: 0.5
            to: 3.0
            stepSize: 0.1
            value: InputDeviceModel.mouseScrollFactor
            onMoved: InputDeviceModel.mouseScrollFactor = value
        }
    }
}
