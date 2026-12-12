pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

/**
 * Notifications.qml — Quasar Notification LayerShell Scope
 *
 * Positions notification popups attached flush directly underneath
 * the top status bar right cluster with width matching the full right cluster.
 */
Scope {
    id: root

    // Dynamically track focused monitor
    property var focusedScreen: Quickshell.screens.find(
        s => s.name === Hyprland.focusedMonitor?.name
    ) ?? Quickshell.screens[0]

    PanelWindow {
        id: notificationWindow
        color: "transparent"
        screen: root.focusedScreen

        Connections {
            target: root
            function onFocusedScreenChanged() {
                notificationWindow.screen = root.focusedScreen;
            }
        }

        // LayerShell Wayland Surface Configuration
        WlrLayershell.namespace: "quickshell:notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        // Screen Placement: Flush attached directly below top bar
        anchors {
            top: true
            right: true
            bottom: true
        }

        implicitWidth: 320

        // Surface is only active when popups exist
        visible: (typeof NotificationService !== "undefined") && (NotificationService.popupCount > 0)

        // Wayland Input Mask: Clicks outside toastList pass through transparently
        mask: Region {
            item: toastList
        }

        // =====================================================================
        // Active Toast List View (Flush with top bar bottom edge, span right cluster)
        // =====================================================================
        ListView {
            id: toastList
            anchors {
                top: parent.top
                right: parent.right
                // Sits on the bar's face. It used to read AppearanceService.bar.height,
                // a hardcoded 26 that has nothing to do with the bar the user
                // actually has -- so the toast floated four pixels inside a
                // 30 px bar and lined up with nothing.
                topMargin: AppearanceService.barPosition === "top"
                    ? Math.max(24, AppearanceService.barCustomHeight)
                    : 12
                rightMargin: 8
            }
            // 360 was wider than anything it carries: two short lines of text
            // and a close button.
            width: 300
            implicitHeight: contentHeight
            interactive: false
            spacing: 4

            model: (typeof NotificationService !== "undefined") ? NotificationService.popups : []

            // Smooth Motion Transitions
            add: Transition {
                NumberAnimation {
                    properties: "opacity"
                    from: 0.0
                    to: 1.0
                    duration: 150
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    properties: "y"
                    from: -8
                    to: 0
                    duration: 150
                    easing.type: Easing.OutCubic
                }
            }

            remove: Transition {
                NumberAnimation {
                    properties: "opacity"
                    to: 0.0
                    duration: 120
                    easing.type: Easing.InCubic
                }
                NumberAnimation {
                    properties: "x"
                    to: 20
                    duration: 120
                    easing.type: Easing.InCubic
                }
            }

            displaced: Transition {
                NumberAnimation {
                    properties: "y"
                    duration: 150
                    easing.type: Easing.OutCubic
                }
            }

            delegate: NotificationView {
                width: toastList.width
            }
        }
    }
}
