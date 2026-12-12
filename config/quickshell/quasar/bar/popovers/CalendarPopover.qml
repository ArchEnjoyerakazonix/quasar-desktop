pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * CalendarPopover.qml — the month, with today on it.
 *
 * A calendar and not an agenda: nothing on this machine publishes events, and
 * a grid with a permanently empty "upcoming" list under it would be a promise
 * the desktop cannot keep.
 */
ReadoutPopover {
    id: root

    property date shown: new Date()
    property date selectedDate: new Date()
    readonly property date today: new Date()

    symbol: "calendar_month"
    title: LocaleService.t("popover.calendar.title", "Calendar")
    accent: AppearanceService.colPrimary
    caption: LocaleService.formatDate(root.selectedDate, "dddd, d MMMM yyyy")
    headline: String(root.selectedDate.getDate())

    readonly property bool isThisMonth: root.shown.getFullYear() === root.today.getFullYear()
        && root.shown.getMonth() === root.today.getMonth()

    function step(months: int): void {
        const d = new Date(root.shown);
        d.setDate(1);
        d.setMonth(d.getMonth() + months);
        root.shown = d;
    }

    function stepYears(years: int): void {
        const d = new Date(root.shown);
        d.setFullYear(d.getFullYear() + years);
        root.shown = d;
    }

    onOpenChanged: if (open) {
        root.shown = new Date();
        root.selectedDate = new Date();
    }

    // Monday-first, which is what the rest of the interface assumes.
    readonly property int firstWeekday: {
        const d = new Date(root.shown.getFullYear(), root.shown.getMonth(), 1);
        return (d.getDay() + 6) % 7;
    }
    readonly property int daysInMonth: new Date(root.shown.getFullYear(),
                                                root.shown.getMonth() + 1, 0).getDate()

    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        CircleButton {
            symbol: "first_page"
            onActivated: root.stepYears(-1)
        }

        CircleButton {
            symbol: "chevron_left"
            onActivated: root.step(-1)
        }

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: LocaleService.monthYear(root.shown)
            font.pixelSize: AppearanceService.fontSize.small
            font.weight: AppearanceService.fontWeight.itemStrong
            color: AppearanceService.colOnSurfaceVariant

            TapHandler {
                cursorShape: Qt.PointingHandCursor
                onTapped: {
                    root.shown = new Date();
                    root.selectedDate = new Date();
                }
            }
        }

        CircleButton {
            symbol: "chevron_right"
            onActivated: root.step(1)
        }

        CircleButton {
            symbol: "last_page"
            onActivated: root.stepYears(1)
        }
    }

    // Weekday initials
    RowLayout {
        Layout.fillWidth: true
        spacing: 0

        Repeater {
            model: LocaleService.t("popover.calendar.weekdays", "M,T,W,T,F,S,S").split(",")

            StyledText {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: AppearanceService.fontSize.tiny
                color: index >= 5 ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.55)
                                  : AppearanceService.colOnSurfaceVariant
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 7
        rowSpacing: 2
        columnSpacing: 0

        Repeater {
            model: root.firstWeekday + root.daysInMonth

            Item {
                id: dayCell
                required property int index
                readonly property int day: index - root.firstWeekday + 1
                readonly property bool isDay: day >= 1
                readonly property bool isToday: isDay && root.isThisMonth
                                                && day === root.today.getDate()
                readonly property bool isSelected: isDay
                    && root.selectedDate.getFullYear() === root.shown.getFullYear()
                    && root.selectedDate.getMonth() === root.shown.getMonth()
                    && root.selectedDate.getDate() === day
                readonly property bool isWeekend: (index % 7) >= 5

                Layout.fillWidth: true
                Layout.preferredHeight: 26

                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: 12
                    visible: dayCell.isDay && (dayCell.isToday || dayCell.isSelected || dayHover.hovered)
                    color: dayCell.isToday ? AppearanceService.colPrimary
                         : dayCell.isSelected ? Qt.alpha(AppearanceService.colPrimary, 0.35)
                         : Qt.alpha(AppearanceService.colOnSurface, 0.10)
                    border.color: dayCell.isSelected && !dayCell.isToday ? AppearanceService.colPrimary : "transparent"
                    border.width: dayCell.isSelected && !dayCell.isToday ? 1 : 0
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: dayCell.isDay
                    text: dayCell.day
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.small
                    font.weight: (dayCell.isToday || dayCell.isSelected) ? AppearanceService.fontWeight.cardTitle
                                                                        : AppearanceService.fontWeight.item
                    color: dayCell.isToday ? AppearanceService.colOnPrimary
                         : dayCell.isSelected ? AppearanceService.colPrimary
                         : dayCell.isWeekend ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                         : AppearanceService.colOnSurface
                }

                HoverHandler {
                    id: dayHover
                    enabled: dayCell.isDay
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    enabled: dayCell.isDay
                    onTapped: {
                        root.selectedDate = new Date(root.shown.getFullYear(), root.shown.getMonth(), dayCell.day);
                    }
                }
            }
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
            text: LocaleService.t("popover.calendar.week", "Week %1").replace("%1", root.weekNumber)
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurfaceVariant
        }

        Item { Layout.fillWidth: true }

        StyledText {
            text: LocaleService.t("popover.calendar.days_left", "%1 days left this year").replace("%1", root.daysLeftInYear)
            font.pixelSize: AppearanceService.fontSize.small
            color: AppearanceService.colOnSurfaceVariant
        }
    }

    readonly property int weekNumber: {
        // ISO week: Thursday decides which year a week belongs to.
        const d = new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate());
        const dayNumber = (d.getDay() + 6) % 7;
        d.setDate(d.getDate() - dayNumber + 3);
        const firstThursday = new Date(d.getFullYear(), 0, 4);
        const firstDayNumber = (firstThursday.getDay() + 6) % 7;
        firstThursday.setDate(firstThursday.getDate() - firstDayNumber + 3);
        return 1 + Math.round((d - firstThursday) / (7 * 24 * 3600 * 1000));
    }

    readonly property int daysLeftInYear: {
        const end = new Date(root.today.getFullYear(), 11, 31);
        return Math.round((end - root.today) / (24 * 3600 * 1000));
    }
}
