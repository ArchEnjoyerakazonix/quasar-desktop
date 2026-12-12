pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../services"

FloatingWindow {
    id: root

    title: "Kurve Audio Visualizer"
    implicitWidth: 340
    implicitHeight: 140
    color: "transparent"

    visible: CavaService.widgetVisible

    KurveCard {
        anchors.fill: parent
    }
}
