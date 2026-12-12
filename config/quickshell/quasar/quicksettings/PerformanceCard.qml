pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * PerformanceCard.qml — what the machine is doing, at a glance.
 *
 * Four dials rather than four progress bars: a bar tells you a number you were
 * going to read anyway, an arc tells you "near the top" from across the room.
 * The accent turns to the error colour past 90% so a pinned resource stands
 * out without a second glance.
 */
CCCard {
    id: card

    contentItem: layout

    function heat(fraction: real): color {
        if (fraction >= 0.9)
            return AppearanceService.colError;
        if (fraction >= 0.75)
            return AppearanceService.colTertiary;
        return AppearanceService.colPrimary;
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 10

        StyledText {
            text: LocaleService.t("perf.title", "Performance")
            font.pixelSize: AppearanceService.fontSize.small
            font.weight: AppearanceService.fontWeight.sectionTitle
            color: AppearanceService.colOnSurfaceVariant
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Gauge {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                value: SystemMonitorService.cpuUsage
                accent: card.heat(SystemMonitorService.cpuUsage)
                label: LocaleService.t("perf.cpu", "CPU")
            }

            Gauge {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                value: SystemMonitorService.memUsage
                accent: card.heat(SystemMonitorService.memUsage)
                label: SystemMonitorService.memTotalGb > 0
                    ? SystemMonitorService.memUsedGb.toFixed(1) + "/"
                      + Math.round(SystemMonitorService.memTotalGb) + "G"
                    : LocaleService.t("perf.ram", "RAM")
            }

            Gauge {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                // Scaled against 100°C so the dial means the same thing on any
                // machine; anything past 90 is already the error colour.
                value: SystemMonitorService.tempC > 0 ? SystemMonitorService.tempC / 100 : 0
                accent: card.heat(SystemMonitorService.tempC / 100)
                readout: SystemMonitorService.tempC > 0
                    ? SystemMonitorService.tempC + "°" : "--"
                label: LocaleService.t("perf.temp", "Temp")
            }

            Gauge {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                value: SystemMonitorService.diskUsage
                accent: card.heat(SystemMonitorService.diskUsage)
                label: SystemMonitorService.diskTotalGb > 0
                    ? Math.round(SystemMonitorService.diskTotalGb) + "G"
                    : LocaleService.t("perf.disk", "Disk")
            }
        }
    }
}
