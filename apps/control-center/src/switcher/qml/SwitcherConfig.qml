import QtQuick

// Everything the switcher needs to draw itself, and nothing else.
//
// The module never reads settings.json. The Control Center binds these
// properties to SettingsValue objects; Quickshell binds them to its own config
// layer. Same components, two hosts, zero coupling.
QtObject {
    id: config

    // ---- style ----------------------------------------------------------
    property string style: "isometric3d"   // isometric3d | windows

    // ---- behavior (shared by all styles) ---------------------------------
    property string scope: "currentWorkspace"  // currentWorkspace | allWorkspaces | currentMonitor
    property bool includeMinimized: true
    property bool liveThumbnails: true
    property int thumbnailFps: 15
    property bool wrapAround: true
    property bool showTitles: true
    property bool showAppIcons: true
    property bool dimBackground: true
    property real backgroundDim: 0.45

    // ---- isometric3d -----------------------------------------------------
    property real tiltDeg: 22          // Y rotation of each card
    property real perspective: 1200    // smaller = more dramatic foreshortening
    property real spacing: 0.62        // fraction of card width between cards
    property real curvature: 0.18      // how far the arc bends away from flat
    property bool reflections: true
    property real parallax: 0.35       // depth offset applied to off-centre cards

    // ---- windows ---------------------------------------------------------
    property int columns: 5            // most tiles in a row before it wraps
    property int tileWidth: 240
    property real aspect: 16 / 10
    property int gap: 12
    property real panelOpacity: 0.82   // how solid the acrylic panel is
    property bool showCloseButtons: true
    property string selection: "outline"   // outline | fill | lift

    // ---- host palette ----------------------------------------------------
    // Injected so the switcher matches whatever surrounds it: the settings
    // window in preview mode, the desktop in real use.
    property color accent: "#7CD9A2"
    property color surfaceColor: "#101413"
    property color textColor: "#FFFFFF"
    property int radius: 10
    property bool reduceMotion: false

    // Motion tokens live here rather than in each style, so all three animate
    // at one tempo and honour reduceMotion in one place.
    readonly property int durShort: reduceMotion ? 0 : 120
    readonly property int durMedium: reduceMotion ? 0 : 220
    readonly property int easingCurve: Easing.OutCubic

    /**
     * Bulk-apply a plain object of the same shape, ignoring unknown keys.
     * Quickshell hands us parsed JSON straight from settings.json, which may
     * come from a newer Control Center than the running shell.
     */
    function applyJson(o) {
        if (!o)
            return
        for (const key in o) {
            if (config[key] !== undefined && typeof config[key] !== "function")
                config[key] = o[key]
        }
    }
}
