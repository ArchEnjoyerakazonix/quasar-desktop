import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    readonly property bool usingQml: ShellConfigModel.wallpaperHub === "qml"

    // Выбор читает скрипт запуска, привязанный к Super+W, — поэтому сама
    // комбинация здесь не настраивается: меняется только то, что она открывает.
    SettingsGroup {
        title: qsTr("Picker opened by Super+W")

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.cardGap

            EngineCard {
                Layout.fillWidth: true
                symbol: "gallery-thumbnails"
                title: qsTr("QuickSwitcher")
                description: qsTr("Grid of thumbnails with a vertical rail of actions")
                note: qsTr("The Electron build")
                selected: !page.usingQml
                onClicked: ShellConfigModel.wallpaperHub = "quickswitcher"
            }

            EngineCard {
                Layout.fillWidth: true
                symbol: "layers"
                title: qsTr("QuickSwitcher QML")
                description: qsTr("The same hub rewritten on Quickshell: no browser engine behind it")
                note: qsTr("~/Projects/wallpaper-hub/qml-switcher")
                selected: page.usingQml
                onClicked: ShellConfigModel.wallpaperHub = "qml"
            }
        }
    }

    SettingsGroup {
        title: qsTr("Elsewhere")

        NavRow {
            symbol: "wallpaper"
            heading: qsTr("Wallpaper")
            subtitle: qsTr("Gallery, slideshow and per-monitor backgrounds")
            target: "personalization/wallpaper"
        }

        NavRow {
            symbol: "keyboard"
            heading: qsTr("Keyboard shortcuts")
            subtitle: qsTr("Change which keys open the picker")
            target: "input/shortcuts"
        }
    }
}
