import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Touchpad gestures")

        SwitchRow {
            heading: qsTr("Workspace swipe")
            subtitle: qsTr("Swipe horizontally with multiple fingers to slide between workspaces")
            symbol: "hand"
            checked: HyprlandDesktopModel.workspaceSwipe
            onToggled: HyprlandDesktopModel.workspaceSwipe = checked
        }

        ComboBoxRow {
            visible: HyprlandDesktopModel.workspaceSwipe
            heading: qsTr("Swipe finger count")
            subtitle: qsTr("Number of fingers required to trigger the workspace swipe")
            symbol: "sliders"
            model: [
                { text: qsTr("3 fingers (recommended)"), value: 3 },
                { text: qsTr("4 fingers"), value: 4 }
            ]
            currentIndex: HyprlandDesktopModel.swipeFingers === 4 ? 1 : 0
            onActivated: index => HyprlandDesktopModel.swipeFingers = (index === 1 ? 4 : 3)
        }

        SliderRow {
            visible: HyprlandDesktopModel.workspaceSwipe
            heading: qsTr("Swipe distance sensitivity")
            subtitle: qsTr("Distance in pixels needed to trigger a workspace transition (lower is faster)")
            symbol: "move"
            from: 100
            to: 600
            stepSize: 25
            value: HyprlandDesktopModel.swipeDistance
            suffix: " px"
            onMoved: HyprlandDesktopModel.swipeDistance = Math.round(value)
        }

        SwitchRow {
            visible: HyprlandDesktopModel.workspaceSwipe
            heading: qsTr("Invert swipe direction")
            subtitle: qsTr("Reverse the swipe motion axis (natural swipe)")
            symbol: "repeat"
            checked: HyprlandDesktopModel.swipeInvert
            onToggled: HyprlandDesktopModel.swipeInvert = checked
        }
    }

    SettingsGroup {
        title: qsTr("Pinch & overview gestures")

        SwitchRow {
            heading: qsTr("Pinch to open Overview")
            subtitle: qsTr("Pinch inward with 3 or 4 fingers to toggle the 3D window switcher")
            symbol: "maximize"
            checked: HyprlandDesktopModel.pinchOverview
            onToggled: HyprlandDesktopModel.pinchOverview = checked
        }
    }
}
