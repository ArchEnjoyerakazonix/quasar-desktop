import QtQuick
import QtQuick.Layouts
import Quasar.App

PageScaffold {
    id: page

    SettingsGroup {
        title: page.meta.subtitle !== undefined ? page.meta.subtitle : ""

        SettingRow {
            symbol: page.meta.icon !== undefined ? page.meta.icon : "brick-wall"
            heading: qsTr("Not wired up yet")
            subtitle: page.meta.phase !== undefined && page.meta.phase !== ""
                      ? qsTr("Scheduled for %1").arg(page.meta.phase)
                      : qsTr("Backend lands in Phase 3")
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: 2
        wrapMode: Text.WordWrap
        color: Theme.onSurfaceVariantColor
        font.pixelSize: Theme.fsCaption
        text: qsTr("This screen is routed and searchable already. Once SettingsStore and the backends exist, only the body of this file changes — navigation, breadcrumb and deep links keep working.")
    }
}
