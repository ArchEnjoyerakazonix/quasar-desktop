import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    property bool cleanPacman: true
    property bool cleanJournal: true
    property bool cleanThumbnails: true
    property bool cleanTrash: false
    property bool isCleaning: false
    property string statusMsg: ""

    Connections {
        target: StorageModel
        function onOperationCompleted(message, success) {
            page.isCleaning = false;
            page.statusMsg = message;
        }
    }

    // ---- Clean Action Hero ----
    SettingsGroup {
        title: qsTr("Temporary files & caches")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 110
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            RowLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 16

                Rectangle {
                    implicitWidth: 44; implicitHeight: 44; radius: 22
                    color: Theme.surfaceContainerHighest
                    GfIcon {
                        anchors.centerIn: parent
                        name: "storage"
                        size: 22
                        color: Theme.warning
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: qsTr("Free up disk space")
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsTitle
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: page.statusMsg.length > 0 ? page.statusMsg : qsTr("Select items below to safely remove cached data and archives")
                        color: page.statusMsg.length > 0 ? Theme.primary : Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                    }
                }

                Rectangle {
                    implicitWidth: 130; implicitHeight: 40; radius: 20
                    color: page.isCleaning ? Theme.surfaceContainerHighest : Theme.warning
                    opacity: page.isCleaning ? 0.6 : 1.0

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        GfIcon { name: "sparkles"; size: 16; color: page.isCleaning ? Theme.onSurfaceColor : "#1E1E1E" }
                        Text {
                            text: page.isCleaning ? qsTr("Cleaning...") : qsTr("Remove files")
                            color: page.isCleaning ? Theme.onSurfaceColor : "#1E1E1E"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: page.isCleaning ? Qt.ArrowCursor : Qt.PointingHandCursor
                        enabled: !page.isCleaning
                        onClicked: {
                            page.isCleaning = true;
                            StorageModel.cleanSelectedTemp(page.cleanPacman, page.cleanJournal, page.cleanThumbnails, page.cleanTrash);
                        }
                    }
                }
            }
        }
    }

    // ---- Selective Categories ----
    SettingsGroup {
        title: qsTr("Categories to clean")

        Repeater {
            model: StorageModel.tempCategories

            delegate: Rectangle {
                required property var model
                required property int index

                Layout.fillWidth: true
                implicitHeight: 74
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14

                    CheckBox {
                        id: cb
                        checked: {
                            if (model.id === "pacman") return page.cleanPacman;
                            if (model.id === "journal") return page.cleanJournal;
                            if (model.id === "thumbnails") return page.cleanThumbnails;
                            if (model.id === "trash") return page.cleanTrash;
                            return false;
                        }
                        onToggled: {
                            if (model.id === "pacman") page.cleanPacman = checked;
                            if (model.id === "journal") page.cleanJournal = checked;
                            if (model.id === "thumbnails") page.cleanThumbnails = checked;
                            if (model.id === "trash") page.cleanTrash = checked;
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: model.name
                            color: "#ffffff"
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.DemiBold
                        }

                        Text {
                            text: model.description
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        implicitWidth: 80; implicitHeight: 28; radius: 14
                        color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: model.sizeStr
                            color: Theme.warning
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
