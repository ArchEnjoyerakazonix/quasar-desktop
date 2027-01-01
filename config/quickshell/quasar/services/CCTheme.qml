pragma Singleton
pragma ComponentBehavior: Bound

// ─────────────────────────────────────────────────────────────────────────────
//  CCTheme — design tokens for the macOS Sonoma / Sequoia "Control Center" look.
//
//  This is a THIN LAYER on top of AppearanceService: every base colour still
//  comes from your existing Material-You palette, CCTheme only re-maps it into
//  Apple's semantic roles (materials, fills, separators, labels, accent).
//
//  Put this file next to your other singletons:
//      ~/.config/quickshell/quasar/services/CCTheme.qml
//  and use it from any component with:  import "../services"
//  (If your services folder has an explicit qmldir, add:
//       singleton CCTheme 1.0 CCTheme.qml )
// ─────────────────────────────────────────────────────────────────────────────

import QtQuick
import Quickshell

Singleton {
    id: theme

    // ── Mode ────────────────────────────────────────────────────────────────
    readonly property bool dark: AppearanceService.isDark
    readonly property bool glass: AppearanceService.isLiquidGlass

    // ── Tunables (change these, not the components) ─────────────────────────
    property bool translucent: true      // set false if your compositor has no blur
    property bool shadowsEnabled: true   // soft drop shadow under the panel
    property bool useSystemAccent: true  // true → AppearanceService.colPrimary (Quasar Emerald)

    // ── Helpers ─────────────────────────────────────────────────────────────
    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t,
                       a.a + (b.a - a.a) * t);
    }
    function pickFamily(candidates) {
        const available = Qt.fontFamilies();
        for (let i = 0; i < candidates.length; i++) {
            if (available.indexOf(candidates[i]) !== -1)
                return candidates[i];
        }
        return Qt.application.font.family;
    }

    // ── Geometry (Control Center metrics) ───────────────────────────────────
    readonly property int panelWidth: 350
    readonly property int panelRadius: theme.glass ? 24 : 14
    readonly property int cardRadius: theme.glass ? 20 : 10
    readonly property int controlRadius: theme.glass ? 16 : 8
    readonly property int panelPadding: 12
    readonly property int cardPadding: 10
    readonly property int gap: 10              // between level-2 cards
    readonly property int rowGap: 2            // between rows inside a card
    readonly property int rowHeight: 44
    readonly property int tileHeight: 54
    readonly property int chipSize: 28         // circular icon badge
    readonly property int sliderThickness: 28  // horizontal slider height
    readonly property int sliderThicknessV: 34 // vertical slider width
    readonly property int sliderLengthV: 126   // vertical slider height
    readonly property int hairlineWidth: 1

    // ── Motion ──────────────────────────────────────────────────────────────
    readonly property int durFast: 110
    readonly property int durBase: 180
    readonly property int durSlow: 260
    readonly property int easeStandard: Easing.OutCubic

    // ── Materials (level 1: the panel itself) ───────────────────────────────
    readonly property color panelTint: theme.dark ? "#121318" : AppearanceService.colSurfaceContainerHigh
    readonly property real panelOpacity: theme.translucent ? (theme.dark ? 0.92 : 0.88) : 1.0
    readonly property color panelBg: theme.withAlpha(theme.panelTint, theme.panelOpacity)
    readonly property color panelBorder: theme.dark ? Qt.rgba(1, 1, 1, 0.08)
                                                    : Qt.rgba(0, 0, 0, 0.08)
    // Aurora Glass additions
    readonly property color panelSpecular: "transparent"
    readonly property color cardSpecular: "transparent"
    readonly property color accentGlow: theme.withAlpha(theme.accent, 0.35)
    readonly property color outlineHairline: theme.dark ? Qt.rgba(1, 1, 1, 0.08) : theme.withAlpha(AppearanceService.colOutlineVariant, 0.16)

    // ── Fills (level 2: cards, tiles, rows) ─────────────────────────────────
    readonly property color cardBg: theme.glass
        ? AppearanceService.glassCardFill
        : (theme.dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.60))
    readonly property color cardBgHover: theme.glass
        ? AppearanceService.glassCardHover
        : (theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.78))
    readonly property color cardBgActive: theme.glass
        ? Qt.rgba(1, 1, 1, theme.dark ? 0.24 : 0.88)
        : (theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.90))
    readonly property color hoverBg: theme.dark ? Qt.rgba(1, 1, 1, 0.07)
                                                : Qt.rgba(0, 0, 0, 0.05)
    readonly property color hoverStrong: theme.dark ? Qt.rgba(1, 1, 1, 0.14)
                                                    : Qt.rgba(0, 0, 0, 0.10)
    readonly property color controlOff: theme.glass
        ? Qt.rgba(1, 1, 1, theme.dark ? 0.14 : 0.50)
        : (theme.dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.07))

    // ── Separators / hairlines ──────────────────────────────────────────────
    readonly property color hairline: theme.dark ? Qt.rgba(1, 1, 1, 0.09)
                                                 : Qt.rgba(0, 0, 0, 0.07)
    readonly property color separator: theme.dark ? Qt.rgba(1, 1, 1, 0.10)
                                                  : Qt.rgba(0, 0, 0, 0.09)

    // ── Labels ──────────────────────────────────────────────────────────────
    readonly property color textPrimary: AppearanceService.colOnSurface
    readonly property color textSecondary: theme.withAlpha(AppearanceService.colOnSurfaceVariant,
                                                           theme.dark ? 0.68 : 0.62)
    readonly property color textTertiary: theme.withAlpha(AppearanceService.colOnSurfaceVariant,
                                                          theme.dark ? 0.45 : 0.40)

    // ── Accent ──────────────────────────────────────────────────────────────
    readonly property color accentSystem: AppearanceService.colPrimary
    readonly property color accentApple: theme.dark ? "#0A84FF" : "#007AFF"
    readonly property color accent: theme.useSystemAccent ? theme.accentSystem : theme.accentApple
    readonly property color onAccent: theme.useSystemAccent ? AppearanceService.colOnPrimary : "#FFFFFF"
    readonly property color accentQuiet: theme.withAlpha(theme.accent, 0.18)
    readonly property color danger: AppearanceService.colError

    // ── Sliders (Apple: neutral track, white fill, glyph knocked out) ───────
    readonly property color sliderTrack: theme.glass
        ? Qt.rgba(1, 1, 1, theme.dark ? 0.14 : 0.35)
        : (theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08))
    readonly property color sliderTrackHover: theme.glass
        ? Qt.rgba(1, 1, 1, theme.dark ? 0.22 : 0.48)
        : (theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12))
    readonly property color sliderFill: theme.glass ? Qt.rgba(1, 1, 1, 0.92) : "#FFFFFF"
    readonly property color sliderFillMuted: theme.withAlpha(AppearanceService.colError, 0.92)
    readonly property color sliderGlyphOn: "#48484A"   // glyph sitting on the white fill
    readonly property color sliderGlyphOff: theme.textSecondary

    // ── Switch (native NSSwitch metrics) ────────────────────────────────────
    readonly property int switchWidth: 38
    readonly property int switchHeight: 22
    readonly property color switchOff: theme.dark ? Qt.rgba(1, 1, 1, 0.16)
                                                  : Qt.rgba(0.47, 0.47, 0.50, 0.32)
    readonly property color switchKnob: "#FFFFFF"

    // ── Shadow ──────────────────────────────────────────────────────────────
    readonly property color shadowColor: theme.dark ? Qt.rgba(0, 0, 0, 0.60)
                                                    : Qt.rgba(0, 0, 0, 0.24)

    // ── Typography (SF Pro when installed, graceful fallback otherwise) ─────
    readonly property string fontFamily: theme.pickFamily(["Inter", "SF Pro Text", "SF Pro Display",
                                                           "Roboto", "Noto Sans", "DejaVu Sans"])
    readonly property string iconFont: AppearanceService.iconFontFamily

    readonly property int fsTitle: 13     // panel / card titles
    readonly property int fsLabel: 13     // row labels
    readonly property int fsSub: 11       // secondary labels
    readonly property int fsCaption: 11   // slider captions
    readonly property int fsMono: 11

    readonly property int wRegular: Font.Normal
    readonly property int wMedium: Font.Medium
    readonly property int wSemibold: Font.DemiBold

    readonly property int iconSm: 12
    readonly property int iconMd: 14
    readonly property int iconLg: 17
}
