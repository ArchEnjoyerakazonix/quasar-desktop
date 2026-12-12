pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * MemoryPopover.qml — what the memory is actually doing.
 *
 * "80% used" is the most misread number on any desktop: most of it is page
 * cache, which is in use and available at the same time. The segmented bar
 * says so in one look, and the list says which process to blame for the part
 * that really is spoken for.
 */
ReadoutPopover {
    id: root

    symbol: "memory_alt"
    title: LocaleService.t("popover.mem.title", "Memory")
    level: SystemMonitorService.memUsage
    accent: AppearanceService.colSecondary
    caption: LocaleService.t("popover.mem.caption", "%1 of %2 GB in use")
        .replace("%1", SystemMonitorService.memUsedGb.toFixed(1))
        .replace("%2", Math.round(SystemMonitorService.memTotalGb))
    headline: SystemMonitorService.memPercent + "%"

    onOpenChanged: ProcessListService.watching = open

    readonly property real total: Math.max(0.001, SystemMonitorService.memTotalGb)

    MeterBar {
        Layout.fillWidth: true
        thickness: 10
        segments: [
            { fraction: SystemMonitorService.memUsedGb / root.total,
              color: AppearanceService.colPrimary },
            { fraction: SystemMonitorService.memCachedGb / root.total,
              color: Qt.alpha(AppearanceService.colPrimary, 0.42) },
            { fraction: SystemMonitorService.memBuffersGb / root.total,
              color: Qt.alpha(AppearanceService.colPrimary, 0.22) }
        ]
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Repeater {
            model: [
                { label: LocaleService.t("popover.mem.apps", "Apps"),    value: SystemMonitorService.memUsedGb,    alpha: 1.0 },
                { label: LocaleService.t("popover.mem.cache", "Cache"),   value: SystemMonitorService.memCachedGb,  alpha: 0.42 },
                { label: LocaleService.t("popover.mem.buffers", "Buffers"), value: SystemMonitorService.memBuffersGb, alpha: 0.22 }
            ]

            RowLayout {
                required property var modelData
                spacing: 5

                Rectangle {
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 2
                    color: Qt.alpha(AppearanceService.colPrimary, modelData.alpha)
                }

                StyledText {
                    text: modelData.label
                    font.pixelSize: AppearanceService.fontSize.tiny
                    color: AppearanceService.colOnSurfaceVariant
                }

                StyledText {
                    text: modelData.value.toFixed(1)
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.tiny
                    color: AppearanceService.colOnSurface
                }
            }
        }

        Item { Layout.fillWidth: true }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    StyledText {
        text: LocaleService.t("popover.mem.holding", "Holding the most")
        font.pixelSize: AppearanceService.fontSize.tiny
        color: AppearanceService.colOnSurfaceVariant
    }

    property int forcePid: 0
    Timer {
        id: forceResetTimer
        interval: 3000
        onTriggered: root.forcePid = 0
    }

    Repeater {
        model: ProcessListService.byMemory.slice(0, 6)

        RowLayout {
            id: memRow
            required property var modelData
            Layout.fillWidth: true
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                text: modelData.name
                font.pixelSize: AppearanceService.fontSize.small
                color: AppearanceService.colOnSurface
                elide: Text.ElideRight
            }

            StyledText {
                text: modelData.rssGb >= 1 ? modelData.rssGb.toFixed(1) + " " + LocaleService.t("units.gb", "GB")
                                           : Math.round(modelData.rssGb * 1024) + " " + LocaleService.t("units.mb", "MB")
                font.family: AppearanceService.fontFamilyMono
                font.pixelSize: AppearanceService.fontSize.small
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                readonly property bool isForce: root.forcePid === memRow.modelData.pid
                implicitWidth: isForce ? 26 : 18
                implicitHeight: 18
                radius: 4
                color: killHover.containsMouse || isForce
                    ? Qt.alpha(AppearanceService.colError, isForce ? 0.28 : 0.16)
                    : "transparent"

                StyledText {
                    anchors.centerIn: parent
                    text: parent.isForce ? "-9" : "×"
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: parent.isForce ? 10 : 12
                    font.weight: Font.Bold
                    color: killHover.containsMouse || parent.isForce
                        ? AppearanceService.colError
                        : AppearanceService.colOnSurfaceVariant
                }

                MouseArea {
                    id: killHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const pid = memRow.modelData.pid;
                        if (root.forcePid === pid) {
                            ProcessListService.killProcess(pid, true);
                            root.forcePid = 0;
                        } else {
                            ProcessListService.killProcess(pid, false);
                            root.forcePid = pid;
                            forceResetTimer.restart();
                        }
                    }
                }
            }
        }
    }
}
