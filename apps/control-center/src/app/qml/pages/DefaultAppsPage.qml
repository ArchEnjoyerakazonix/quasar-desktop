import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("System Default Applications")

        Repeater {
            model: DefaultAppsModel.categories

            delegate: SettingRow {
                symbol: modelData.icon || "layout-grid"
                heading: modelData.name
                subtitle: modelData.currentApp !== "" ? modelData.currentApp : qsTr("None selected")

                trailing: GfComboBox {
                    model: modelData.availableApps
                    textRole: "name"
                    valueRole: "desktop"
                    Layout.preferredWidth: 220

                    currentIndex: {
                        for (let i = 0; i < count; ++i) {
                            if (model[i].desktop === modelData.currentApp) return i
                        }
                        return 0
                    }

                    onActivated: {
                        DefaultAppsModel.setDefaultApp(modelData.id, currentValue)
                    }
                }
            }
        }
    }
}
