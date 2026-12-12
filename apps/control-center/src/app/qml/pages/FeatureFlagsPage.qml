import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Quasar Experimental Features")

        SettingRow {
            symbol: "flag"
            heading: qsTr("Feature Toggles")
            subtitle: qsTr("Early prototype capabilities and compositor hardware enhancements")

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: FeatureFlagsModel.refresh()
            }
        }
    }

    SettingsGroup {
        title: qsTr("Active Experiments")

        Repeater {
            model: FeatureFlagsModel.flags

            delegate: Rectangle {
                Layout.fillWidth: true
                implicitHeight: col.implicitHeight + 28
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    ColumnLayout {
                        id: col
                        Layout.fillWidth: true
                        spacing: 3

                        RowLayout {
                            spacing: 8
                            Text {
                                text: modelData.title
                                color: Theme.onSurfaceColor
                                font.pixelSize: Theme.fsBody
                                font.bold: true
                            }

                            StatusPill {
                                text: modelData.maturity.toUpperCase()
                                tone: modelData.maturity === "experimental" ? "danger" : "warning"
                            }
                        }

                        Text {
                            text: modelData.description
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: modelData.warning !== ""
                            text: "⚠ " + modelData.warning
                            color: Theme.danger
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }

                    GfSwitch {
                        enabled: modelData.supported
                        checked: modelData.enabled
                        onToggled: FeatureFlagsModel.setFlagEnabled(modelData.id, checked)
                    }
                }
            }
        }
    }
}
