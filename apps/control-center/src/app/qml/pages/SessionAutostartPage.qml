import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Display Manager & Login")

        SettingRow {
            symbol: "power"
            heading: qsTr("Display Manager")
            subtitle: qsTr("Current DM service: %1").arg(SessionModel.displayManager)
        }

        SettingRow {
            symbol: "monitor"
            heading: qsTr("Current Wayland Session")
            subtitle: qsTr("%1 (%2)").arg(SessionModel.currentSession).arg(SessionModel.sessionType)
        }

        SwitchRow {
            heading: qsTr("Automatic Login")
            subtitle: SessionModel.autologinEnabled
                ? qsTr("Auto-login enabled for user '%1'").arg(SessionModel.autologinUser)
                : qsTr("Require password on display manager startup")
            symbol: "log-in"
            checked: SessionModel.autologinEnabled
            onToggled: SessionModel.setAutologin(checked, ProfileModel.username)
        }
    }
}
