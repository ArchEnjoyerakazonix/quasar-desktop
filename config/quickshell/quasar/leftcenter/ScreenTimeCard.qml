pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../services"
import "../widgets"

/**
 * ScreenTimeCard.qml — Mobile-Style Digital Wellbeing & Screen Time Card
 *
 * Displays top 5 applications by usage time for the week with:
 * - Direct app icons and localized names.
 * - Interactive toggle: Week vs Today.
 * - Segmented category breakdown bar (Dev, Games, Social, System).
 * - Smooth progress meters matching Android/iOS Wellbeing design.
 */
ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 8

    property string viewMode: "week" // "week" | "today"
    property bool collapsed: false

    readonly property real currentTotalMinutes: root.viewMode === "week"
        ? ScreenTimeService.weekTotalMinutes
        : ScreenTimeService.todayMinutes
    readonly property var currentCategories: root.viewMode === "week" ? ScreenTimeService.categories : ScreenTimeService.todayCategories

    // ── Внешний заголовок секции (как в Web) ──────────────────────────────
    RowLayout {
        Layout.fillWidth: true

        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                MaterialSymbol {
                    text: root.collapsed ? "chevron_right" : "expand_more"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "Screen Time"
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurface
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.collapsed = !root.collapsed
            }
        }

        // Mode Pill: "Week" | "Today"
        Rectangle {
            implicitHeight: 22
            implicitWidth: modeRow.implicitWidth + 14
            radius: 11
            color: pillMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.05)

            Row {
                id: modeRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: root.viewMode === "week" ? "Week: " : "Today: "
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 10
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: ScreenTimeService.formatTime(root.currentTotalMinutes)
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: AppearanceService.colPrimary
                }
            }

            MouseArea {
                id: pillMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.viewMode = (root.viewMode === "week" ? "today" : "week")
            }
        }
    }

    // ── Тело карточки (без внутреннего заголовка) ─────────────────────────
    Rectangle {
        Layout.fillWidth: true
        visible: !root.collapsed
        implicitHeight: mainCol.implicitHeight + 20
        radius: AppearanceService.isLiquidGlass ? 20 : 16
        color: AppearanceService.isLiquidGlass ? AppearanceService.glassCardFill : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: AppearanceService.isLiquidGlass ? AppearanceService.glassRimSoft : Qt.rgba(1, 1, 1, 0.06)
        clip: true

        LiquidGlassOverlay {
            radius: parent.radius
            sheenOpacity: 0.12
            showBorder: false
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

        // ── Mobile-Style Category Proportion Bar ──────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6
            radius: 3
            color: Qt.rgba(1, 1, 1, 0.05)
            clip: true

            Row {
                anchors.fill: parent
                spacing: 2

                // Dev Category
                Rectangle {
                    width: Math.max(0, parent.width - 8) * Math.min(1.0, (root.currentCategories.dev || 0) / Math.max(0.001, root.currentTotalMinutes))
                    height: parent.height
                    radius: 3
                    color: "#40C4FF"
                }

                // Games Category
                Rectangle {
                    width: Math.max(0, parent.width - 8) * Math.min(1.0, (root.currentCategories.games || 0) / Math.max(0.001, root.currentTotalMinutes))
                    height: parent.height
                    radius: 3
                    color: "#FF7043"
                }

                // Web Category
                Rectangle {
                    width: Math.max(0, parent.width - 8) * Math.min(1.0, (root.currentCategories.web || 0) / Math.max(0.001, root.currentTotalMinutes))
                    height: parent.height
                    radius: 3
                    color: "#26A69A"
                }

                // Social Category
                Rectangle {
                    width: Math.max(0, parent.width - 8) * Math.min(1.0, (root.currentCategories.social || 0) / Math.max(0.001, root.currentTotalMinutes))
                    height: parent.height
                    radius: 3
                    color: "#29B6F6"
                }

                // Tools Category
                Rectangle {
                    width: Math.max(0, parent.width - 8) * Math.min(1.0, (root.currentCategories.tools || 0) / Math.max(0.001, root.currentTotalMinutes))
                    height: parent.height
                    radius: 3
                    color: "#AB47BC"
                }
            }
        }

        // ── Top 4 Applications List ───────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                model: (ScreenTimeService.apps || []).filter(a => (root.viewMode === "week" ? a.weekMinutes : a.todayMinutes) > 0).sort((a, b) => (root.viewMode === "week" ? b.weekMinutes - a.weekMinutes : b.todayMinutes - a.todayMinutes)).slice(0, 4)

                delegate: Rectangle {
                    id: appItem
                    required property var modelData

                    readonly property real appMins: root.viewMode === "week"
                        ? (appItem.modelData.weekMinutes || 0)
                        : (appItem.modelData.todayMinutes || 0)
                    readonly property real ratio: Math.min(1.0, appMins / Math.max(0.001, root.currentTotalMinutes))

                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 8
                    color: appMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        spacing: 8

                        // App Icon Box
                        Rectangle {
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.06)

                            Image {
                                id: appIcon
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                source: appItem.modelData.iconSource || ""
                                visible: status === Image.Ready && appItem.modelData.iconSource !== ""
                                smooth: true
                                mipmap: true
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: appItem.modelData.icon || "apps"
                                iconSize: 14
                                color: appItem.modelData.color || AppearanceService.colPrimary
                                visible: !appItem.modelData.iconSource || appIcon.status !== Image.Ready
                            }
                        }

                        // App Name + Mini Progress Meter
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: appItem.modelData.name
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: AppearanceService.colOnSurface
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: appItem.modelData.category || ""
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 9
                                    color: AppearanceService.colOnSurfaceVariant
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: ScreenTimeService.formatTime(appItem.appMins)
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: AppearanceService.colOnSurface
                                }

                                Text {
                                    text: Math.round(appItem.ratio * 100) + "%"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 9
                                    color: AppearanceService.colOnSurfaceVariant
                                }
                            }

                            // Progress track
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 3
                                radius: 1.5
                                color: Qt.rgba(1, 1, 1, 0.06)

                                Rectangle {
                                    width: parent.width * appItem.ratio
                                    height: parent.height
                                    radius: parent.radius
                                    color: appItem.modelData.color || AppearanceService.colPrimary

                                    Behavior on width {
                                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: appMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            // Quick launch app
                            if (appItem.modelData.class === "kitty") {
                                Quickshell.execDetached(["kitty"]);
                            } else if (appItem.modelData.class === "zen") {
                                Quickshell.execDetached(["zen-browser"]);
                            } else if (appItem.modelData.class === "antigravity") {
                                Quickshell.execDetached([(Quickshell.env("HOME") + "/Applications/Antigravity-x64/launch_antigravity.sh")]);
                            }
                        }
                    }
                }
            }
        }
    }
}
}
