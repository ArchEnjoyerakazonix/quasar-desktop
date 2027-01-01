pragma Singleton
import QtQuick
import Quasar.Core

QtObject {
    id: theme

    // ---- live settings ------------------------------------------------
    // The appearance a user picks applies to this app too: accent, font,
    // corner radius, contrast, text scale and motion all come from the store.
    function _setting(path, fallback) {
        if (typeof Settings === "undefined")
            return fallback
        const v = Settings.value(path)
        return (v === undefined || v === null || v === "") ? fallback : v
    }

    property string activeTheme: _setting("appearance.theme", "default")
    readonly property bool isLiquidGlass: activeTheme === "liquid-glass"

    property string colorScheme: _setting("appearance.colorScheme", "dark")
    property string contrast:    _setting("appearance.contrast", "standard")
    // The palette the shell is wearing, when there is one. The settings
    // application used to derive its own colours from the stored accent, so it
    // stayed on the colour that was picked while the shell had long since moved
    // to whatever the wallpaper generated -- the one window on the desktop that
    // disagreed with the desktop it configures.
    // Referenced directly rather than behind a typeof guard: a guard reads as
    // caution but stops the singleton from ever being created, so the palette
    // it publishes stayed empty.
    readonly property var derived: ColorPalette.derivedPalette || ({})

    function _derived(key, fallback) {
        const v = theme.derived[key]
        return (v === undefined || v === null || v === "") ? fallback : v
    }

    readonly property bool followsWallpaper:
        !isLiquidGlass
        && _setting("appearance.accentSource", "wallpaper") === "wallpaper"
        && _setting("appearance.themeSync.enabled", true) !== false
        && _setting("appearance.themeSync.settingsApp", true) !== false
        && theme.derived["primary"] !== undefined

    property color storedAccent: _setting("appearance.accentColor", "#7CD9A2")
    readonly property color accentColor: theme.followsWallpaper
        ? theme._derived("primary", theme.storedAccent) : theme.storedAccent
    property bool reduceMotion:  _setting("appearance.reduceMotion", false)
    property bool reduceTransparency: _setting("appearance.reduceTransparency", false)
    property string fontFamily:  _setting("appearance.fontFamily", "Inter")
    property int baseFontSize:   _setting("appearance.fontSize", 10)
    property real textScale:     _setting("accessibility.textScale", 1.0)
    property int cornerRadius:   _setting("appearance.cornerRadius", 12)

    readonly property bool dark: colorScheme !== "light"
    readonly property bool highContrast: contrast === "high"

    function toggleDark() {
        const next = (colorScheme === "light") ? "dark" : "light"
        theme.colorScheme = next
        if (typeof Settings !== "undefined")
            Settings.setValue("appearance.colorScheme", next)
    }

    function setReduceMotion(on) {
        theme.reduceMotion = on
        if (typeof Settings !== "undefined")
            Settings.setValue("appearance.reduceMotion", on)
    }

    // ---- colour ---------------------------------------------------------
    // High contrast keeps its own black and white: it exists precisely to
    // override whatever a wallpaper suggested.
    readonly property bool wallpaperSurfaces: theme.followsWallpaper && !highContrast

    readonly property color primary:             accentColor
    readonly property color onPrimaryColor:      wallpaperSurfaces
        ? theme._derived("primaryText", dark ? "#00391F" : "#FFFFFF")
        : (dark ? "#00391F" : "#FFFFFF")
    readonly property color primaryContainer:    dark ? Qt.darker(accentColor, 2.6) : Qt.lighter(accentColor, 1.6)

    readonly property color surface: highContrast ? (dark ? "#000000" : "#FFFFFF")
        : isLiquidGlass ? (dark ? Qt.rgba(0.06, 0.09, 0.14, 0.72) : Qt.rgba(0.92, 0.96, 1.0, 0.78))
        : wallpaperSurfaces ? theme._derived("surface", dark ? "#0e1311" : "#F4F6F4")
        : (dark ? "#0e1311" : "#F4F6F4")
    readonly property color surfaceContainerLow: highContrast ? (dark ? "#0a0a0a" : "#F2F2F2")
        : isLiquidGlass ? (dark ? Qt.rgba(0.08, 0.12, 0.18, 0.44) : Qt.rgba(0.95, 0.98, 1.0, 0.56))
        : wallpaperSurfaces ? (dark ? Qt.lighter(surface, 1.10) : Qt.darker(surface, 1.04))
        : (dark ? "#151b18" : "#E8ECE8")
    readonly property color surfaceContainer: highContrast ? (dark ? "#121212" : "#FFFFFF")
        : isLiquidGlass ? (dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.56))
        : wallpaperSurfaces ? theme._derived("surfaceContainer", dark ? "#1c2320" : "#FFFFFF")
        : (dark ? "#1c2320" : "#FFFFFF")
    readonly property color surfaceContainerHigh: highContrast ? (dark ? "#1e1e1e" : "#E4E4E4")
        : isLiquidGlass ? (dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.74))
        : wallpaperSurfaces ? (dark ? Qt.lighter(surfaceContainer, 1.28) : Qt.darker(surfaceContainer, 1.06))
        : (dark ? "#26302c" : "#DFE5DF")
    readonly property color surfaceContainerHighest: highContrast ? (dark ? "#2a2a2a" : "#D6D6D6")
        : isLiquidGlass ? (dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.86))
        : wallpaperSurfaces ? (dark ? Qt.lighter(surfaceContainer, 1.55) : Qt.darker(surfaceContainer, 1.12))
        : (dark ? "#323e39" : "#D4DCD4")

    readonly property color onSurfaceColor: highContrast ? (dark ? "#FFFFFF" : "#000000")
        : wallpaperSurfaces ? theme._derived("text", dark ? "#FFFFFF" : "#151B18")
        : (dark ? "#FFFFFF" : "#151B18")
    readonly property color onSurfaceVariantColor: highContrast ? (dark ? "#E6E6E6" : "#1A1A1A")
        : wallpaperSurfaces ? theme._derived("subtext", dark ? "#B4BEB8" : "#55625A")
        : (dark ? "#B4BEB8" : "#55625A")
    readonly property color outline: highContrast ? (dark ? "#FFFFFF" : "#000000")
        : wallpaperSurfaces ? theme._derived("outline", dark ? "#606c66" : "#8A968E")
        : (dark ? "#606c66" : "#8A968E")
    readonly property color outlineVariant: highContrast ? (dark ? "#9AA5A0" : "#4A4A4A")
        : isLiquidGlass ? (dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.72))
        : wallpaperSurfaces ? Qt.alpha(theme._derived("outline", "#606c66"), 0.45)
        : (dark ? "#3d4943" : "#D0D8D2")

    // semantic colours -- pages used to hardcode these hex values one by one
    readonly property color error: theme.wallpaperSurfaces
        ? theme._derived("error", "#FFB4AB") : "#FFB4AB"
    readonly property color errorContainer:   "#93000A"
    readonly property color danger:           "#EF4444"
    readonly property color warning:          "#F59E0B"
    readonly property color success:          "#10B981"

    readonly property color inverseSurface:   dark ? "#E2E4E1" : "#1A221E"
    readonly property color inverseOnSurface: dark ? "#2E312F" : "#F0F4F0"
    readonly property color inversePrimary:   Qt.darker(accentColor, 1.8)

    // state layers
    readonly property color hoverLayer:    Qt.rgba(onSurfaceColor.r, onSurfaceColor.g, onSurfaceColor.b, dark ? 0.06 : 0.05)
    readonly property color pressedLayer:  Qt.rgba(onSurfaceColor.r, onSurfaceColor.g, onSurfaceColor.b, dark ? 0.11 : 0.09)
    readonly property color selectedLayer: Qt.rgba(primary.r, primary.g, primary.b, dark ? 0.16 : 0.14)

    // ---- metrics: Fluent density, M3 shape ---------------------------
    readonly property int unit: 4
    readonly property int rowHeight: Math.round(48 * Math.max(1.0, textScale))
    readonly property int rowHeightTwoLine: Math.round(64 * Math.max(1.0, textScale))
    readonly property int navItemHeight: Math.round(40 * Math.max(1.0, textScale))
    readonly property int navWidthExpanded: 280
    readonly property int navWidthRail: 68
    readonly property int contentMaxWidth: 1000
    readonly property int gutter: 24
    readonly property int cardGap: 3
    readonly property int radiusCard: isLiquidGlass ? Math.max(14, cornerRadius) : Math.max(0, Math.round(cornerRadius * 0.67))
    readonly property int radiusControl: cornerRadius
    readonly property int iconSize: 20

    // ---- type --------------------------------------------------------
    function _fs(pt) { return Math.round(pt * textScale) }
    readonly property int fsDisplay: _fs(baseFontSize + 16)
    readonly property int fsTitle:   _fs(baseFontSize + 8)
    readonly property int fsSubtitle: _fs(baseFontSize + 5)
    readonly property int fsBody:    _fs(baseFontSize + 3)
    readonly property int fsCaption: _fs(baseFontSize + 2)
    readonly property int fsSmall:   _fs(baseFontSize + 1)

    // ---- motion (M3 easing) ------------------------------------------
    readonly property int durShort:  reduceMotion ? 0 : 120
    readonly property int durMedium: reduceMotion ? 0 : 220
    readonly property int durLong:   reduceMotion ? 0 : 350
    readonly property int durationShort:  durShort
    readonly property int durationMedium: durMedium
    readonly property int durationLong:   durLong
    readonly property var emphasized: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
    readonly property var standard:   [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]

    property var _conn: Connections {
        target: typeof Settings !== "undefined" ? Settings : null
        function onValueChanged(path, value) {
            switch (path) {
            case "appearance.theme":              theme.activeTheme = String(value); break
            case "appearance.colorScheme":        theme.colorScheme = String(value); break
            case "appearance.contrast":           theme.contrast = String(value); break
            case "appearance.accentColor":        theme.accentColor = String(value); break
            case "appearance.reduceMotion":       theme.reduceMotion = Boolean(value); break
            case "appearance.reduceTransparency": theme.reduceTransparency = Boolean(value); break
            case "appearance.fontFamily":         theme.fontFamily = String(value); break
            case "appearance.fontSize":           theme.baseFontSize = Number(value); break
            case "appearance.cornerRadius":       theme.cornerRadius = Number(value); break
            case "accessibility.textScale":       theme.textScale = Number(value); break
            }
        }
    }
}
