pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * ClockWidget.qml — Aurora Glass clock & date button.
 *
 * Click toggles the calendar popup (registered as the "calendar" menu so
 * it cooperates with the rest of the bar's popups). No notification badge —
 * the clock stays purely temporal.
 */
RippleButton {
    id: root

    property string screenName: ""
    readonly property string menuId: "calendar"
    readonly property bool menuOpen: MenuBarService.isOpen(root.menuId, root.screenName)

    property var currentTime: new Date()

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            root.currentTime = new Date();
        }
    }

    implicitHeight: 22
    implicitWidth: clockLayout.implicitWidth + 12
    buttonRadius: 7
    colBackground: (root.containsMouse || root.menuOpen)
        ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)
        : "transparent"
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.fast } }

    onClicked: {
        MenuBarService.toggle(root.menuId, root.screenName);
    }

    RowLayout {
        id: clockLayout
        anchors.centerIn: parent
        spacing: 6

        // Formatted Time (e.g. 23:15)
        StyledText {
            text: Qt.formatTime(root.currentTime, "hh:mm")
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: 11
            font.weight: Font.DemiBold
            color: (root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurface

            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }

        // Refined Separator Dot
        Rectangle {
            implicitWidth: 3
            implicitHeight: 3
            radius: 1.5
            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.60)
            Layout.alignment: Qt.AlignVCenter
        }

        // Clean Subtitle Date (e.g. Wed, Sep 2)
        StyledText {
            text: LocaleService.formatDate(root.currentTime, "ddd, d MMM")
            font.pixelSize: 10
            font.weight: Font.Medium
            color: (root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant

            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }
    }

    // ── Calendar popup ─────────────────────────────────────────────────────
    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 304
        cardPadding: 10
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            CalendarView {
                Layout.fillWidth: true
            }
        ]
    }
}
