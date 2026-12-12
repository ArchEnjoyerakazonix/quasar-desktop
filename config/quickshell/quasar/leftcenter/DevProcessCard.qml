pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * DevProcessCard.qml — Top resource-consuming processes for Variant 4.
 */
Rectangle {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 24
    radius: 16
    color: AppearanceService.colSurfaceContainerHigh
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)
    clip: true

    Component.onCompleted: ProcessListService.watching = true
    Component.onDestruction: ProcessListService.watching = false

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            MaterialSymbol {
                text: "analytics"
                iconSize: 18
                color: AppearanceService.colPrimary
            }

            Text {
                text: "Top Processes"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurface
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "by CPU"
                font.pixelSize: 10
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Process rows
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: ProcessListService.byCpu.slice(0, 4)

                delegate: Rectangle {
                    id: procRow
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: pRowHover.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 8

                        // PID
                        Text {
                            text: procRow.modelData.pid
                            font.pixelSize: 10
                            font.family: AppearanceService.fontFamilyMono
                            color: AppearanceService.colOnSurfaceVariant
                            Layout.preferredWidth: 42
                        }

                        // Process Name
                        Text {
                            Layout.fillWidth: true
                            text: procRow.modelData.name
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.family: AppearanceService.fontFamilyMono
                            color: AppearanceService.colOnSurface
                            elide: Text.ElideRight
                        }

                        // RAM badge
                        Text {
                            text: `${Math.round(procRow.modelData.rssGb * 1024)} MB`
                            font.pixelSize: 10
                            font.family: AppearanceService.fontFamilyMono
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        // CPU badge
                        Rectangle {
                            implicitWidth: cpuTxt.implicitWidth + 8
                            implicitHeight: 18
                            radius: 4
                            color: procRow.modelData.cpu > 20
                                   ? AppearanceService.colErrorContainer
                                   : AppearanceService.colSurfaceContainerHighest

                            Text {
                                id: cpuTxt
                                anchors.centerIn: parent
                                text: `${Math.round(procRow.modelData.cpu)}%`
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                font.family: AppearanceService.fontFamilyMono
                                color: procRow.modelData.cpu > 20
                                       ? AppearanceService.colOnErrorContainer
                                       : AppearanceService.colPrimary
                            }
                        }
                    }

                    HoverHandler { id: pRowHover }
                }
            }
        }
    }
}
