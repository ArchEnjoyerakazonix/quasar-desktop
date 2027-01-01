import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

// Personalization > Themes.
//
// A theme is a bundle of ordinary settings, so applying one is undoable like
// anything else, and the fine-tuning group below keeps working afterwards --
// adjusting a value is not "breaking" the theme.
PageScaffold {
    id: page

    property var meta

    SettingsValue { id: colorScheme; path: "appearance.colorScheme" }
    SettingsValue { id: accentColor; path: "appearance.accentColor" }
    SettingsValue { id: cornerRadius; path: "appearance.cornerRadius" }

    Connections {
        target: Themes

        function onError(message) {
            Settings.showMessage(message)
        }

        function onThemeApplied(themeId) {
            // The store already queued an undoable transaction; this is just
            // the confirmation that something happened.
            Settings.showMessage(qsTr("Theme applied"))
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: qsTr("%1 themes available").arg(Themes.count)
            color: Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsCaption
            font.family: Theme.fontFamily
        }

        GfButton {
            variant: "filled"
            text: qsTr("Import\u2026")
            onClicked: importDialog.open()
        }

        GfButton {
            variant: "filled"
            text: qsTr("Save current\u2026")
            onClicked: saveDialog.open()
        }
    }

    SettingsGroup {
        title: qsTr("Themes")

        GridView {
            id: grid

            Layout.fillWidth: true

            readonly property int columns: Math.max(2, Math.min(3, Math.floor(width / 260)))

            cellWidth: width / columns
            cellHeight: 204
            implicitHeight: Math.ceil(Themes.count / columns) * cellHeight
            interactive: false

            model: Themes

            delegate: Item {
                id: delegateRoot
                required property string themeId
                required property string name
                required property string author
                required property string description
                required property color accent
                required property color surface
                required property bool isDark
                required property bool isBuiltin
                required property bool isCurrent

                width: grid.cellWidth
                height: grid.cellHeight

                ThemeCard {
                    anchors.fill: parent

                    themeId: delegateRoot.themeId
                    name: delegateRoot.name
                    author: delegateRoot.author
                    description: delegateRoot.description
                    accent: delegateRoot.accent
                    surfaceColor: delegateRoot.surface
                    isDark: delegateRoot.isDark
                    isBuiltin: delegateRoot.isBuiltin
                    isCurrent: delegateRoot.isCurrent

                    onClicked: Themes.apply(delegateRoot.themeId)
                    onExportRequested: {
                        exportDialog.themeId = delegateRoot.themeId
                        exportDialog.currentFile = "file://" + delegateRoot.themeId + ".json"
                        exportDialog.open()
                    }
                    onDeleteRequested: {
                        deleteDialog.themeId = delegateRoot.themeId
                        deleteDialog.themeName = delegateRoot.name
                        deleteDialog.open()
                    }
                }
            }
        }
    }

    // Adjustments live on the same page as the presets: picking a theme and
    // then nudging the accent is one continuous action, not two screens.
    SettingsGroup {
        title: qsTr("Fine tuning")

        SettingRow {
            symbol: "moon"
            heading: qsTr("Colour scheme")
            subtitle: qsTr("Dark, light, or follow the time of day")

            GfComboBox {
                model: ["dark", "light", "auto"]
                currentIndex: Math.max(0, model.indexOf(colorScheme.value))
                onActivated: colorScheme.value = model[currentIndex]
            }
        }

        SettingRow {
            symbol: "colors"
            heading: qsTr("Accent colour")
            subtitle: accentColor.value || qsTr("Default")

            Rectangle {
                width: 28
                height: 28
                radius: 14
                color: accentColor.value || Theme.primary
                border.width: 1
                border.color: Theme.outline

                TapHandler {
                    onTapped: colorDialog.open()
                }
            }
        }

        SliderRow {
            symbol: "window-maximize"
            heading: qsTr("Corner radius")
            subtitle: qsTr("Applies to windows and shell surfaces")
            from: 0
            to: 20
            stepSize: 1
            suffix: qsTr(" px")
            value: cornerRadius.value ?? 12
            onMoved: cornerRadius.value = value
        }
    }

    // ---- dialogs -------------------------------------------------------------
    ColorDialog {
        id: colorDialog
        selectedColor: accentColor.value || Theme.primary
        onAccepted: {
            accentColor.value = selectedColor.toString()
            // Choosing a colour by hand implies custom, not "from wallpaper".
            Settings.setValue("appearance.accentSource", "custom")
        }
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import a theme")
        nameFilters: [qsTr("Quasar themes (*.json)")]
        onAccepted: Themes.importTheme(selectedFile.toString())
    }

    FileDialog {
        id: exportDialog

        property string themeId: ""

        title: qsTr("Export theme")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("Quasar themes (*.json)")]
        onAccepted: Themes.exportTheme(themeId, selectedFile.toString())
    }

    Dialog {
        id: saveDialog

        anchors.centerIn: Overlay.overlay
        width: 380
        modal: true
        title: qsTr("Save current appearance as a theme")
        standardButtons: Dialog.Save | Dialog.Cancel

        onAccepted: {
            Themes.saveCurrentAs(nameField.text)
            nameField.clear()
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: qsTr("Captures colours, fonts, effects, gaps, and borders.")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsCaption
                font.family: Theme.fontFamily
                wrapMode: Text.WordWrap
            }

            GfTextField {
                id: nameField
                Layout.fillWidth: true
                placeholderText: qsTr("Theme name")
            }
        }
    }

    Dialog {
        id: deleteDialog

        property string themeId: ""
        property string themeName: ""

        anchors.centerIn: Overlay.overlay
        width: 360
        modal: true
        title: qsTr("Delete theme")
        standardButtons: Dialog.Yes | Dialog.Cancel

        onAccepted: Themes.removeTheme(themeId)

        Text {
            anchors.fill: parent
            text: qsTr("Delete \u201c%1\u201d? Your current settings stay exactly as they are.")
                    .arg(deleteDialog.themeName)
            color: Theme.onSurfaceColor
            font.pixelSize: Theme.fsBody
            font.family: Theme.fontFamily
            wrapMode: Text.WordWrap
        }
    }
}
