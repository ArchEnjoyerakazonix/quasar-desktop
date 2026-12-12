pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../services"

/**
 * AutostartPage.qml — Application Autostart Management
 *
 * Safety Invariant:
 * Strictly manages user application autostart (~/.config/autostart/*.desktop).
 * Does NOT modify hyprland.conf or shell bootstrap entries.
 */
ScrollView {
    id: root

    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: root.availableWidth
        spacing: 16

        // Header
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: "Autostart Applications"
                font.pixelSize: 18
                font.bold: true
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Manage applications that launch automatically upon user login via XDG Autostart."
                font.pixelSize: 12
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Safety Notice Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: noticeLayout.implicitHeight + 16
            radius: 8
            color: AppearanceService.colPrimaryContainer
            border.color: AppearanceService.colPrimary
            border.width: 1

            RowLayout {
                id: noticeLayout
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Text {
                    text: "🛡️"
                    font.pixelSize: 16
                }

                Text {
                    Layout.fillWidth: true
                    text: "Desktop Environment Core Shell is managed separately in Hyprland configuration. This page manages user-level background apps (e.g. messenger, discord, tray utilities)."
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    color: AppearanceService.colOnPrimaryContainer
                }
            }
        }

        // Card: Autostart Location & Status
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: infoLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: infoLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                Text {
                    text: "XDG Autostart Directory"
                    font.pixelSize: 14
                    font.bold: true
                    color: AppearanceService.colOnSurface
                }

                Text {
                    text: "~/.config/autostart/"
                    font.pixelSize: 12
                    font.family: "Monospace"
                    color: AppearanceService.colPrimary
                }

                Text {
                    text: "Applications placed in this directory start automatically with your session."
                    font.pixelSize: 11
                    color: AppearanceService.colOnSurfaceVariant
                }
            }
        }
    }
}
