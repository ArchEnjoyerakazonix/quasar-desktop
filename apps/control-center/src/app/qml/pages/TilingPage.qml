import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Layout engine")

        ComboBoxRow {
            heading: qsTr("Tiling layout")
            subtitle: qsTr("Dwindle is Fibonacci spiral tiling; Master keeps a primary focal window")
            symbol: "columns"
            model: [
                { text: qsTr("Dwindle (Fibonacci split)"), value: "dwindle" },
                { text: qsTr("Master (Stack & column)"), value: "master" },
                { text: qsTr("Floating (Traditional)"), value: "floating" }
            ]
            currentIndex: HyprlandDesktopModel.layout === "master" ? 1 : (HyprlandDesktopModel.layout === "floating" ? 2 : 0)
            onActivated: index => {
                const map = ["dwindle", "master", "floating"]
                HyprlandDesktopModel.layout = map[index]
            }
        }

        SwitchRow {
            visible: HyprlandDesktopModel.layout === "dwindle"
            heading: qsTr("Preserve split")
            subtitle: qsTr("Keep window split directions intact when adjacent windows close")
            symbol: "split"
            checked: HyprlandDesktopModel.preserveSplit
            onToggled: HyprlandDesktopModel.preserveSplit = checked
        }

        SwitchRow {
            visible: HyprlandDesktopModel.layout === "dwindle"
            heading: qsTr("Smart split")
            subtitle: qsTr("Determine window split direction based on cursor position")
            symbol: "crosshair"
            checked: HyprlandDesktopModel.smartSplit
            onToggled: HyprlandDesktopModel.smartSplit = checked
        }
    }

    SettingsGroup {
        title: qsTr("Gaps & Spacing")

        SliderRow {
            heading: qsTr("Inner gaps")
            subtitle: qsTr("Space between adjacent tiled windows")
            symbol: "minimize-2"
            from: 0
            to: 32
            stepSize: 1
            value: HyprlandDesktopModel.gapsIn
            suffix: " px"
            onMoved: HyprlandDesktopModel.gapsIn = Math.round(value)
        }

        SliderRow {
            heading: qsTr("Outer gaps")
            subtitle: qsTr("Space between windows and screen edges")
            symbol: "maximize-2"
            from: 0
            to: 48
            stepSize: 1
            value: HyprlandDesktopModel.gapsOut
            suffix: " px"
            onMoved: HyprlandDesktopModel.gapsOut = Math.round(value)
        }

        SliderRow {
            heading: qsTr("Border size")
            subtitle: qsTr("Thickness of active and inactive window frames")
            symbol: "square"
            from: 0
            to: 8
            stepSize: 1
            value: HyprlandDesktopModel.borderSize
            suffix: " px"
            onMoved: HyprlandDesktopModel.borderSize = Math.round(value)
        }
    }

    SettingsGroup {
        title: qsTr("Focus & window policy")

        ComboBoxRow {
            heading: qsTr("Focus follows mouse")
            subtitle: qsTr("Window focus changes automatically when moving the cursor")
            symbol: "mouse-pointer"
            model: [
                { text: qsTr("Disabled (Click to focus)"), value: 0 },
                { text: qsTr("Loose (Cursor hover activates)"), value: 1 },
                { text: qsTr("Strict (Bound to window boundaries)"), value: 2 }
            ]
            currentIndex: Math.min(2, Math.max(0, HyprlandDesktopModel.followMouse))
            onActivated: index => HyprlandDesktopModel.followMouse = index
        }

        SwitchRow {
            heading: qsTr("Float on top")
            subtitle: qsTr("Always keep floating windows above tiled windows")
            symbol: "layers"
            checked: HyprlandDesktopModel.floatOnTop
            onToggled: HyprlandDesktopModel.floatOnTop = checked
        }
    }
}
