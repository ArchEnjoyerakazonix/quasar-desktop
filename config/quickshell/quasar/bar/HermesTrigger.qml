pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * HermesTrigger.qml — Status Bar Hermes AI Panel Trigger Icon.
 *
 * Lives inside a BarIsland; primary-tinted glass chip with a soft breathing
 * pulse while HermesService.isGenerating.
 */
RippleButton {
    id: root

    readonly property bool generating: (typeof HermesService !== "undefined") && HermesService.isGenerating

    implicitWidth: 26
    implicitHeight: 20
    buttonRadius: 10
    colBackground: root.containsMouse
        ? Qt.alpha(AppearanceService.colPrimary, 0.30)
        : Qt.alpha(AppearanceService.colPrimary, 0.14)
    colBackgroundHover: Qt.alpha(AppearanceService.colPrimary, 0.30)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.normal } }

    MaterialSymbol {
        id: spark
        anchors.centerIn: parent
        text: "auto_awesome"
        iconSize: 14
        color: AppearanceService.colPrimary
    }

    // Breathing pulse while the agent is generating
    SequentialAnimation {
        running: root.generating
        loops: Animation.Infinite
        alwaysRunToEnd: true

        NumberAnimation {
            target: spark
            property: "opacity"
            from: 1.0
            to: 0.35
            duration: 700
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: spark
            property: "opacity"
            from: 0.35
            to: 1.0
            duration: 700
            easing.type: Easing.InOutQuad
        }
    }

    onClicked: {
        MenuBarService.closeAll();
        GlobalService.toggleHermesPanel();
    }
}
