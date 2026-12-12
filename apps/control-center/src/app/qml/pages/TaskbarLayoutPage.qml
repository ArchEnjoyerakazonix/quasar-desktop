import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

TaskbarPageBase {
    id: page

    // =========================================================================
    // Group 1: Screen Position & Orientation
    // =========================================================================
    SettingsGroup {
        title: qsTr("Position & orientation")

        ComboBoxRow {
            highlightKey: "appearance.sidebar.position"
            symbol: "layout-panel-top"
            heading: qsTr("Screen edge position")
            subtitle: qsTr("Attach bar to the top, bottom, or side edge of the desktop")
            model: [
                "Top Edge (Traditional Statusbar)",
                "Bottom Edge (Taskbar Style)",
                "Left Edge (Vertical Sidebar Rail)",
                "Right Edge (Right-hand Sidebar)"
            ]
            currentIndex: {
                if (currentPosition === "bottom") return 1
                if (currentPosition === "left") return 2
                if (currentPosition === "right") return 3
                return 0
            }
            onActivated: (index) => {
                const positions = ["top", "bottom", "left", "right"]
                Settings.setValue("appearance.sidebar.position", positions[index] || "top")
            }
        }

        ComboBoxRow {
            highlightKey: "appearance.sidebar.autohide"
            symbol: "eye"
            heading: qsTr("Visibility & autohide behavior")
            subtitle: qsTr("Control when the bar appears and when it slides away")
            model: [
                "Always Visible (Fixed exclusive zone)",
                "Smart Dodge (Hide on active window focus, reveal on edge hover)",
                "Always Autohide (Slide out when idle, reveal on cursor hover)"
            ]
            currentIndex: {
                if (currentAutohide === "dodge") return 1
                if (currentAutohide === "always") return 2
                return 0
            }
            onActivated: (index) => {
                const modes = ["none", "dodge", "always"]
                Settings.setValue("appearance.sidebar.autohide", modes[index] || "none")
            }
        }

        SliderRow {
            highlightKey: "appearance.sidebar.height"
            symbol: "ruler"
            heading: qsTr("Bar thickness")
            subtitle: qsTr("Height of a horizontal bar, width of a vertical one")
            from: 24
            to: 64
            stepSize: 2
            value: page.currentHeight
            suffix: " px"
            onMoved: Settings.setValue("appearance.sidebar.height", Math.round(value))
        }
    }

}
