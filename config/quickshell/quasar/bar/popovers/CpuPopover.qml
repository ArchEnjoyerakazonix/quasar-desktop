pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * CpuPopover.qml — load, per core, over the last minute.
 *
 * A single percentage cannot tell a machine idling across every core from one
 * pinned on a single thread, and those are different problems. The bars say
 * which; the sparkline says whether it just started; the list says what to
 * close.
 */
ReadoutPopover {
    id: root

    symbol: "memory"
    title: LocaleService.t("popover.cpu.title", "Processor")
    level: SystemMonitorService.cpuUsage
    accent: SystemMonitorService.cpuUsage > 0.9 ? AppearanceService.colError
          : SystemMonitorService.cpuUsage > 0.6 ? AppearanceService.colTertiary
          : AppearanceService.colPrimary
    caption: LocaleService.t("popover.cpu.cores", "%1 cores").replace("%1", SystemMonitorService.coreUsage.length)
    headline: SystemMonitorService.cpuPercent + "%"

    onOpenChanged: ProcessListService.watching = open

    Sparkline {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        values: SystemMonitorService.cpuHistory
        capacity: SystemMonitorService.historyLength
        stroke: SystemMonitorService.cpuUsage > 0.9 ? AppearanceService.colError
                                                    : AppearanceService.colPrimary
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 44
        spacing: 3

        Repeater {
            model: SystemMonitorService.coreUsage

            Item {
                required property real modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.height
                    radius: 3
                    color: AppearanceService.colSurfaceContainerHighest
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.max(2, parent.height * modelData)
                    radius: 3
                    color: modelData > 0.9 ? AppearanceService.colError
                         : modelData > 0.6 ? AppearanceService.colTertiary
                         : AppearanceService.colPrimary

                    Behavior on height {
                        NumberAnimation {
                            duration: AppearanceService.anim.normal
                            easing.type: Easing.Bezier
                            easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                        }
                    }
                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.normal } }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    StyledText {
        text: LocaleService.t("popover.cpu.busiest", "Busiest right now")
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
        model: ProcessListService.byCpu.slice(0, 6)

        RowLayout {
            id: cpuRow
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
                text: modelData.cpu.toFixed(1) + "%"
                font.family: AppearanceService.fontFamilyMono
                font.pixelSize: AppearanceService.fontSize.small
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                readonly property bool isForce: root.forcePid === cpuRow.modelData.pid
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
                        const pid = cpuRow.modelData.pid;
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
