import QtQuick
import QtQuick.Controls.Basic
import Quasar.App

Switch {
    id: control

    implicitWidth: 44
    implicitHeight: 24
    padding: 0

    indicator: Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: control.checked ? Theme.primary : "transparent"
        border.width: control.checked ? 0 : 2
        border.color: Theme.outline
        Behavior on color { ColorAnimation { duration: Theme.durShort } }

        Rectangle {
            width: control.checked ? 16 : 12
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: control.checked ? parent.width - width - 4 : 5
            color: control.checked ? Theme.onPrimaryColor : Theme.outline

            Behavior on x {
                NumberAnimation {
                    duration: Theme.durMedium
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.emphasized
                }
            }
            Behavior on width { NumberAnimation { duration: Theme.durShort } }
        }
    }

    contentItem: Item {}   // the label always lives in the row, never in the switch
}
