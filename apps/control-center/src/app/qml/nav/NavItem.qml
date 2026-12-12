import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

AbstractButton {
    id: control

    property bool rail: false
    property bool selected: false
    property string symbol: ""
    property string label: ""

    implicitHeight: Theme.navItemHeight
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    Keys.onReturnPressed: event => {
        control.clicked()
        event.accepted = true
    }
    Keys.onEnterPressed: event => {
        control.clicked()
        event.accepted = true
    }
    Keys.onSpacePressed: event => {
        control.clicked()
        event.accepted = true
    }
    Keys.onRightPressed: event => {
        var next = control.nextItemInFocusChain(true)
        if (next && next !== control) {
            next.forceActiveFocus()
            event.accepted = true
        }
    }

    background: Rectangle {
        radius: Theme.radiusCard
        color: control.selected ? Theme.selectedLayer
             : control.pressed  ? Theme.pressedLayer
             : control.hovered  ? Theme.hoverLayer
                                : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.durShort } }

        border.width: control.activeFocus ? 2 : 0
        border.color: Theme.primary

        Rectangle {
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            radius: 2
            height: control.selected ? 16 : 0
            color: Theme.primary
            Behavior on height {
                NumberAnimation {
                    duration: Theme.durMedium
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.emphasized
                }
            }
        }
    }

    SettingsValue { id: sidebarIconSize; path: "appearance.sidebar.iconSize" }
    SettingsValue { id: sidebarIconStyle; path: "appearance.sidebar.iconStyle" }

    contentItem: RowLayout {
        spacing: control.rail ? 0 : 12
        Item {
            visible: !control.rail
            implicitWidth: 8
        }

        GfIcon {
            name: control.symbol
            size: sidebarIconSize.value || 18
            color: control.selected ? Theme.primary
                 : ((sidebarIconStyle.value === "monochrome") ? Theme.onSurfaceVariantColor
                 : Theme.primary)
            Layout.alignment: control.rail ? Qt.AlignCenter : Qt.AlignVCenter
            Layout.fillWidth: control.rail
        }

        Text {
            visible: !control.rail
            text: control.label
            color: control.selected ? Theme.onSurfaceColor : Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsBody
            font.weight: control.selected ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    ToolTip.visible: control.rail && control.hovered
    ToolTip.text: control.label
    ToolTip.delay: 400
}
