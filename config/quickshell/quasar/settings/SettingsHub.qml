pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../services"
import "../widgets"
import "pages"

/**
 * SettingsHub.qml — Material Design 3 System Settings Standalone XDG Window
 *
 * Root component is a FloatingWindow (XDG Toplevel Window managed by Hyprland).
 * Features:
 * 1. Resizable, movable, tileable standard application window.
 * 2. Left navigation rail (SettingsSidebar) + Right content switchable pages.
 * 3. Direct reactive bindings to Quasar Singletons.
 * 4. Subscribes to GlobalService settings signals and IPC commands.
 */
FloatingWindow {
    id: root

    title: "System Settings"
    implicitWidth: 920
    implicitHeight: 620
    visible: false
    color: AppearanceService.colSurfaceContainerLowest

    property string activeTab: "displays"

    function toggle(): void {
        root.visible = !root.visible;
    }

    function open(): void {
        root.visible = true;
    }

    function close(): void {
        root.visible = false;
    }

    // Decoupled activation via GlobalService
    Connections {
        target: GlobalService
        function onSettingsToggleRequested() {
            root.toggle();
        }
        function onSettingsOpenRequested(tab) {
            if (tab && tab.length > 0) root.activeTab = tab;
            root.open();
        }
        function onSettingsCloseRequested() {
            root.close();
        }
    }

    Item {
        anchors.fill: parent

        // Main App Card
        Rectangle {
            anchors.fill: parent
            color: AppearanceService.colSurfaceContainerLowest
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Window Header / Titlebar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    color: AppearanceService.colSurfaceContainerLow
                    border.width: 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        spacing: 12

                        Text {
                            text: "System Settings"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            color: AppearanceService.colOnSurface
                        }

                        Item { Layout.fillWidth: true }

                        // Window Close Button
                        RippleButton {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            buttonRadius: 14
                            colBackground: "transparent"
                            colBackgroundHover: AppearanceService.colError
                            onClicked: root.close()

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 14
                                color: parent.containsMouse ? AppearanceService.colOnError : AppearanceService.colOnSurfaceVariant
                            }
                        }
                    }
                }

                // Main Body: Sidebar + Page Content
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Left Navigation Rail
                    SettingsSidebar {
                        id: sidebar
                        Layout.fillHeight: true
                        Layout.preferredWidth: 220
                        activeTab: root.activeTab
                        onTabSelected: (tabId) => {
                            root.activeTab = tabId;
                        }
                    }

                    // Content Separator Line
                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        color: AppearanceService.colOutlineVariant
                        opacity: 0.5
                    }

                    // Right Content Area
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: AppearanceService.colSurface

                        Item {
                            anchors.fill: parent
                            anchors.margins: 20

                            DisplaysPage {
                                anchors.fill: parent
                                visible: root.activeTab === "displays"
                            }

                            AppearancePage {
                                anchors.fill: parent
                                visible: root.activeTab === "appearance"
                            }

                            KeybindsPage {
                                anchors.fill: parent
                                visible: root.activeTab === "keybinds"
                            }

                            AudioPage {
                                anchors.fill: parent
                                visible: root.activeTab === "audio"
                            }

                            ConnectivityPage {
                                anchors.fill: parent
                                visible: root.activeTab === "connectivity"
                            }

                            AutostartPage {
                                anchors.fill: parent
                                visible: root.activeTab === "autostart"
                            }

                            HermesConfigPage {
                                anchors.fill: parent
                                visible: root.activeTab === "hermes"
                            }
                        }
                    }
                }
            }
        }
    }
}
