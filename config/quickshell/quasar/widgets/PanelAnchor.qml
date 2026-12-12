pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * PanelAnchor.qml — tells a popup which island it should grow out of.
 *
 * Drop it inside any bar island that opens the quick panel; it reports that
 * island's position in screen space, so the panel can attach its neck to the
 * exact control the user pressed rather than to a guessed corner.
 *
 * The position is re-read at the moment the panel opens, which keeps it correct
 * across bar-edge changes, resizes and monitor switches without watching layout
 * signals: layer-shell windows expose no `x`, so a live binding is not possible.
 */
Item {
    id: reporter

    anchors.fill: parent
    visible: false
    z: -1

    function publish(): void {
        if (typeof GlobalService === "undefined" || reporter.width <= 0)
            return;
        // The bar spans its screen edge, so window-local coordinates are already
        // screen coordinates.
        const p = reporter.mapToItem(null, reporter.width / 2, reporter.height / 2);
        if (p.x <= 0)
            return;
        GlobalService.quickPanelAnchorX = p.x;
        GlobalService.quickPanelAnchorWidth = reporter.width;
        GlobalService.quickPanelAnchorY = p.y;
        GlobalService.quickPanelAnchorHeight = reporter.height;
    }

    Component.onCompleted: Qt.callLater(reporter.publish)

    Connections {
        target: GlobalService
        function onQuickPanelOpenChanged(): void {
            if (GlobalService.quickPanelOpen)
                Qt.callLater(reporter.publish);
        }
    }
}
