pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Io
import "../../services"
import "../../widgets"

/**
 * ClockPopover.qml — the time, drawn round.
 *
 * The only circular face in the set, on purpose: a clock is the one readout
 * everyone already has a mental picture of, and a ring of digits is not it.
 * The second hand sweeps rather than ticks, because a hand that jumps once a
 * second is a thing that has stopped eleven times a minute.
 */
ReadoutPopover {
    id: root

    property date now: new Date()

    symbol: "schedule"
    title: LocaleService.t("popover.clock.title", "Clock")
    accent: AppearanceService.colTertiary
    level: (root.now.getHours() % 12 + root.now.getMinutes() / 60) / 12
    caption: LocaleService.formatDate(root.now, "dddd, d MMMM")
    headline: Qt.formatTime(root.now, "hh:mm")

    Timer {
        interval: 50
        repeat: true
        running: root.effectiveOpen
        onTriggered: root.now = new Date()
    }

    readonly property real seconds: root.now.getSeconds() + root.now.getMilliseconds() / 1000
    readonly property real minutes: root.now.getMinutes() + root.seconds / 60
    readonly property real hours: (root.now.getHours() % 12) + root.minutes / 60

    Item {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 132
        Layout.preferredHeight: 132

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: AppearanceService.colSurfaceContainerHighest
                strokeWidth: 2
                PathAngleArc {
                    centerX: 66; centerY: 66
                    radiusX: 62; radiusY: 62
                    startAngle: 0; sweepAngle: 360
                }
            }

            // The minute the hour is in, as an arc: the face says "quarter
            // past" before you have read a single digit.
            ShapePath {
                fillColor: "transparent"
                strokeColor: AppearanceService.colPrimary
                strokeWidth: 3
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 66; centerY: 66
                    radiusX: 62; radiusY: 62
                    startAngle: -90
                    sweepAngle: root.minutes / 60 * 360
                }
            }
        }

        // Hour ticks
        Repeater {
            model: 12
            Rectangle {
                required property int index
                width: index % 3 === 0 ? 2 : 1
                height: index % 3 === 0 ? 8 : 5
                radius: 1
                color: index % 3 === 0 ? AppearanceService.colOnSurfaceVariant
                                       : Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.4)
                x: 66 - width / 2
                y: 12
                transform: Rotation {
                    origin.x: 1
                    origin.y: 54
                    angle: index * 30
                }
            }
        }

        Rectangle {   // hour hand
            width: 4; height: 34; radius: 2
            color: AppearanceService.colOnSurface
            x: 66 - width / 2
            y: 66 - height
            transform: Rotation { origin.x: 2; origin.y: 34; angle: root.hours * 30 }
        }

        Rectangle {   // minute hand
            width: 3; height: 48; radius: 1.5
            color: AppearanceService.colOnSurface
            x: 66 - width / 2
            y: 66 - height
            transform: Rotation { origin.x: 1.5; origin.y: 48; angle: root.minutes * 6 }
        }

        Rectangle {   // second hand
            width: 1.5; height: 54
            color: AppearanceService.colPrimary
            x: 66 - width / 2
            y: 66 - height
            transform: Rotation { origin.x: 0.75; origin.y: 54; angle: root.seconds * 6 }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 7; height: 7; radius: 3.5
            color: AppearanceService.colPrimary
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    RowLayout {
        Layout.fillWidth: true

        StyledText {
            text: LocaleService.t("popover.clock.seconds", "Seconds")
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurfaceVariant
        }
        Item { Layout.fillWidth: true }
        StyledText {
            text: Qt.formatTime(root.now, "hh:mm:ss")
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurface
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.uptime !== ""

        StyledText {
            text: LocaleService.t("popover.clock.up", "Up")
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurfaceVariant
        }
        Item { Layout.fillWidth: true }
        StyledText {
            text: root.uptime
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurface
        }
    }

    property string uptime: ""

    Process {
        id: uptimeProc
        command: ["sh", "-c", "cut -d. -f1 /proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                const total = parseInt(String(text).trim(), 10);
                if (isNaN(total)) return;
                const d = Math.floor(total / 86400);
                const h = Math.floor((total % 86400) / 3600);
                const m = Math.floor((total % 3600) / 60);
                root.uptime = (d > 0 ? d + LocaleService.t("units.d", "d ") : "") + h + LocaleService.t("units.h", "h ") + m + LocaleService.t("units.m", "m");
            }
        }
    }

    onOpenChanged: if (open && !uptimeProc.running) uptimeProc.running = true
}
