pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import "../../services"

/**
 * DisplaysPage.qml — Material Design 3 Display & Monitor Configuration
 */
ScrollView {
    id: root

    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: root.availableWidth
        spacing: 16

        // Section Title
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: "Displays & Monitors"
                font.pixelSize: 18
                font.bold: true
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Manage connected outputs, resolutions, scaling, and monitor layout."
                font.pixelSize: 12
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Monitors Cards Repeater
        Repeater {
            model: (typeof Quickshell !== "undefined" && Quickshell.screens && Quickshell.screens.length > 0)
                   ? Quickshell.screens
                   : [1]

            delegate: Rectangle {
                id: monitorCard
                required property var modelData
                required property int index

                readonly property var screenObj: (modelData && modelData.name) ? modelData : null
                readonly property string monitorName: screenObj ? screenObj.name : `Display ${index + 1}`
                readonly property int monWidth: screenObj ? screenObj.width : 1920
                readonly property int monHeight: screenObj ? screenObj.height : 1080
                readonly property real monScale: screenObj ? (screenObj.devicePixelRatio || 1.0) : 1.0

                Layout.fillWidth: true
                implicitHeight: cardLayout.implicitHeight + 24
                radius: 12
                color: AppearanceService.colSurfaceContainer
                border.color: AppearanceService.colOutlineVariant
                border.width: 1

                ColumnLayout {
                    id: cardLayout
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 14
                    }
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 8
                            color: AppearanceService.colPrimaryContainer

                            Text {
                                anchors.centerIn: parent
                                text: "🖥️"
                                font.pixelSize: 18
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: monitorCard.monitorName
                                font.pixelSize: 14
                                font.bold: true
                                color: AppearanceService.colOnSurface
                            }

                            Text {
                                text: `${monitorCard.monWidth} × ${monitorCard.monHeight} @ Scale ${monitorCard.monScale.toFixed(2)}x`
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: 64
                            radius: 12
                            color: AppearanceService.colPrimary

                            Text {
                                anchors.centerIn: parent
                                text: "Active"
                                font.pixelSize: 11
                                font.bold: true
                                color: AppearanceService.colOnPrimary
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: AppearanceService.colOutlineVariant
                        opacity: 0.4
                    }

                    // Properties Grid
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 16

                        Text {
                            text: "Resolution:"
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant
                        }
                        Text {
                            text: `${monitorCard.monWidth} × ${monitorCard.monHeight}`
                            font.pixelSize: 12
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: "Display Scale:"
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant
                        }
                        Text {
                            text: `${(monitorCard.monScale * 100).toFixed(0)}%`
                            font.pixelSize: 12
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }
                    }
                }
            }
        }
    }
}
