pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * PanelCalendar.qml — the month, folded under the panel's date.
 *
 * Inline rather than a popover: a popover hanging off a panel that is itself
 * a popover is one surface too many, and the column has the room.
 */
Item {
    id: root

    property date today: new Date()
    property date shown: new Date()

    implicitHeight: visible ? grid.implicitHeight + head.implicitHeight + 14 : 0

    onVisibleChanged: if (visible) root.shown = root.today

    readonly property bool isThisMonth: root.shown.getFullYear() === root.today.getFullYear()
        && root.shown.getMonth() === root.today.getMonth()

    readonly property int firstWeekday: {
        const d = new Date(root.shown.getFullYear(), root.shown.getMonth(), 1);
        return (d.getDay() + 6) % 7;   // Monday first
    }
    readonly property int daysInMonth: new Date(root.shown.getFullYear(),
                                                root.shown.getMonth() + 1, 0).getDate()

    function step(months: int): void {
        const d = new Date(root.shown);
        d.setDate(1);
        d.setMonth(d.getMonth() + months);
        root.shown = d;
    }

    RowLayout {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top }
        spacing: 4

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

            TapHandler { onTapped: root.shown = root.today }
        }

        CircleButton {
            symbol: "chevron_right"
            onActivated: root.step(1)
        }
    }

    GridLayout {
        id: grid
        anchors { left: parent.left; right: parent.right; top: head.bottom }
        anchors.topMargin: 6
        columns: 7
        rowSpacing: 1
        columnSpacing: 0

        Repeater {
            model: [qsTr("M"), qsTr("T"), qsTr("W"), qsTr("T"), qsTr("F"), qsTr("S"), qsTr("S")]

            StyledText {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: AppearanceService.fontSize.tiny
                color: index >= 5 ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.5)
                                  : AppearanceService.colOnSurfaceVariant
            }
        }

        Repeater {
            model: root.firstWeekday + root.daysInMonth

            Item {
                required property int index
                readonly property int day: index - root.firstWeekday + 1
                readonly property bool isDay: day >= 1
                readonly property bool isToday: isDay && root.isThisMonth
                                                && day === root.today.getDate()

                Layout.fillWidth: true
                Layout.preferredHeight: 24

                Rectangle {
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    radius: 11
                    visible: parent.isToday
                    color: AppearanceService.colPrimary
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: parent.isDay
                    text: parent.day
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.tiny
                    font.weight: parent.isToday ? AppearanceService.fontWeight.cardTitle
                                                : AppearanceService.fontWeight.item
                    color: parent.isToday ? AppearanceService.colOnPrimary
                         : (index % 7) >= 5 ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.55)
                         : AppearanceService.colOnSurface
                }
            }
        }
    }
}
