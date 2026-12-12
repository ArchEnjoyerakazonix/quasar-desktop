import QtQuick
import QtQuick.Controls.Basic
import Quasar.App
import Quasar.Core

Item {
    id: root

    signal closeRequested()

    enum SizeClass { Compact, Medium, Expanded, ExtraLarge }

    readonly property int sizeClass: width < 640  ? AdaptiveLayout.Compact
                                   : width < 860  ? AdaptiveLayout.Medium
                                   : width < 1400 ? AdaptiveLayout.Expanded
                                                  : AdaptiveLayout.ExtraLarge

    readonly property bool compactMode: sizeClass === AdaptiveLayout.Compact
    readonly property bool railMode:    sizeClass === AdaptiveLayout.Medium

    SettingsValue { id: navMode; path: "appearance.controlCenter.mode" }
    SettingsValue { id: navWidth; path: "appearance.controlCenter.width" }

    readonly property string prefMode: navMode.value || "auto"
    readonly property int customExpandedWidth: navWidth.value || Theme.navWidthExpanded

    readonly property bool effectiveRailMode: prefMode === "compact" ? true
                                            : prefMode === "expanded" ? false
                                            : root.railMode
    readonly property bool effectiveCompactMode: prefMode === "compact" ? false
                                               : prefMode === "expanded" ? false
                                               : root.compactMode

    // In compact and rail modes the sidebar search field is not on screen, so the
    // drawer -- which always hosts a full-width nav pane -- stands in for it.
    function focusSearch() {
        if (effectiveCompactMode || effectiveRailMode) {
            drawer.open()
            drawerPane.focusSearch()
        } else {
            pane.focusSearch()
        }
    }

    NavPane {
        id: pane
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: root.effectiveCompactMode ? 0 : (root.effectiveRailMode ? Theme.navWidthRail : root.customExpandedWidth)
        visible: width > 0
        rail: root.effectiveRailMode
        onSearchRequested: root.focusSearch()

        Behavior on width {
            NumberAnimation {
                duration: Theme.durMedium
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.emphasized
            }
        }
    }

    ContentArea {
        anchors { left: pane.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        showMenuButton: root.compactMode
        onMenuRequested: drawer.open()
        onCloseRequested: root.closeRequested()
    }

    Drawer {
        id: drawer
        edge: Qt.LeftEdge
        width: Math.min(Theme.navWidthExpanded, root.width * 0.86)
        height: root.height
        dragMargin: root.compactMode ? Qt.styleHints.startDragDistance : -1
        background: Rectangle { color: Theme.surfaceContainerLow }

        NavPane {
            id: drawerPane
            anchors.fill: parent
            rail: false
            onNavigated: drawer.close()
        }
    }
}
