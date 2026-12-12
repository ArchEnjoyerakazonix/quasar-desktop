import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Installed apps")

        NavRow {
            symbol: "hard-drive"
            heading: qsTr("Packages by size")
            subtitle: qsTr("Disk usage per package, and uninstalling them")
            target: "system/storage/apps"
        }

        SettingRow {
            symbol: "package"
            heading: qsTr("Applications with a launcher entry")
            subtitle: qsTr("%1 applications (%2 native · %3 flatpak)").arg(InstalledAppsModel.totalApps).arg(InstalledAppsModel.nativeCount).arg(InstalledAppsModel.flatpakCount)

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: InstalledAppsModel.refresh()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            GfTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("Search applications by name or description...")
                onTextChanged: InstalledAppsModel.searchQuery = text
            }

            GfComboBox {
                model: [qsTr("All"), qsTr("Native"), qsTr("Flatpak")]
                Layout.preferredWidth: 140
                onActivated: {
                    InstalledAppsModel.filterType = currentText
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Applications List")

        ListView {
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 520)
            clip: true
            model: InstalledAppsModel
            spacing: 6

            delegate: Rectangle {
                width: ListView.view.width
                implicitHeight: 60
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14

                    GfIcon {
                        name: "package"
                        size: 24
                        color: Theme.primary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: model.name
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            font.bold: true
                        }

                        Text {
                            text: model.comment !== "" ? model.comment : model.id
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        implicitWidth: srcText.implicitWidth + 12
                        implicitHeight: 22
                        radius: 11
                        color: Theme.surfaceContainerHighest

                        Text {
                            id: srcText
                            anchors.centerIn: parent
                            text: model.source
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 11
                        }
                    }

                    GfButton {
                        text: qsTr("Launch")
                        onClicked: InstalledAppsModel.launchApp(model.id)
                    }
                }
            }
        }
    }
}
