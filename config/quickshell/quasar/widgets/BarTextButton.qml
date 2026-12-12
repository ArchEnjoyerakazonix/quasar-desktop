pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

RippleButton {
    id: root

    // Hand this button's silhouette to the bar's merge layer; it stops painting
    // its own capsule when merging is on.

    property string title: ""        // NOT `text`: avoids colliding with RippleButton's base API
    property string icon: ""         // Optional Material symbol icon
    property bool active: false
    property string widgetKey: "menus"
    property bool showVisualizer: false
    property bool visualizerActive: false

    readonly property bool isVertical: AppearanceService.barPosition === "left" || AppearanceService.barPosition === "right"

    implicitHeight: isVertical ? 24 : 22
    // 16 px of padding plus 4 px between the buttons pushed the words apart far
    // enough that the row read as four separate controls. A menu bar is one
    // strip of words: macOS keeps them close and lets the hover pill be the
    // only thing that separates them.
    implicitWidth: isVertical ? 26 : (contentLayout.implicitWidth + 14)
    // Fully round: the hover pill is the only shape here, and a capsule reads
    // as a target where a 4px rectangle reads as a leftover box.
    buttonRadius: height / 2

    // A menu button is a word, not an island.
    //
    // It used to be drawn like the telemetry capsules: a fill and a hairline at
    // rest, so a row of them read as a fence of outlines with the words locked
    // inside. Nothing is drawn until the pointer arrives or the menu is open,
    // which is what makes a menu bar read as a menu bar.
    colBackground: root.active
        ? Qt.alpha(AppearanceService.colPrimary, 0.20)
        : (root.containsMouse ? Qt.alpha(AppearanceService.colOnSurface, 0.10) : "transparent")

    colBackgroundHover: root.active
        ? Qt.alpha(AppearanceService.colPrimary, 0.28)
        : Qt.alpha(AppearanceService.colOnSurface, 0.14)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.fast } }

    RowLayout {
        id: contentLayout
        anchors.centerIn: parent
        spacing: root.isVertical ? 0 : 4

        // 1. Text FIRST (on the left, hidden in vertical mode)
        Text {
            id: label
            visible: !root.isVertical && root.title !== ""
            text: root.title
            font.family: AppearanceService.fontFamily
            font.pixelSize: 12
            // Medium, not bold: at this size bold is shouting, and every menu
            // label shouting at once is why the row looked heavy.
            font.weight: root.active ? Font.DemiBold : Font.Medium
            color: root.active ? AppearanceService.colPrimary
                               : AppearanceService.barIslandForeground
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }

        // 2. Icon SECOND (on the right of text, or alone in vertical mode)
        MaterialSymbol {
            visible: root.icon !== "" && (!root.showVisualizer || !root.visualizerActive)
            text: root.icon
            iconSize: 13
            color: root.active ? AppearanceService.colPrimary
                               : AppearanceService.colOnSurfaceVariant
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }

        // 3. Audio Visualizer (live spectrum wave when playing)
        AudioVisualizer {
            visible: root.showVisualizer
            active: root.visualizerActive
            barColor: root.active ? AppearanceService.colPrimary
                                  : (root.containsMouse ? AppearanceService.colPrimary : AppearanceService.barIslandForeground)
            maxHeight: 11
            barWidth: 2
            barSpacing: 1.5
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
