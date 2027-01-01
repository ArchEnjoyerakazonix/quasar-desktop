import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

Item {
    id: area

    property bool showMenuButton: false
    signal menuRequested()
    signal closeRequested()

    Rectangle { anchors.fill: parent; color: Theme.isLiquidGlass ? "transparent" : Theme.surface }

    function show(pageId) {
        const meta = Pages.page(pageId)
        if (!meta || !meta.id)
            return

        const typeName = meta.component !== "" ? meta.component
                       : meta.isCategory        ? "CategoryLandingPage"
                                                : "PlaceholderPage"
        let component = Qt.createComponent("Quasar.App", typeName, Component.PreferSynchronous)
        if (component.status === Component.Error) {
            console.warn("page", typeName, "failed to load:", component.errorString())
            component = Qt.createComponent("Quasar.App", "PlaceholderPage", Component.PreferSynchronous)
        }
        stack.replace(null, component, { meta: meta })
    }

    Component.onCompleted: show(Nav.currentPageId)

    Connections {
        target: Nav
        function onNavigated(pageId) { area.show(pageId) }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---- sticky breadcrumb header ----
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.gutter
            Layout.rightMargin: Theme.gutter
            Layout.topMargin: 18
            Layout.bottomMargin: 10
            spacing: 10

            IconButton {
                symbol: "menu"
                tooltip: qsTr("Categories")
                visible: area.showMenuButton
                onClicked: area.menuRequested()
            }

            // With the nav pane off screen, this is the only way back.
            IconButton {
                symbol: "chevron-left"
                tooltip: qsTr("Back (Alt+Left)")
                visible: area.showMenuButton && Nav.canGoBack
                onClicked: Nav.back()
            }

            Repeater {
                model: Nav.breadcrumb
                delegate: Row {
                    required property var modelData
                    required property int index
                    spacing: 10

                    readonly property bool last: index === Nav.breadcrumb.length - 1

                    Text {
                        visible: parent.last
                        text: modelData.title
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsDisplay
                        font.weight: Font.DemiBold
                    }

                    AbstractButton {
                        visible: !parent.last
                        text: modelData.title
                        onClicked: Nav.navigate(modelData.id)
                        contentItem: Text {
                            text: parent.text
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsDisplay
                            font.weight: Font.DemiBold
                        }
                        background: null
                    }
                    GfIcon {
                        visible: !parent.last
                        name: "chevron-right"
                        color: Theme.onSurfaceVariantColor
                        size: Theme.fsDisplay
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Closing from inside the window: this one has no title bar of its
            // own on Wayland, so without it the only way out is the keyboard
            // or the compositor.
            IconButton {
                danger: true
                symbol: "x"
                tooltip: qsTr("Close (Ctrl+W)")
                onClicked: area.closeRequested()
            }
        }

        // ---- page host ----
        StackView {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // M3 shared-axis X
            replaceEnter: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durMedium }
                    NumberAnimation {
                        property: "x"; from: 26; to: 0; duration: Theme.durLong
                        easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized
                    }
                }
            }
            replaceExit: Transition {
                NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.durShort }
            }
        }
    }
}
