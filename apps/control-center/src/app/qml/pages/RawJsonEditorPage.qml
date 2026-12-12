import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Raw settings.json Editor")

        SettingRow {
            symbol: "file-code"
            heading: qsTr("User Configuration Tree")
            subtitle: qsTr("~/.config/quasar/settings.json · Direct editing with schema and domain validation")

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    text: qsTr("Revert")
                    enabled: RawConfigModel.isDirty
                    onClicked: RawConfigModel.revertChanges()
                }

                GfButton {
                    variant: "filled"
                    text: qsTr("Save & Apply")
                    enabled: RawConfigModel.isDirty && RawConfigModel.isValidJson
                    onClicked: RawConfigModel.commitChanges()
                }
            }
        }

        Rectangle {
            visible: !RawConfigModel.isValidJson
            Layout.fillWidth: true
            implicitHeight: 36
            radius: 6
            color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.15)
            border.color: Theme.danger
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                GfIcon { name: "alert-circle"; size: 16; color: Theme.danger }
                Text {
                    text: RawConfigModel.validationError
                    color: Theme.danger
                    font.pixelSize: 11
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            implicitHeight: 460
            clip: true

            TextArea {
                id: editor
                text: RawConfigModel.rawUserJson
                font.family: "Monospace"
                font.pixelSize: 12
                color: Theme.onSurfaceColor
                wrapMode: TextArea.NoWrap
                background: Rectangle {
                    color: Theme.surfaceContainer
                    radius: Theme.radiusCard
                    border.color: RawConfigModel.isDirty ? Theme.primary : "transparent"
                    border.width: 1
                }
                onTextChanged: {
                    if (focus) RawConfigModel.rawUserJson = text
                }
            }
        }
    }
}
