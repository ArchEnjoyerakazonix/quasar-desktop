pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * TasksMenu.qml — the bar's entry to the planner.
 *
 * Unlike its neighbours it opens a window rather than a PopupCard: the panel
 * needs the keyboard, and the bar asks for no keyboard focus. The button still
 * behaves like the rest of the menu strip -- same shape, same hover pill, same
 * active tint -- so the row reads as one set of controls.
 */
BarTextButton {
    id: root

    required property string screenName

    title: LocaleService.t("bar.tasks", "Tasks")
    icon: "checklist"
    widgetKey: "menu_tasks"
    active: TaskService.panelOpen

    onClicked: {
        // Opening the planner closes whatever menu is down, the way clicking
        // any other menu does.
        MenuBarService.closeAll();
        root.publishAnchor();
        TaskService.togglePanel();
    }

    /// The bar window spans the screen from x = 0, so the button's position
    /// inside it is already the position on screen. The panel is hung from the
    /// button's left edge rather than centred on it: every other menu in this
    /// bar opens left-aligned under its title, and a 430 px card centred on a
    /// 46 px button threw most of itself out to the left of what was clicked.
    function publishAnchor(): void {
        const p = root.mapToItem(null, 0, 0);
        if (p)
            TaskService.anchorX = p.x;
    }

    onXChanged: root.publishAnchor()
    onWidthChanged: root.publishAnchor()
    Component.onCompleted: root.publishAnchor()

    // A count of what is waiting, and red when something is late. The bar
    // should be able to tell you that without being opened.
    Rectangle {
        id: badge

        visible: TaskService.openCount > 0 && !root.isVertical
        anchors.right: parent.right
        anchors.rightMargin: -1
        anchors.top: parent.top
        anchors.topMargin: 1

        implicitWidth: Math.max(13, count.implicitWidth + 7)
        implicitHeight: 13
        radius: 6.5

        color: TaskService.overdueCount > 0 ? AppearanceService.colError
                                            : AppearanceService.colPrimary

        Text {
            id: count
            anchors.centerIn: parent
            text: TaskService.overdueCount > 0 ? TaskService.overdueCount
                                               : TaskService.openCount
            font.family: AppearanceService.fontFamily
            font.pixelSize: 9
            font.weight: Font.DemiBold
            color: AppearanceService.colBackground
        }

        // A late task is worth a glance, not a light show: one slow pulse.
        SequentialAnimation on opacity {
            running: badge.visible && TaskService.overdueCount > 0
            loops: Animation.Infinite
            NumberAnimation { to: 0.55; duration: 900; easing.type: Easing.InOutQuad }
            NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutQuad }
        }
    }
}
