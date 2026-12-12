import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // ---- Orphaned Dependencies ----
    SettingsGroup {
        title: qsTr("Orphaned packages (%1 found)").arg(StorageModel.orphanPackages.length)

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 90
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            RowLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                Rectangle {
                    implicitWidth: 40; implicitHeight: 40; radius: 20
                    color: Theme.surfaceContainerHighest
                    GfIcon {
                        anchors.centerIn: parent
                        name: "sparkles"
                        size: 20
                        color: "#EC4899"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: qsTr("Unneeded dependency packages")
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsBody
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: StorageModel.orphanPackages.length > 0 
                            ? qsTr("%1 orphan packages installed as dependencies that are no longer required").arg(StorageModel.orphanPackages.length)
                            : qsTr("No orphaned dependencies detected! System is clean.")
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                    }
                }

                Rectangle {
                    implicitWidth: 120; implicitHeight: 36; radius: 18
                    color: StorageModel.orphanPackages.length > 0 ? "#EC4899" : Theme.surfaceContainerHighest
                    opacity: StorageModel.orphanPackages.length > 0 ? 1.0 : 0.4

                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Purge orphans")
                        color: StorageModel.orphanPackages.length > 0 ? "#ffffff" : Theme.onSurfaceVariantColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: StorageModel.orphanPackages.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                        enabled: StorageModel.orphanPackages.length > 0
                        onClicked: StorageModel.cleanOrphans()
                    }
                }
            }
        }

        Repeater {
            model: StorageModel.orphanPackages

            delegate: Rectangle {
                required property var model
                required property int index

                Layout.fillWidth: true
                implicitHeight: 48
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    GfIcon { name: "apps"; size: 16; color: Theme.onSurfaceVariantColor }

                    Text {
                        text: model.name
                        color: "#ffffff"
                        font.pixelSize: Theme.fsBody
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "v" + model.version
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    // ---- Large Downloads ----
    SettingsGroup {
        title: qsTr("Large files in Downloads (> 50 MB)")

        Repeater {
            model: StorageModel.largeFiles

            delegate: Rectangle {
                required property var model
                required property int index

                Layout.fillWidth: true
                implicitHeight: 56
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14

                    GfIcon { name: "folder"; size: 18; color: "#38BDF8" }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: model.name
                            color: "#ffffff"
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.Medium
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                        Text {
                            text: model.path
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        implicitWidth: 70; implicitHeight: 26; radius: 13
                        color: Qt.rgba(0.22, 0.74, 0.97, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: model.sizeStr
                            color: "#38BDF8"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
