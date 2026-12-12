import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Developer Tools — D-Bus Monitor")

        SettingRow {
            symbol: "terminal"
            heading: qsTr("Session Bus Inspection")
            subtitle: qsTr("Realtime event stream for Quasar D-Bus interfaces (%1 logged events)").arg(DbusDebugModel.entryCount)

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    variant: "danger"
                    text: qsTr("Clear Log")
                    onClicked: DbusDebugModel.clearLogs()
                }

                GfButton {
                    text: qsTr("Emit Test Signal")
                    onClicked: DbusDebugModel.emitTestDebugSignal("ping-from-gui")
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Bus Event Stream")

        ListView {
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 460)
            clip: true
            model: DbusDebugModel
            spacing: 6

            delegate: Rectangle {
                width: ListView.view.width
                implicitHeight: 52
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    Text {
                        text: model.timestamp
                        color: Theme.onSurfaceVariantColor
                        font.family: "Monospace"
                        font.pixelSize: 11
                    }

                    Rectangle {
                        implicitWidth: typeLabel.implicitWidth + 10
                        implicitHeight: 20
                        radius: 10
                        color: Theme.surfaceContainerHighest

                        Text {
                            id: typeLabel
                            anchors.centerIn: parent
                            text: model.type
                            color: Theme.primary
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: model.interface + " · " + model.member
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            font.family: "Monospace"
                            elide: Text.ElideRight
                        }

                        Text {
                            text: model.details
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
