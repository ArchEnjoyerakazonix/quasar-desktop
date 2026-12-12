import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("XDG Desktop Portal & App Access")

        SettingRow {
            symbol: "shield"
            heading: qsTr("Active Desktop Portal")
            subtitle: qsTr("Backend implementation: %1").arg(PortalModel.backendImplementation)

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Probe")
                icon.name: "refresh-cw"
                onClicked: PortalModel.refresh()
            }
        }
    }

    SettingsGroup {
        title: qsTr("Portal Capabilities & Permissions")

        Repeater {
            model: PortalModel.portals

            delegate: SettingRow {
                symbol: modelData.icon || "lock"
                heading: modelData.name
                subtitle: modelData.isAvailable
                          ? qsTr("%1 \u00b7 interface version %2").arg(modelData.persistence).arg(modelData.version)
                          : qsTr("%1 \u00b7 not offered by the running portal").arg(modelData.persistence)

                trailing: StatusPill {
                    text: modelData.isAvailable ? qsTr("Available") : qsTr("Inactive")
                    tone: modelData.isAvailable ? "success" : "neutral"
                }
            }
        }
    }
}
