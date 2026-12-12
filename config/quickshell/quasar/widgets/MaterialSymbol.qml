pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * MaterialSymbol.qml — Quasar Standardized Material Symbol Icon
 */
Text {
    id: root

    property int iconSize: AppearanceService.fontSize.normal

    font.family: AppearanceService.iconFontFamily
    font.pixelSize: iconSize
    color: AppearanceService.colOnSurface
    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
