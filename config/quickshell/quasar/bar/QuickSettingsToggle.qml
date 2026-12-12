pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * QuickSettingsToggle.qml — Control Center trigger for the status bar.
 *
 * Decoupled activation: emits the ShellRoot.quickPanelToggleRequested()
 * bridge signal; QuickPanel observes it independently (no direct import).
 */
RippleButton {
    id: root

    signal quickPanelToggleRequested()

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
        color: root.containsMouse ? AppearanceService.colPrimary : AppearanceService.colOnSurface
        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
    }

    onClicked: {
        MenuBarService.closeAll();
        root.quickPanelToggleRequested();
    }
}
