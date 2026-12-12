pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../widgets"
import "."

/**
 * StatusBar.qml — Aurora Glass top bar.
 *
 * The PanelWindow itself is fully transparent; every logical group lives in
 * its own floating BarIsland with breathing room between groups. LayerShell
 * contracts (namespace, layer, exclusive zone, FOUC gate) are unchanged.
 */
Scope {
    id: root

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: barWindow
                required property var modelData
                readonly property string screenName: barWindow.modelData?.name ?? ""

                screen: barWindow.modelData
                color: "transparent"

                WlrLayershell.namespace: "quickshell:statusbar"
                WlrLayershell.layer: WlrLayer.Top

                implicitHeight: AppearanceService.barCustomHeight > 0 ? Math.max(30, AppearanceService.barCustomHeight) : 30
                // An autohiding bar must give the space back; this one reserved
                // it unconditionally, whatever the autohide setting said.
                // Nothing is reserved until settings.json has actually been
                // read. The window is created with the built-in placeholder
                // defaults, and the zone committed from those was never re-sent
                // when the real values arrived -- the bar kept a 28 px strip of
                // the screen even on "always hide". Flipping the *mode* once
                // ready is what makes the compositor take a fresh zone.
                exclusionMode: (AppearanceService.ready && AppearanceService.barAutohide === "none")
                    ? ExclusionMode.Normal : ExclusionMode.Ignore
                exclusiveZone: (AppearanceService.ready && AppearanceService.barAutohide === "none")
                    ? Math.max(30, AppearanceService.barCustomHeight) : 0
                visible: AppearanceService.ready

                anchors {
                    top: AppearanceService.barPosition !== "bottom"
                    left: true
                    right: true
                    bottom: AppearanceService.barPosition === "bottom"
                }

                RowLayout {
                    id: barContent
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 3
                    anchors.bottomMargin: 3
                    spacing: 8

                    // — Left · Hermes AI trigger (disabled in favor of chibi pet)
                    // BarIsland {
                    //     Layout.alignment: Qt.AlignVCenter
                    //     contentPaddingH: 3
                    //     accentTint: true
                    //     HermesTrigger {}
                    // }

                    // — Left · Hyprland workspaces —
                    BarIsland {
                        Layout.alignment: Qt.AlignVCenter
                        contentPaddingH: 5

                        WorkspacesWidget {}
                    }

                    // — Left · Global menu cluster —
                    BarIsland {
                        Layout.alignment: Qt.AlignVCenter
                        contentSpacing: 1
                        contentPaddingH: 4

                        FilesMenu     { screenName: barWindow.screenName }
                        WindowMenu    { screenName: barWindow.screenName }
                        ShortcutsMenu { screenName: barWindow.screenName }
                        InfoMenu      { screenName: barWindow.screenName }
                    }

                    // — Center · MPRIS media pill, kept truly centered —
                    Item { Layout.fillWidth: true }
                    MediaPill { Layout.alignment: Qt.AlignVCenter }
                    Item { Layout.fillWidth: true }

                    // — Right · System tray (collapses away when empty) —
                    BarIsland {
                        Layout.alignment: Qt.AlignVCenter
                        visible: trayWidget.hasItems
                        contentPaddingH: 4

                        SystemTrayWidget { id: trayWidget }
                    }

                    // — Right · Quick status & controls capsule —
                    BarIsland {
                        Layout.alignment: Qt.AlignVCenter
                        contentSpacing: 2
                        contentPaddingH: 6

                        LanguageWidget { screenName: barWindow.screenName }

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 1
                            implicitHeight: 12
                            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.35)
                        }

                        BatteryWidget { screenName: barWindow.screenName }
                        VolumeWidget  { screenName: barWindow.screenName }
                        NetworkWidget { screenName: barWindow.screenName }

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 1
                            implicitHeight: 12
                            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.35)
                        }

                        ControlCenterWidget {}
                    }

                    // — Right · Clock & calendar —
                    BarIsland {
                        Layout.alignment: Qt.AlignVCenter

                        ClockWidget { screenName: barWindow.screenName }
                    }
                }
            }
        }
    }
}
