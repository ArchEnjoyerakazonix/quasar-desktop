pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * StyledText.qml — Quasar Standardized Text Component
 *
 * Enforces unified typography scale, font family, and contrast colors.
 */
Text {
    id: root

    font.family: AppearanceService.fontFamily
    font.pixelSize: AppearanceService.fontSize.normal
    color: AppearanceService.colOnSurface
    renderType: Text.NativeRendering
}
