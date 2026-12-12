import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Taps & Clicks")

        SwitchRow {
            heading: qsTr("Tap to click")
            subtitle: qsTr("Tap the touchpad with 1 finger for left click, 2 fingers for right click")
            symbol: "hand"
            checked: InputDeviceModel.touchpadTapToClick
            onToggled: InputDeviceModel.touchpadTapToClick = checked
        }

        SwitchRow {
            heading: qsTr("Tap and drag")
            subtitle: qsTr("Double-tap and hold to drag windows and selections")
            symbol: "move"
            checked: InputDeviceModel.touchpadTapAndDrag
            onToggled: InputDeviceModel.touchpadTapAndDrag = checked
        }

        SwitchRow {
            heading: qsTr("Clickfinger behavior")
            subtitle: qsTr("Physical click with 2 fingers performs right-click anywhere on the pad")
            symbol: "mouse-pointer"
            checked: InputDeviceModel.touchpadClickfinger
            onToggled: InputDeviceModel.touchpadClickfinger = checked
        }

        SwitchRow {
            heading: qsTr("Disable while typing (DWT)")
            subtitle: qsTr("Temporarily suspend touchpad tracking while pressing keyboard keys")
            symbol: "keyboard"
            checked: InputDeviceModel.touchpadDwt
            onToggled: InputDeviceModel.touchpadDwt = checked
        }
    }

    SettingsGroup {
        title: qsTr("Scrolling & Pointer")

        SwitchRow {
            heading: qsTr("Natural scrolling")
            subtitle: qsTr("Content moves in the same direction as your fingers (macOS style)")
            symbol: "repeat"
            checked: InputDeviceModel.touchpadNaturalScroll
            onToggled: InputDeviceModel.touchpadNaturalScroll = checked
        }

        SliderRow {
            heading: qsTr("Touchpad pointer speed")
            subtitle: qsTr("Tracking speed for touchpad cursor motion")
            symbol: "zap"
            from: -1.0
            to: 1.0
            stepSize: 0.1
            value: InputDeviceModel.touchpadSensitivity
            onMoved: InputDeviceModel.touchpadSensitivity = value
        }

        SliderRow {
            heading: qsTr("Touchpad scroll speed")
            subtitle: qsTr("Multiplier for 2-finger scroll velocity")
            symbol: "arrow-up-down"
            from: 0.5
            to: 3.0
            stepSize: 0.1
            value: InputDeviceModel.touchpadScrollFactor
            onMoved: InputDeviceModel.touchpadScrollFactor = value
        }
    }
}
