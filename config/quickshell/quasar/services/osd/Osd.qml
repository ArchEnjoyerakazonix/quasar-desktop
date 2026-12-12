pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

/**
 * Osd.qml — Quasar OSD LayerShell Surface (Scope/Entry)
 *
 * Creates the actual Wayland surface for the OSD using PanelWindow + WlrLayershell.
 * Hosts OsdView and binds its lifecycle to OsdManager.visible.
 * No dependency on legacy qs.modules.common.
 *
 * Architecture:
 * - Scope → Loader (active when OsdManager.visible) → PanelWindow → OsdView
 * - Anchored to focused monitor, top edge
 * - Layer: Overlay (above all other surfaces)
 * - Exclusion: Ignore (does not push other windows)
 */
Scope {
    id: root

    property var focusedScreen: Quickshell.screens.find(
        s => s.name === Hyprland.focusedMonitor?.name
    )

    Loader {
        id: osdWindowLoader
        active: OsdManager.visible

        sourceComponent: PanelWindow {
            id: osdWindow
            color: "transparent"
            visible: osdWindowLoader.active

            // Follow the focused monitor
            screen: root.focusedScreen
            Connections {
                target: root
                function onFocusedScreenChanged() {
                    osdWindow.screen = root.focusedScreen;
                }
            }

            // Wayland layer-shell configuration
            WlrLayershell.namespace: "quickshell:osd"
            WlrLayershell.layer: WlrLayer.Overlay

            // Anchor to top
            anchors {
                top: true
                bottom: false
            }

            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0

            margins {
                top: 50  // Below the bar
            }

            // Use Region mask so clicks pass through transparent areas
            mask: Region {
                item: osdViewInstance
            }

            implicitWidth: osdViewInstance.implicitWidth
            implicitHeight: osdViewInstance.implicitHeight

            OsdView {
                id: osdViewInstance
                anchors.horizontalCenter: parent.horizontalCenter
                manager: OsdManager
            }
        }
    }

    // =========================================================================
    // IPC Handler for external triggers
    // =========================================================================
    IpcHandler {
        target: "osd"

        function show(type: string, value: real, muted: bool): void {
            OsdManager.show(type, value, muted);
        }

        function dismiss(): void {
            OsdManager.dismiss();
        }

        function trigger(): void {
            // Trigger with current audio state (compatibility shortcut)
            OsdManager.show("volume", AudioService.volume, AudioService.muted);
        }
    }
}
