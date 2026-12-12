pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * SwapPopover.qml — pressure, not fullness.
 *
 * How full swap is says very little: pages parked there hours ago cost
 * nothing. What hurts is time spent waiting on memory, which the kernel
 * measures directly. That is the headline here, and the fill is the footnote.
 */
ReadoutPopover {
    id: root

    symbol: "swap_horiz"
    title: LocaleService.t("popover.swap.title", "Swap")
    level: SystemMonitorService.swapUsage
    accent: SystemMonitorService.memPressure60 > 5 ? AppearanceService.colError
          : AppearanceService.colSecondary
    caption: SystemMonitorService.swapTotalGb > 0
        ? LocaleService.t("popover.swap.caption", "%1 of %2 GB")
            .replace("%1", SystemMonitorService.swapUsedGb.toFixed(1))
            .replace("%2", Math.round(SystemMonitorService.swapTotalGb))
        : LocaleService.t("popover.swap.none", "No swap configured")
    headline: SystemMonitorService.swapPercent + "%"

    MeterBar {
        Layout.fillWidth: true
        thickness: 10
        segments: [
            { fraction: SystemMonitorService.swapUsage,
              color: SystemMonitorService.swapUsage > 0.5 ? AppearanceService.colTertiary
                                                          : AppearanceService.colPrimary }
        ]
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
        visible: SystemMonitorService.hasPressure
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: SystemMonitorService.hasPressure
        spacing: 8

        StyledText {
            text: LocaleService.t("popover.swap.stalled", "Time stalled waiting for memory")
            font.pixelSize: AppearanceService.fontSize.tiny
            color: AppearanceService.colOnSurfaceVariant
        }

        Repeater {
            model: [
                { label: LocaleService.t("popover.swap.10s", "10 seconds"), value: SystemMonitorService.memPressure10 },
                { label: LocaleService.t("popover.swap.1m", "1 minute"),   value: SystemMonitorService.memPressure60 },
                { label: LocaleService.t("popover.swap.5m", "5 minutes"),  value: SystemMonitorService.memPressure300 }
            ]

            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 10

                StyledText {
                    Layout.preferredWidth: 74
                    text: modelData.label
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colOnSurfaceVariant
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: AppearanceService.colSurfaceContainerHighest

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, modelData.value / 100))
                        height: parent.height
                        radius: parent.radius
                        color: modelData.value > 20 ? AppearanceService.colError
                             : modelData.value > 5 ? AppearanceService.colTertiary
                             : AppearanceService.colPrimary

                        Behavior on width {
                            NumberAnimation { duration: AppearanceService.anim.slow }
                        }
                    }
                }

                StyledText {
                    Layout.preferredWidth: 42
                    horizontalAlignment: Text.AlignRight
                    text: modelData.value.toFixed(1) + "%"
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colOnSurface
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: SystemMonitorService.memPressure60 < 1
                ? LocaleService.t("popover.swap.idle", "Nothing is waiting on memory.")
                : LocaleService.t("popover.swap.waiting", "Processes are being made to wait for memory.")
            font.pixelSize: AppearanceService.fontSize.tiny
            color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.8)
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: !SystemMonitorService.hasPressure
        wrapMode: Text.WordWrap
        text: LocaleService.t("popover.swap.no_pressure", "This kernel does not report memory pressure.")
        font.pixelSize: AppearanceService.fontSize.small
        color: AppearanceService.colOnSurfaceVariant
    }
}
