pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * CalendarView.qml — Aurora Glass month calendar.
 *
 * Monday-first month grid with smooth month navigation: today wears an
 * accent gradient disc, adjacent-month days are dimmed, hovered days get a
 * quiet glass capsule. Pure presentation — no dependencies beyond tokens.
 */
ColumnLayout {
    id: root

    readonly property date today: new Date()
    property date shownMonth: {
        const d = new Date();
        return new Date(d.getFullYear(), d.getMonth(), 1);
    }

    readonly property int viewYear: shownMonth.getFullYear()
    readonly property int viewMonth: shownMonth.getMonth()
    readonly property int daysInMonth: new Date(viewYear, viewMonth + 1, 0).getDate()
    readonly property int daysInPrevMonth: new Date(viewYear, viewMonth, 0).getDate()
    readonly property int firstWeekday: (new Date(viewYear, viewMonth, 1).getDay() + 6) % 7 // Monday = 0

    readonly property bool viewingCurrentMonth: viewYear === today.getFullYear() && viewMonth === today.getMonth()

    function shiftMonth(delta: int): void {
        shownMonth = new Date(viewYear, viewMonth + delta, 1);
    }

    // 42 cells: leading days from the previous month, this month, trailing fill
    readonly property var cells: {
        const arr = [];
        for (let i = firstWeekday - 1; i >= 0; i--)
            arr.push({ day: daysInPrevMonth - i, inMonth: false });
        for (let d = 1; d <= daysInMonth; d++)
            arr.push({ day: d, inMonth: true });
        while (arr.length < 42)
            arr.push({ day: arr.length - firstWeekday - daysInMonth + 1, inMonth: false });
        return arr;
    }

    readonly property real cellSize: (width - 6 * 3) / 7

    implicitWidth: 284
    implicitHeight: headerRow.implicitHeight + 8 + weekRow.implicitHeight + 4 + dayGrid.implicitHeight
    spacing: 0

    // ── Header: month title + navigation ──────────────────────────────────
    RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: 4

        StyledText {
            Layout.fillWidth: true
            text: LocaleService.monthYear(root.shownMonth)
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: AppearanceService.colOnSurface
        }

        RippleButton {
            implicitWidth: 26
            implicitHeight: 26
            buttonRadius: 13
            colBackground: "transparent"
            colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.8)
            onClicked: root.shiftMonth(-1)

            MaterialSymbol {
                anchors.centerIn: parent
                text: "chevron_left"
                iconSize: 17
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        RippleButton {
            implicitWidth: 26
            implicitHeight: 26
            buttonRadius: 13
            colBackground: root.viewingCurrentMonth ? "transparent" : Qt.alpha(AppearanceService.colPrimary, 0.14)
            colBackgroundHover: Qt.alpha(AppearanceService.colPrimary, 0.24)
            enabled: !root.viewingCurrentMonth
            onClicked: root.shiftMonth(0)

            MaterialSymbol {
                anchors.centerIn: parent
                text: "today"
                iconSize: 15
                color: root.viewingCurrentMonth ? AppearanceService.colOnSurfaceVariant : AppearanceService.colPrimary
            }
        }

        RippleButton {
            implicitWidth: 26
            implicitHeight: 26
            buttonRadius: 13
            colBackground: "transparent"
            colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.8)
            onClicked: root.shiftMonth(1)

            MaterialSymbol {
                anchors.centerIn: parent
                text: "chevron_right"
                iconSize: 17
                color: AppearanceService.colOnSurfaceVariant
            }
        }
    }

    // ── Weekday captions (Monday-first) ───────────────────────────────────
    Row {
        id: weekRow
        Layout.fillWidth: true
        spacing: 3

        Repeater {
            model: LocaleService.t("popover.calendar.weekdays", "M,T,W,T,F,S,S").split(",")

            delegate: Item {
                id: wdItem
                required property string modelData
                required property int index

                width: root.cellSize
                height: 18

                StyledText {
                    anchors.centerIn: parent
                    text: wdItem.modelData
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.2
                    color: AppearanceService.colOnSurfaceVariant
                    opacity: 0.75
                }
            }
        }
    }

    // ── Day grid ──────────────────────────────────────────────────────────
    Grid {
        id: dayGrid
        Layout.fillWidth: true
        columns: 7
        spacing: 3

        Repeater {
            model: root.cells

            delegate: Item {
                id: dayCell
                required property var modelData
                required property int index

                readonly property bool isToday: modelData.inMonth
                    && root.viewingCurrentMonth && modelData.day === root.today.getDate()

                width: root.cellSize
                height: 30

                Rectangle {
                    id: dayBg
                    anchors.centerIn: parent
                    width: 28
                    height: 28
                    radius: 14
                    color: dayCell.isToday
                        ? AppearanceService.colPrimary
                        : (dayMouse.containsMouse && dayCell.modelData.inMonth
                            ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.75)
                            : "transparent")

                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                    StyledText {
                        anchors.centerIn: parent
                        text: dayCell.modelData.day
                        font.family: dayCell.isToday ? AppearanceService.fontFamilyMono : AppearanceService.fontFamily
                        font.pixelSize: 11
                        font.weight: dayCell.isToday ? Font.Bold : (dayCell.modelData.inMonth ? Font.Medium : Font.Normal)
                        color: dayCell.isToday
                            ? AppearanceService.colOnPrimary
                            : (dayCell.modelData.inMonth ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant)
                        opacity: dayCell.modelData.inMonth ? 1.0 : 0.4

                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                    }
                }

                MouseArea {
                    id: dayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.ArrowCursor
                }
            }
        }
    }
}
