import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

Item {
    id: pane

    property bool rail: false
    signal navigated()
    signal searchRequested()

    function focusSearch() { search.forceActiveFocus() }

    SettingsValue { id: navShowProfile; path: "appearance.controlCenter.showProfile" }
    SettingsValue { id: navShowSearch; path: "appearance.controlCenter.showSearch" }

    readonly property color sidebarBgColor: Theme.surfaceContainerLow

    Rectangle {
        anchors.fill: parent
        color: pane.sidebarBgColor
    }

    Rectangle {
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: 1
        color: Theme.outlineVariant
        visible: true
    }

    PageFilterModel {
        id: categories
        sourceModel: Pages.model
        categoriesOnly: true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 10
        anchors.bottomMargin: 8
        spacing: 8
        clip: true

        RowLayout {
            spacing: 4
            Layout.leftMargin: pane.rail ? 12 : 10

            IconButton {
                symbol: "chevron-left"
                tooltip: qsTr("Back (Alt+Left)")
                enabled: Nav.canGoBack
                onClicked: Nav.back()
            }

            IconButton {
                symbol: "chevron-right"
                tooltip: qsTr("Forward (Alt+Right)")
                enabled: Nav.canGoForward
                visible: !pane.rail
                onClicked: Nav.forward()
            }
        }

        // ---- account card (hidden in rail mode) ----
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            spacing: 10
            visible: !pane.rail && ((navShowProfile.value !== undefined) ? navShowProfile.value : true)

            Rectangle {
                implicitWidth: 34; implicitHeight: 34; radius: 17
                color: Theme.primaryContainer
                Text {
                    anchors.centerIn: parent
                    text: SystemInfo.userName.substring(0, 1).toUpperCase()
                    color: Theme.onPrimaryColor
                    font.pixelSize: Theme.fsSubtitle
                    font.weight: Font.DemiBold
                }
            }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Text {
                    text: SystemInfo.userName
                    color: Theme.onSurfaceColor
                    font.pixelSize: Theme.fsBody
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: SystemInfo.hostName
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsCaption
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        SearchField {
            id: search
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            visible: !pane.rail && ((navShowSearch.value !== undefined) ? navShowSearch.value : true)
            onPicked: pane.navigated()
        }

        IconButton {
            symbol: "search"
            tooltip: qsTr("Find a setting")
            visible: pane.rail
            Layout.alignment: Qt.AlignHCenter
            onClicked: pane.searchRequested()
        }

        // ---- categories ----
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 6
            Layout.rightMargin: 6
            model: categories
            spacing: 2
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Component {
                NavItem {
                    width: ListView.view.width
                    rail: pane.rail
                    symbol: model.symbol
                    label: model.title
                    selected: Nav.currentCategoryId === model.id
                    onClicked: {
                        Nav.navigate(model.id)
                        pane.navigated()
                    }
                }
            }
        }
    }
}
