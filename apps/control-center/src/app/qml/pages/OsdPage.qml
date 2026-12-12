import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // Everything about the bar itself now lives under Personalization → Taskbar;
    // this page owns the other shell surfaces: banners and on-screen displays.
    SettingsGroup {
        title: qsTr("Notification banners")

        ComboBoxRow {
            symbol: "notifications"
            heading: qsTr("Banner corner")
            subtitle: qsTr("Screen corner where toast notifications appear")
            model: [qsTr("Top right (default)"), qsTr("Top left"), qsTr("Bottom right"), qsTr("Bottom left"), qsTr("Centre")]
            currentIndex: {
                switch (ShellConfigModel.osdAnchor) {
                    case "topLeft": return 1
                    case "bottomRight": return 2
                    case "bottomLeft": return 3
                    case "center": return 4
                    default: return 0
                }
            }
            onActivated: (index) => {
                const anchors = ["topRight", "topLeft", "bottomRight", "bottomLeft", "center"]
                ShellConfigModel.setOsdAnchor(anchors[index] || "topRight")
            }
        }

        NavRow {
            symbol: "bell"
            heading: qsTr("Notification behaviour")
            subtitle: qsTr("Do not disturb, per-app permissions and history")
            target: "system/notifications"
        }
    }

    SettingsGroup {
        title: qsTr("On-screen display")

        ComboBoxRow {
            symbol: "sound"
            heading: qsTr("Volume and brightness OSD")
            subtitle: qsTr("How the badge shown while changing volume or brightness looks")
            model: [qsTr("Compact pill near the bar"), qsTr("Large centred card"), qsTr("Full-width banner")]
            currentIndex: {
                if (ShellConfigModel.osdStyle === "banner") return 2
                if (ShellConfigModel.osdStyle === "centered" || ShellConfigModel.osdStyle === "card") return 1
                return 0
            }
            onActivated: (index) => {
                const styles = ["compact", "centered", "banner"]
                ShellConfigModel.setOsdStyle(styles[index] || "compact")
            }
        }
    }
}
