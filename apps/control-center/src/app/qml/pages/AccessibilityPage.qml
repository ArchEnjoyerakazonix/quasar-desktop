import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Text size & contrast")

        SwitchRow {
            heading: qsTr("Large text")
            subtitle: qsTr("A preset that moves the text scale below to 125%")
            symbol: "zoom-in"
            checked: AccessibilityModel.largeText
            onToggled: AccessibilityModel.largeText = checked
        }

        SliderRow {
            heading: qsTr("Text scale")
            subtitle: qsTr("Applies to this app and to desktop applications that follow the system scale")
            symbol: "type"
            from: 100
            to: 175
            stepSize: 5
            value: Math.round(AccessibilityModel.fontScale * 100)
            suffix: "%"
            onMoved: AccessibilityModel.fontScale = value / 100.0
        }

        SwitchRow {
            heading: qsTr("High contrast")
            subtitle: qsTr("Stronger borders and text contrast, no subtle transparency")
            symbol: "sun"
            checked: AccessibilityModel.highContrast
            onToggled: AccessibilityModel.highContrast = checked
        }

        NavRow {
            symbol: "type"
            heading: qsTr("Interface font")
            subtitle: qsTr("Family, base size and rendering live with the fonts settings")
            target: "personalization/fonts"
        }
    }

    SettingsGroup {
        title: qsTr("Motion")

        SwitchRow {
            heading: qsTr("Reduce motion")
            subtitle: qsTr("Minimise sliding, scaling and parallax across the desktop and this app")
            symbol: "activity"
            checked: AccessibilityModel.reduceMotion
            onToggled: AccessibilityModel.reduceMotion = checked
        }

        SwitchRow {
            heading: qsTr("Window open and close animations")
            subtitle: qsTr("Smooth window opening, closing and retiling transitions")
            symbol: "layout"
            enabled: !AccessibilityModel.reduceMotion
            checked: AccessibilityModel.windowAnimations
            onToggled: AccessibilityModel.windowAnimations = checked
        }

        NavRow {
            symbol: "sparkles"
            heading: qsTr("Animation speed & curves")
            subtitle: qsTr("How fast and how springy the motion is")
            target: "personalization/effects"
        }
    }

    SettingsGroup {
        title: qsTr("Pointer")

        SliderRow {
            heading: qsTr("Hide the pointer when idle")
            subtitle: qsTr("How long the pointer stays visible while you type or sit still")
            symbol: "clock"
            from: 0
            to: 15
            stepSize: 1
            value: AccessibilityModel.cursorTimeout
            suffix: AccessibilityModel.cursorTimeout === 0 ? qsTr(" (never)") : qsTr(" s")
            onMoved: AccessibilityModel.cursorTimeout = value
        }

        // Size and theme have one owner: Personalization → Icons & cursors.
        NavRow {
            symbol: "mouse-pointer-2"
            heading: qsTr("Pointer size & theme")
            subtitle: qsTr("Currently %1 px").arg(AccessibilityModel.cursorSize)
            target: "personalization/cursors"
        }

        NavRow {
            symbol: "mouse"
            heading: qsTr("Pointer speed & buttons")
            subtitle: qsTr("Tracking speed, acceleration and button order")
            target: "devices/mouse"
        }
    }
}
