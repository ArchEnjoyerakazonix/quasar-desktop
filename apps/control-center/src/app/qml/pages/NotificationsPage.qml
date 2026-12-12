import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // ---- Global Notification Settings ----
    SettingsGroup {
        title: qsTr("General notifications")

        SwitchRow {
            symbol: "moon"
            heading: qsTr("Do Not Disturb")
            subtitle: qsTr("Silence all notifications and suppress banners")
            checked: NotificationModel.dnd
            onToggled: NotificationModel.setDnd(checked)
        }

        SwitchRow {
            symbol: "notifications"
            heading: qsTr("Notification banners")
            subtitle: qsTr("Show alert popups on screen")
            checked: NotificationModel.banners
            onToggled: NotificationModel.setBanners(checked)
        }

        SwitchRow {
            symbol: "lock"
            heading: qsTr("Show on lock screen")
            subtitle: qsTr("Allow alerts while screen is locked")
            checked: NotificationModel.showOnLockScreen
            onToggled: NotificationModel.setShowOnLockScreen(checked)
        }

        SwitchRow {
            symbol: "sound"
            heading: qsTr("Play alert sound")
            subtitle: qsTr("Chime when notification arrives")
            checked: NotificationModel.playAlertSound
            onToggled: NotificationModel.setPlayAlertSound(checked)
        }

        // Test Notification Action
        SettingRow {
            symbol: "sparkles"
            heading: qsTr("Test notification")
            subtitle: NotificationModel.dnd 
                ? qsTr("Do Not Disturb is ON — test alert and sound are suppressed")
                : qsTr("Send a live test alert to verify settings and sound")
            interactive: !NotificationModel.dnd
            onClicked: NotificationModel.sendTestNotification()
            
            Text {
                text: qsTr("Send Test")
                color: NotificationModel.dnd ? Theme.onSurfaceVariantColor : Theme.primary
                font.pixelSize: Theme.fsBody
                font.weight: Font.DemiBold
                opacity: NotificationModel.dnd ? 0.5 : 1.0
                Layout.rightMargin: 16
            }
        }
    }

    // ---- Focus & Rules ----
    SettingsGroup {
        title: qsTr("Focus assist")

        SwitchRow {
            symbol: "desktop"
            heading: qsTr("Suppress during fullscreen")
            subtitle: qsTr("Automatically enable Do Not Disturb in games or videos")
            checked: NotificationModel.suppressFullscreen
            onToggled: NotificationModel.setSuppressFullscreen(checked)
        }

        ComboBoxRow {
            symbol: "about"
            heading: qsTr("Notification duration")
            subtitle: qsTr("How long banners remain on screen")
            model: ["5 seconds (Default)", "7 seconds", "10 seconds", "15 seconds", "Stay until dismissed"]
            currentIndex: NotificationModel.durationIndex
            onActivated: index => NotificationModel.setDurationIndex(index)
        }
    }

    // ---- Per-App Permissions ----
    SettingsGroup {
        title: qsTr("App permissions")

        SwitchRow {
            symbol: "sparkles"
            heading: qsTr("Quasar Desktop")
            subtitle: qsTr("System updates, hotkey conflicts, battery alerts")
            checked: NotificationModel.appQuasar
            onToggled: NotificationModel.setAppQuasar(checked)
        }

        SwitchRow {
            symbol: "search"
            heading: qsTr("Web Browser")
            subtitle: qsTr("Push notifications and downloads")
            checked: NotificationModel.appBrowser
            onToggled: NotificationModel.setAppBrowser(checked)
        }

        SwitchRow {
            symbol: "code"
            heading: qsTr("Terminal & Development")
            subtitle: qsTr("Task completion and compilation alerts")
            checked: NotificationModel.appTerminal
            onToggled: NotificationModel.setAppTerminal(checked)
        }

        SwitchRow {
            symbol: "accounts"
            heading: qsTr("Messaging & Social")
            subtitle: qsTr("Chat messages and call alerts")
            checked: NotificationModel.appMessaging
            onToggled: NotificationModel.setAppMessaging(checked)
        }
    }
}
