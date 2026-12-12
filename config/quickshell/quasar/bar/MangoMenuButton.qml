pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

Rectangle {
    id: root

    property string title: ""
    property string icon: ""
    property bool active: false
    signal clicked()

    implicitHeight: 22
    implicitWidth: contentRow.implicitWidth + 12
    radius: 4

    readonly property color baseColor: AppearanceService.barWidgetColorMode === "default" ? "#19241c" : Qt.darker(AppearanceService.getWidgetColor("menus"), 1.25)
    readonly property color activeColor: AppearanceService.barWidgetColorMode === "default" ? "#a4c48c" : AppearanceService.getWidgetActiveColor("menus")
    readonly property color borderColor: AppearanceService.barWidgetColorMode === "default" ? "#3f543c" : AppearanceService.getWidgetBorderColor("menus")
    readonly property color textColor: AppearanceService.barWidgetColorMode === "default" ? "#cbe3c3" : AppearanceService.getWidgetTextColor("menus")

    // Dynamic capsule styling
    color: root.active 
        ? root.activeColor 
        : (hoverHandler.hovered ? Qt.lighter(root.baseColor, 1.25) : root.baseColor)

    border.width: 1
    border.color: root.active ? Qt.lighter(root.borderColor, 1.3) : (hoverHandler.hovered ? Qt.lighter(root.borderColor, 1.2) : root.borderColor)

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    HoverHandler { id: hoverHandler }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        MaterialSymbol {
            visible: root.icon !== ""
            text: root.icon
            iconSize: 12
            color: root.active ? "#141f17" : (hoverHandler.hovered ? "#ffffff" : root.textColor)
        }

        Text {
            text: root.title
            font.family: "Iosevka Nerd Font, monospace"
            font.pixelSize: 11
            font.bold: true
            color: root.active ? "#141f17" : (hoverHandler.hovered ? "#ffffff" : root.textColor)
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
