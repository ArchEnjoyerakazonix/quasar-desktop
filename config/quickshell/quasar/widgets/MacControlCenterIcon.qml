pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

Item {
    id: root

    property int iconWidth: 16
    property int iconHeight: 12
    property color color: AppearanceService.colOnSurface

    implicitWidth: root.iconWidth
    implicitHeight: root.iconHeight

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 2

        // Top toggle switch (knob on left)
        Rectangle {
            implicitWidth: 15
            implicitHeight: 5
            radius: 2.5
            color: "transparent"
            border.width: 1
            border.color: root.color

            Rectangle {
                anchors {
                    left: parent.left
                    leftMargin: 1
                    verticalCenter: parent.verticalCenter
                }
                width: 3
                height: 3
                radius: 1.5
                color: root.color
            }
        }

        // Bottom toggle switch (knob on right)
        Rectangle {
            implicitWidth: 15
            implicitHeight: 5
            radius: 2.5
            color: "transparent"
            border.width: 1
            border.color: root.color

            Rectangle {
                anchors {
                    right: parent.right
                    rightMargin: 1
                    verticalCenter: parent.verticalCenter
                }
                width: 3
                height: 3
                radius: 1.5
                color: root.color
            }
        }
    }
}
