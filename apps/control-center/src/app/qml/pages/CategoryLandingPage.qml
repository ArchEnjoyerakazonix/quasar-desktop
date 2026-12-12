import QtQuick
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    PageFilterModel {
        id: children
        sourceModel: Pages.model
        category: page.meta.id !== undefined ? page.meta.id : ""
    }

    SettingsGroup {
        Repeater {
            model: children

            delegate: Component {
                NavRow {
                    symbol: model.symbol
                    heading: model.title
                    subtitle: page.subtitleFor(model.subtitle, model.enabled)
                    target: model.id
                    opacity: model.enabled ? 1.0 : 0.45
                    interactive: model.enabled
                }
            }
        }
    }

    function subtitleFor(text, isEnabled) {
        return isEnabled ? text : text + qsTr("  ·  requires the v1.1 system helper")
    }
}
