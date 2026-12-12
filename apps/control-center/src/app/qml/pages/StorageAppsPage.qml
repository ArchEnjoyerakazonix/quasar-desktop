import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    property string searchFilter: ""
    property int sortMode: 0 // 0: Size, 1: Name

    // A package is not an application: one package may ship none, one or several
    // launchable apps, so this page counts packages and links to the app list.
    SettingsGroup {
        title: qsTr("Packages by size")

        NavRow {
            symbol: "layout-grid"
            heading: qsTr("Installed apps")
            subtitle: qsTr("The applications that appear in the launcher")
            target: "apps/installed"
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                GfIcon {
                    name: "search"
                    size: 18
                    color: Theme.onSurfaceVariantColor
                }

                GfTextField {
                    id: searchInput
                    Layout.fillWidth: true
                    placeholderText: qsTr("Search packages...")
                    placeholderTextColor: Theme.onSurfaceVariantColor
                    color: Theme.onSurfaceColor
                    font.pixelSize: Theme.fsBody
                    background: Item {}
                    onTextChanged: page.searchFilter = text.toLowerCase().trim()
                }

                Rectangle {
                    implicitWidth: 100; implicitHeight: 32; radius: 6
                    color: Theme.surfaceContainerHighest
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        GfIcon { name: "sliders"; size: 14; color: Theme.primary }
                        Text {
                            text: page.sortMode === 0 ? qsTr("By Size") : qsTr("By Name")
                            color: Theme.onSurfaceColor
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.sortMode = (page.sortMode === 0 ? 1 : 0)
                    }
                }
            }
        }
    }

    ListModel {
        id: filteredModel
    }

    function updateFilteredList() {
        filteredModel.clear();
        const raw = StorageModel.installedApps;
        for (let i = 0; i < raw.length; ++i) {
            const item = raw[i];
            if (page.searchFilter.length === 0 || 
                item.name.toLowerCase().includes(page.searchFilter) ||
                (item.description && item.description.toLowerCase().includes(page.searchFilter))) {
                filteredModel.append(item);
            }
        }
    }

    Component.onCompleted: updateFilteredList()

    Connections {
        target: StorageModel
        function onAppsChanged() { page.updateFilteredList(); }
    }

    Connections {
        target: page
        function onSearchFilterChanged() { page.updateFilteredList(); }
    }

    // ---- Applications List ----
    SettingsGroup {
        title: qsTr("All packages (%1 found)").arg(filteredModel.count)

        Repeater {
            model: filteredModel

            delegate: Rectangle {
                required property var model
                required property int index

                Layout.fillWidth: true
                implicitHeight: 64
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14

                    Rectangle {
                        implicitWidth: 38; implicitHeight: 38; radius: 19
                        color: Theme.surfaceContainerHighest
                        GfIcon {
                            anchors.centerIn: parent
                            name: "apps"
                            size: 18
                            color: Theme.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8
                            Text {
                                text: model.name
                                color: "#ffffff"
                                font.pixelSize: Theme.fsBody
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "v" + model.version
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: 11
                            }
                        }

                        Text {
                            text: model.description || qsTr("Native system application")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Size Badge
                    Rectangle {
                        implicitWidth: 80; implicitHeight: 26; radius: 13
                        color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12)
                        Text {
                            anchors.centerIn: parent
                            text: model.sizeStr
                            color: Theme.primary
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }

                    // Uninstall Button
                    Rectangle {
                        implicitWidth: 32; implicitHeight: 32; radius: 16
                        color: uninstMouse.containsMouse ? Qt.rgba(1, 0.3, 0.3, 0.2) : Theme.surfaceContainerHighest
                        border.color: uninstMouse.containsMouse ? Qt.rgba(1, 0.3, 0.3, 0.5) : "transparent"
                        border.width: 1

                        GfIcon {
                            anchors.centerIn: parent
                            name: "trash"
                            size: 16
                            color: uninstMouse.containsMouse ? Theme.danger : Theme.onSurfaceVariantColor
                        }

                        MouseArea {
                            id: uninstMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                StorageModel.uninstallPackage(model.name, model.isFlatpak);
                            }
                        }
                    }
                }
            }
        }
    }
}
