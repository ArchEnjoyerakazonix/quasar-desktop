pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * ControlCenterWidget.qml — macOS-style Control Center / Quick Panel Trigger Icon
 */
RippleButton {
    id: root

    implicitWidth: 22
    implicitHeight: 22
    buttonRadius: 7
    colBackground: root.containsMouse
        ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)
        : "transparent"
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.fast } }

    MaterialSymbol {
        anchors.centerIn: parent
        text: "tune"
        iconSize: 15
        color: root.containsMouse
            ? AppearanceService.colPrimary
            : AppearanceService.colOnSurface
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    onClicked: {
        MenuBarService.closeAll();
        if (typeof GlobalService !== "undefined") {
            GlobalService.toggleQuickPanel();
        }
    }
}


