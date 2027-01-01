pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "ProcessHelper.js" as ProcessHelper

/**
 * AppearanceService.qml — Quasar Quickshell Appearance & M3 Theming Singleton
 *
 * Implements:
 * 1. Material Design 3 token properties with default dark fallback for zero-latency boot.
 * 2. Asynchronous dynamic theme generation via matugen CLI wrapped with pdeathsig_wrapper.
 * 3. WCAG 2.1 AA luminance & contrast ratio validation and sanitization.
 * 4. FOUC prevention ready gate (property bool ready).
 * 5. Single-flight process execution with request coalescing.
 */
Singleton {
    id: root

    // =========================================================================
    // Public Reactive Properties & FOUC Gate
    // =========================================================================
    property bool ready: false
    property bool isDark: true
    property string mode: "dark"
    property string wallpaperPath: ""
    property string activeTheme: "default"
    readonly property bool isLiquidGlass: root.activeTheme === "liquid-glass"

    // ── Apple Liquid Glass optical tokens ───────────────────────────────────
    readonly property color glassFill: root.isDark
        ? Qt.rgba(0.08, 0.11, 0.17, 0.34)
        : Qt.rgba(0.95, 0.98, 1.0, 0.44)
    readonly property color glassFillDeep: root.isDark
        ? Qt.rgba(0.06, 0.09, 0.15, 0.44)
        : Qt.rgba(0.93, 0.96, 1.0, 0.56)
    readonly property color glassCardFill: root.isDark
        ? Qt.rgba(1, 1, 1, 0.10)
        : Qt.rgba(1, 1, 1, 0.48)
    readonly property color glassCardHover: root.isDark
        ? Qt.rgba(1, 1, 1, 0.18)
        : Qt.rgba(1, 1, 1, 0.66)
    readonly property color glassPillFill: root.isDark
        ? Qt.rgba(1, 1, 1, 0.14)
        : Qt.rgba(1, 1, 1, 0.58)
    readonly property color glassRim: root.isDark
        ? Qt.rgba(1, 1, 1, 0.32)
        : Qt.rgba(1, 1, 1, 0.82)
    readonly property color glassRimSoft: root.isDark
        ? Qt.rgba(1, 1, 1, 0.18)
        : Qt.rgba(1, 1, 1, 0.55)
    readonly property color glassHighlightTop: root.isDark
        ? Qt.rgba(1, 1, 1, 0.38)
        : Qt.rgba(1, 1, 1, 0.90)

    // ── Palette seed ────────────────────────────────────────────────────────
    // The whole Material palette is derived from one seed, so the bar, the
    // panels and the popups are guaranteed to be the same material family
    // instead of each carrying its own hand-picked colour.
    property string accentSource: "wallpaper"   // "wallpaper" | "custom"
    property color  accentColor: "#7CD9A2"
    property string colorScheme: "dark"         // "dark" | "light"
    /// What is on the desktop. The shell does not paint it -- this machine's
    /// wallpaper daemon does -- but the palette is derived from it, so the
    /// path still has to be known here.
    property string desktopWallpaper: ""

    /// Держать бар и док на одном экране, а не по копии на каждый.
    ///
    /// По умолчанию оболочка раскладывает их по всем мониторам — так принято у
    /// панелей задач. Но при ноутбуке с внешним экраном это читается как
    /// задвоение, а не как две панели.
    property bool surfacesOnFocusedMonitor: false

    /// Экраны, на которых живут бар и док.
    ///
    /// Слежение идёт за фокусом, а не за «первым» монитором: панель нужна там,
    /// где сейчас работают. Если про фокус ничего не известно, остаётся первый
    /// экран — но не пустой список, иначе бар исчез бы совсем.
    readonly property var surfaceScreens: {
        if (!root.surfacesOnFocusedMonitor)
            return Quickshell.screens;
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            const want = String(Hyprland.focusedMonitor.name);
            for (let i = 0; i < Quickshell.screens.length; ++i) {
                if (String(Quickshell.screens[i].name) === want)
                    return [Quickshell.screens[i]];
            }
        }
        return Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [];
    }
    property string _paletteSeed: ""
    property int generationCount: 0
    property string lastError: ""
    property var colors: ({})
    property string overviewLayoutMode: "windows" // "windows" | "isometric"
    property string quickSwitcherStyle: "strip" // "strip" | "macos" | "coverflow" | "bento"
    property int barCustomHeight: 28
    property string barPosition: "top"
    property string barStyle: "quasar" // "aurora" | "quasar" | "mango"

    /// Форма бара: как он сидит на экране.
    ///
    ///   edge   — вплотную к краю, без скруглений, во всю ширину;
    ///   island — отступ от всех краёв, скруглённые углы, до краёв не достаёт;
    ///   groups — отдельные плитки под левой, центральной и правой группами,
    ///            между ними видны обои.
    ///
    /// Отдельно от barStyle нарочно. Тот читается из настроек с тремя
    /// значениями и не применяется нигде: я проверил поиском по всей
    /// оболочке, кроме собственного чтения его никто не трогает.
    property string barShape: "edge"
    /// Отступ острова от краёв экрана и зазор между группами.
    property int barIslandGap: 8
    /// Скругление острова. Ноль означает «по толщине», то есть полностью
    /// круглые торцы — так остров читается как пилюля, а не как плашка.
    property int barIslandRadius: 0
    property string barAutohide: "none" // "none" | "dodge" | "always"
    property real barOpacity: 1.0
    property string barColorMode: "default"
    property string barCustomColor: "#0a130c"
    property color barBgColor: "#0a130c"
    property color barBorderColor: "#5b7754"
    property string barWidgetColorMode: "default"
    property string barWidgetCustomColor: "#8da877"
    property color barWidgetColor: "#8da877"
    property color barWidgetBorderColor: "#a9c991"
    property color barWidgetHoverColor: "#a8cb92"
    property color barWidgetActiveColor: "#a4c48c"

    property bool barWidgetFrames: true
    property int barWidgetRadius: 4
    property bool barDockRoundIcons: false
    property string barTextColorMode: "auto"
    property string barCustomTextColor: "#ffffff"
    property var barAppIconCache: ({})
    /**
     * Icon for a dock entry, curated paths first.
     *
     * Shared by the bar and the floating dock: the curated branch exists
     * because the generic lookup returns magenta placeholder squares for a
     * handful of apps, and one copy of that list is enough.
     */
    function taskbarIcon(appId, appClass) {
        const rawClass = String(appClass || "");
        const rawId = String(appId || "");
        const norm = (rawClass + " " + rawId).toLowerCase();

        // 1. Curated direct file paths first to guarantee 100% reliable crisp icons and prevent magenta checkerboards
        if (norm.indexOf("claude") !== -1 || norm.indexOf("anthropic") !== -1) {
            return "file:///usr/share/icons/hicolor/256x256/apps/claude-desktop.png";
        }
        if (norm.indexOf("antigravity") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/antigravity.svg";
        }
        if (norm.indexOf("chatgpt") !== -1 || norm.indexOf("openai") !== -1) {
            return "file:///usr/share/pixmaps/chatgpt.png";
        }
        if (norm.indexOf("sober") !== -1 || norm.indexOf("roblox") !== -1 || norm.indexOf("vinegarhq") !== -1) {
            return "file:///usr/share/icons/breeze-plus/apps/48/org.vinegarhq.Sober.svg";
        }
        if (norm.indexOf("settings") !== -1 || norm.indexOf("control") !== -1 || norm.indexOf("quasar") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/preferences-system.svg";
        }
        if (norm.indexOf("telegram") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/telegram.svg";
        }
        if (norm.indexOf("kitty") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/kitty.svg";
        }
        if (norm.indexOf("zen") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/zen-browser.svg";
        }
        if (norm.indexOf("dolphin") !== -1 || norm.indexOf("nautilus") !== -1 || norm.indexOf("file") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/system-file-manager.svg";
        }
        if (norm.indexOf("discord") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/discord.svg";
        }
        if (norm.indexOf("spotify") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/spotify-client.svg";
        }
        if (norm.indexOf("chrome") !== -1 || norm.indexOf("chromium") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/google-chrome.svg";
        }
        if (norm.indexOf("code") !== -1 || norm.indexOf("codium") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/vscodium.svg";
        }
        if (norm.indexOf("pavucontrol") !== -1 || norm.indexOf("volume") !== -1) {
            return "file:///usr/share/icons/Papirus/32x32/apps/multimedia-volume-control.svg";
        }

        // 2. Check dynamic system icon cache from AppearanceService (480+ apps)
        let dynamicIcon = root.getAppIcon(appId, appClass);
        if (dynamicIcon && dynamicIcon !== "") return dynamicIcon;

        // 3. Clean names before trying Quickshell icon lookup
        let candidateNames = [];
        let cleanId = rawId.replace(/\.desktop$/, "").replace(/_[a-f0-9]{16,}/g, "");
        let cleanCls = rawClass.replace(/_[a-f0-9]{16,}/g, "");
        if (cleanId) candidateNames.push(cleanId);
        if (cleanCls && cleanCls !== cleanId) candidateNames.push(cleanCls);
        if (cleanId.indexOf(".") !== -1) {
            let p1 = cleanId.split(".");
            let last1 = p1[p1.length - 1];
            if (last1 && last1.length > 2) candidateNames.push(last1);
        }
        if (cleanCls.indexOf(".") !== -1) {
            let p2 = cleanCls.split(".");
            let last2 = p2[p2.length - 1];
            if (last2 && last2.length > 2) candidateNames.push(last2);
        }

        for (let i = 0; i < candidateNames.length; i++) {
            let name = candidateNames[i];
            if (!name) continue;
            try {
                let p = Quickshell.iconPath(name, "");
                if (p && p !== "" && p.indexOf("application-x-executable") === -1) return p;
                let pl = Quickshell.iconPath(name.toLowerCase(), "");
                if (pl && pl !== "" && pl.indexOf("application-x-executable") === -1) return pl;
            } catch (e) {}
        }

        return "";
                    }

    function getAppIcon(appId, appClass) {
        let k1 = String(appClass || "").trim().toLowerCase();
        let k2 = String(appId || "").trim().toLowerCase();
        if (k1 && root.barAppIconCache[k1]) return root.barAppIconCache[k1];
        if (k2 && root.barAppIconCache[k2]) return root.barAppIconCache[k2];

        let k1_clean = k1.replace(/\.desktop$/, "");
        let k2_clean = k2.replace(/\.desktop$/, "");
        if (k1_clean && root.barAppIconCache[k1_clean]) return root.barAppIconCache[k1_clean];
        if (k2_clean && root.barAppIconCache[k2_clean]) return root.barAppIconCache[k2_clean];

        // Also check simplified names (e.g. "com.anthropic.claude" -> "claude", "com.discordapp.discord" -> "discord")
        let parts1 = k1_clean.split(".");
        let lastPart1 = parts1[parts1.length - 1];
        if (lastPart1 && lastPart1.length > 2 && root.barAppIconCache[lastPart1]) return root.barAppIconCache[lastPart1];

        let parts2 = k2_clean.split(".");
        let lastPart2 = parts2[parts2.length - 1];
        if (lastPart2 && lastPart2.length > 2 && root.barAppIconCache[lastPart2]) return root.barAppIconCache[lastPart2];

        // Fuzzy match: only consider meaningful keys (>= 3 chars)
        let target = (k1_clean || k2_clean);
        if (target && target.length >= 3) {
            let keys = Object.keys(root.barAppIconCache);
            for (let i = 0; i < keys.length; i++) {
                let key = keys[i];
                if (key.length >= 3 && (target.indexOf(key) !== -1 || (target.length >= 4 && key.indexOf(target) !== -1))) {
                    return root.barAppIconCache[key];
                }
            }
        }
        return "";
    }

    readonly property color barWidgetTextColor: {
        if (root.barTextColorMode === "custom" && root.barCustomTextColor) {
            return root.barCustomTextColor;
        }
        if (root.barTextColorMode === "accent") {
            return root.colPrimary;
        }
        if (root.barTextColorMode === "default") {
            return root.barWidgetFrames ? "#101811" : "#e1e3df";
        }
        if (!root.barWidgetFrames) {
            let bg = root.barBgColor;
            let c = Qt.color(bg);
            let lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
            return lum > 0.5 ? "#101811" : "#f5f5f5";
        }
        let r = barWidgetColor.r, g = barWidgetColor.g, b = barWidgetColor.b;
        let lum = 0.299 * r + 0.587 * g + 0.114 * b;
        return lum > 0.45 ? "#101811" : "#f5f5f5";
    }

    // randomPalette / randomWidgetColorMap removed: a hue per widget cannot
    // survive a merged surface, and colour now carries state instead of identity.

    // ── Island material ────────────────────────────────────────────────────
    //
    // Every island shares one surface. Colour here means state, not identity:
    // a hue per widget makes each one shout equally loudly, which reads as
    // noise, and it makes a merged silhouette impossible to paint — a fillet
    // between two differently coloured capsules has no honest colour. The
    // accent is reserved for what is actually active.
    //
    // The widgetKey argument is kept so the hundred call sites stay untouched;
    // it no longer selects a colour.
    readonly property color barIslandColour: {
        if (root.isLiquidGlass)
            return root.glassPillFill;
        if (root.shellFollowsPalette && root.colorizeShell)
            return root.colSurfaceContainerHigh;
        if (root.barWidgetColorMode === "accent")
            return root.colPrimaryContainer;
        if (root.barWidgetColorMode === "custom" && root.barWidgetCustomColor)
            return root.barWidgetCustomColor;
        // Raised a step off the bar's own surface, so islands read as the same
        // material lifted rather than as separate objects.
        return Qt.lighter(root.barBgColor, 1.45);
    }

    readonly property color barIslandForeground: {
        if (root.isLiquidGlass)
            return root.isDark ? "#F5F9FF" : "#0D1520";
        if (root.shellFollowsPalette && root.colorizeShell)
            return root.colOnSurface;
        if (root.barTextColorMode === "custom" && root.barCustomTextColor)
            return root.barCustomTextColor;
        if (root.barTextColorMode === "accent")
            return root.colPrimary;
        const base = root.barWidgetFrames ? root.barIslandColour : root.barBgColor;
        const c = Qt.color(base);
        const lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
        return lum > 0.5 ? "#101811" : "#f5f5f5";
    }

    function _getRawWidgetColor(widgetKey, fallbackColor) {
        return root.barIslandColour;
    }

    function getWidgetColor(widgetKey, fallbackColor) {
        return root.barWidgetFrames ? root.barIslandColour : "transparent";
    }

    function getWidgetBorderColor(widgetKey, fallbackColor) {
        if (root.isLiquidGlass)
            return root.glassRimSoft;
        // One hairline for the whole bar, so a run of adjacent islands reads as
        // one edge instead of a fence of outlines.
        return root.barWidgetFrames ? Qt.lighter(root.barIslandColour, 1.18) : "transparent";
    }

    function getWidgetHoverColor(widgetKey, fallbackColor) {
        if (root.isLiquidGlass)
            return root.glassCardHover;
        return root.barWidgetFrames ? Qt.lighter(root.barIslandColour, 1.16)
                                    : Qt.rgba(1, 1, 1, 0.12);
    }

    /// Active state is the one thing that earns the accent.
    function getWidgetActiveColor(widgetKey, fallbackColor) {
        return root.barWidgetFrames ? root.colPrimaryContainer : Qt.rgba(1, 1, 1, 0.22);
    }

    function getWidgetTextColor(widgetKey, fallbackColor) {
        return root.barIslandForeground;
    }

    property var barModules: ["workspaces", "menus", "windowTitle", "media", "telemetry", "pinnedApps", "launcher"]
    property var barPinnedApps: ["kitty", "zen-browser", "dolphin", "telegram-desktop"]
    property int workspacesCount: 5
    property var telemetryModules: ["cpu", "temp", "ram", "swap", "volume", "network", "brightness", "battery", "clock"]
    property bool showDividers: true
    property bool showWindowContent: true
    property int barWindowTitleWidth: 280
    property bool barShowTaskView: true

    // ---- floating dock ---------------------------------------------------
    // A separate surface from the bar's strip: same model, bigger icons, its
    // own switch so it can be turned off without disturbing the bar.
    property bool dockEnabled: false
    property int dockIconSize: 34
    // Same three modes as the bar: always on, out of the way while a window
    // occupies the workspace, or always tucked to the edge.
    property string dockAutohide: "none"   // "none" | "dodge" | "always"

    /// Which quick toggles the control centre shows, in order. Wi-Fi and
    /// Bluetooth are not listed here: they are always present, because a panel
    /// that can hide the radios is a panel you cannot fix the radios from.
    ///
    /// Three by default, which with the two fixed ones and Customize fills the
    /// grid exactly: six tiles, three rows, no orphan sitting alone on a
    /// fourth. Keep awake moved into the list -- it is a thing you turn on for
    /// an evening, not something worth a permanent square.
    property var quickTiles: ["performance", "dnd", "nightlight"]

    readonly property var mandatoryTiles: ["wifi", "bluetooth"]

    function isTileOn(id: string): bool {
        if (root.mandatoryTiles.indexOf(id) !== -1)
            return true;
        const list = root.quickTiles || [];
        return list.indexOf(id) !== -1;
    }

    function setQuickTiles(list: var): void {
        const clean = [];
        for (let i = 0; i < list.length; i++) {
            const id = String(list[i]);
            if (root.mandatoryTiles.indexOf(id) === -1 && clean.indexOf(id) === -1)
                clean.push(id);
        }
        root.quickTiles = clean;

        const json = JSON.stringify(clean);
        syncQuickTilesProc.command = [
            "python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); "
            + "data = json.load(open(p)) if os.path.exists(p) else {}; "
            + "data.setdefault('appearance', {}).setdefault('quickPanel', {})['tiles'] = " + json + "; "
            + "open(p, 'w').write(json.dumps(data, indent=2))"
        ];
        syncQuickTilesProc.running = true;
    }

    Process { id: syncQuickTilesProc }

    // Plate behind the dock icons. "system" tracks the shell palette, "custom"
    // uses dockBackgroundColor, "none" drops the plate entirely.
    property string dockBackgroundMode: "system"   // "system" | "custom" | "none"
    property color dockBackgroundColor: root.colSurfaceContainer
    property real dockBackgroundOpacity: 0.92
    property bool barShowRunningApps: true
    property bool barShowPinnedApps: true
    property string barBackgroundMode: "glass"
    property bool barBorder: true

    function isModuleEnabled(modName: string): bool {
        if (root.barModules === undefined || root.barModules === null) return true;
        return root.barModules.indexOf(modName) !== -1;
    }

    function isTelemetryEnabled(modName: string): bool {
        if (root.telemetryModules === undefined || root.telemetryModules === null) return true;
        return root.telemetryModules.indexOf(modName) !== -1;
    }

    /// The flat-grid and ribbon layouts were replaced by one Windows-style
    /// switcher. A state file or a settings.json written before that still
    /// names them, so every path that reads a mode comes through here.
    function normalizeOverviewMode(modeVal: string): string {
        if (modeVal === "isometric") return "isometric";
        if (modeVal === "gnome") return "gnome";
        return "windows";
    }

    function setOverviewLayoutMode(modeVal: string): void {
        root.overviewLayoutMode = root.normalizeOverviewMode(modeVal);
        modeVal = root.overviewLayoutMode;
        syncSwitcherStyleProc.command = [
            "python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/QuickSwitcher/state.json'); os.makedirs(os.path.dirname(p), exist_ok=True); data = json.load(open(p)) if os.path.exists(p) else {}; data['overviewLayoutMode'] = '" + modeVal + "'; open(p, 'w').write(json.dumps(data, indent=2))"
        ];
        syncSwitcherStyleProc.running = true;
    }

    function setQuickSwitcherStyle(styleVal: string): void {
        root.quickSwitcherStyle = styleVal;
        syncSwitcherStyleProc.command = [
            "python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/QuickSwitcher/state.json'); os.makedirs(os.path.dirname(p), exist_ok=True); data = json.load(open(p)) if os.path.exists(p) else {}; data['switcherStyle'] = '" + styleVal + "'; open(p, 'w').write(json.dumps(data, indent=2))"
        ];
        syncSwitcherStyleProc.running = true;
    }

    Process {
        id: syncSwitcherStyleProc
    }

    Process {
        id: syncPinnedAppsProc
    }

    function normalizeAppKey(s) {
        if (!s) return "";
        let str = String(s);
        str = str.replace(/([a-z])([A-Z])/g, "$1 $2");
        str = str.toLowerCase();
        str = str.replace(/\.desktop$/, "");
        str = str.replace(/_[0-9a-f]{8,}$/, "");
        str = str.replace(/^(org|com|io|net|app)\./, "");
        str = str.replace(/[._\-]/g, " ");
        return str.replace(/\s+/g, " ").trim();
    }

    function matchApp(idA, idB) {
        if (!idA || !idB) return false;
        let sA = String(idA).trim();
        let sB = String(idB).trim();
        if (sA.toLowerCase() === sB.toLowerCase()) return true;

        let nA = normalizeAppKey(sA);
        let nB = normalizeAppKey(sB);
        if (!nA || !nB) return false;
        if (nA === nB) return true;
        if (nA.indexOf(nB) !== -1 || nB.indexOf(nA) !== -1) return true;

        let toksA = nA.split(" ").filter(t => t.length > 0);
        let toksB = nB.split(" ").filter(t => t.length > 0);
        let generic = { "desktop": true, "app": true, "browser": true, "client": true, "bin": true, "ui": true, "center": true, "settings": true };
        let sigA = toksA.filter(t => !generic[t]);
        let sigB = toksB.filter(t => !generic[t]);

        if (sigA.length > 0 && sigB.length > 0) {
            for (let i = 0; i < sigA.length; i++) {
                if (sigB.indexOf(sigA[i]) !== -1) return true;
            }
        }
        return false;
    }

    function canonicalAppId(id) {
        if (!id) return "";
        let norm = normalizeAppKey(id);
        if (norm.indexOf("telegram") !== -1) return "telegram-desktop";
        if (norm.indexOf("quasar") !== -1 || norm.indexOf("settings") !== -1 || norm.indexOf("control") !== -1) return "quasar-control-center";
        if (norm.indexOf("nautilus") !== -1) return "org.gnome.Nautilus";
        if (norm.indexOf("dolphin") !== -1) return "dolphin";
        if (norm.indexOf("claude") !== -1 || norm.indexOf("anthropic") !== -1) return "com.anthropic.Claude";
        if (norm.indexOf("zen") !== -1) return "zen-browser";
        if (norm.indexOf("kitty") !== -1) return "kitty";
        if (norm.indexOf("antigravity") !== -1) return "antigravity";
        return String(id).trim();
    }

    function pinApp(appId) {
        if (!appId) return;
        let canon = canonicalAppId(appId);
        let list = (root.barPinnedApps || []).slice();
        for (let i = 0; i < list.length; i++) {
            if (matchApp(list[i], canon)) return;
        }
        list.push(canon);
        root.barPinnedApps = list;
        updatePinnedAppsSetting(list);
    }

    function unpinApp(appId) {
        if (!appId) return;
        let list = (root.barPinnedApps || []).slice();
        let updated = list.filter(item => !matchApp(item, appId));
        if (updated.length !== list.length) {
            root.barPinnedApps = updated;
            updatePinnedAppsSetting(updated);
        }
    }

    /**
     * The dock model: pinned apps first, then anything else that is running.
     *
     * It lives here rather than in the bar because two surfaces need it now --
     * the bar's own strip and the floating dock -- and a second copy of this
     * merge would drift from the first the day one of them is fixed.
     */
    function buildTaskbarItems(clientList, activeAddress, showPinned, showRunning) {
        if (!showPinned && !showRunning) return [];
        const clients = clientList || [];

        let items = [];
        let claimedAddresses = {};
        const rawPinnedList = root.barPinnedApps || [];
        

        // 1. Deduplicate pinned list on the fly so dirty configs never spawn duplicate icons
        let pinnedList = [];
        for (let p = 0; p < rawPinnedList.length; p++) {
            let candidate = rawPinnedList[p];
            let exists = false;
            for (let q = 0; q < pinnedList.length; q++) {
                if (root.matchApp(pinnedList[q], candidate)) {
                    exists = true;
                    break;
                }
            }
            if (!exists) {
                pinnedList.push(candidate);
            }
        }

        if (showPinned) {
            for (let i = 0; i < pinnedList.length; i++) {
                let pinId = pinnedList[i];
                let matchedClients = [];
                for (let j = 0; j < clients.length; j++) {
                    let c = clients[j];
                    let cCls = String(c.class || "");
                    let cInit = String(c.initialClass || "");
                    if (root.matchApp(pinId, cCls) || root.matchApp(pinId, cInit)) {
                        matchedClients.push(c);
                        claimedAddresses[c.address] = true;
                    }
                }
                let activeClient = null;
                for (let k = 0; k < matchedClients.length; k++) {
                    if (matchedClients[k].address === activeAddress) {
                        activeClient = matchedClients[k];
                        break;
                    }
                }
                let primaryClient = activeClient || (matchedClients.length > 0 ? matchedClients[0] : null);
                let wsId = (primaryClient && primaryClient.workspace) ? primaryClient.workspace.id : 0;
                items.push({
                    appId: pinId,
                    name: pinId,
                    isPinned: true,
                    isRunning: (matchedClients.length > 0),
                    address: primaryClient ? primaryClient.address : "",
                    allAddresses: matchedClients.map(c => c.address),
                    workspaceId: wsId,
                    clientClass: primaryClient ? primaryClient.class : pinId,
                    title: primaryClient ? primaryClient.title : pinId
                });
            }
        }

        if (showRunning) {
            let runningMap = {};
            let order = [];
            for (let j = 0; j < clients.length; j++) {
                let c = clients[j];
                if (claimedAddresses[c.address]) continue;
                let cls = String(c.class || c.initialClass || "app");
                let canon = root.canonicalAppId(cls);
                let canonKey = canon.toLowerCase();
                if (!runningMap[canonKey]) {
                    runningMap[canonKey] = {
                        appId: canon,
                        name: cls,
                        isPinned: false,
                        isRunning: true,
                        address: c.address,
                        allAddresses: [c.address],
                        workspaceId: (c.workspace ? c.workspace.id : 0),
                        clientClass: c.class,
                        title: c.title || c.class
                    };
                    order.push(canonKey);
                } else {
                    runningMap[canonKey].allAddresses.push(c.address);
                    if (c.address === activeAddress) {
                        runningMap[canonKey].address = c.address;
                        runningMap[canonKey].workspaceId = (c.workspace ? c.workspace.id : 0);
                        runningMap[canonKey].title = c.title || c.class;
                    }
                }
            }
            for (let m = 0; m < order.length; m++) {
                items.push(runningMap[order[m]]);
            }
        }
        return items;
    }

    function togglePinApp(appId) {
        if (!appId) return;
        let isPinned = false;
        let list = (root.barPinnedApps || []).slice();
        for (let i = 0; i < list.length; i++) {
            if (matchApp(list[i], appId)) {
                isPinned = true;
                break;
            }
        }
        if (isPinned) {
            unpinApp(appId);
        } else {
            pinApp(appId);
        }
    }

    function updatePinnedAppsSetting(list) {
        let dedup = [];
        for (let i = 0; i < list.length; i++) {
            let canon = canonicalAppId(list[i]);
            let exists = false;
            for (let j = 0; j < dedup.length; j++) {
                if (matchApp(dedup[j], canon)) { exists = true; break; }
            }
            if (!exists) dedup.push(canon);
        }
        let jsonStr = JSON.stringify(dedup);
        syncPinnedAppsProc.command = [
            "python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); data = json.load(open(p)) if os.path.exists(p) else {}; data.setdefault('appearance', {}).setdefault('sidebar', {})['pinnedApps'] = " + jsonStr + "; open(p, 'w').write(json.dumps(data, indent=2))"
        ];
        syncPinnedAppsProc.running = true;
    }

    function launchApp(appId, clientClass) {
        let idStr = String(appId || clientClass || "").trim();
        let norm = normalizeAppKey(idStr);

        if (norm.indexOf("quasar") !== -1 || norm.indexOf("settings") !== -1 || norm.indexOf("control") !== -1) {
            if (typeof GlobalService !== "undefined" && GlobalService.openSettingsHub) {
                GlobalService.openSettingsHub();
                return;
            }
        }

        let safeTarget = idStr.replace(/['"\\$`]/g, "");
        let script = [
            "export PATH=\"$HOME/.local/bin:$HOME/.bin:/usr/local/bin:/usr/bin:$PATH\"",
            "APP=\"" + safeTarget + "\"",
            "if gtk-launch \"$APP\" >/dev/null 2>&1; then exit 0; fi",
            "if gtk-launch \"$APP.desktop\" >/dev/null 2>&1; then exit 0; fi",
            "for d in \"$HOME/.local/share/applications\" /usr/share/applications /var/lib/flatpak/exports/share/applications; do",
            "  if [ -d \"$d\" ]; then",
            "    match=$(find \"$d\" -maxdepth 1 -iname \"*$APP*.desktop\" 2>/dev/null | head -n 1)",
            "    if [ -n \"$match\" ]; then",
            "      base=$(basename \"$match\" .desktop)",
            "      if gtk-launch \"$base\" >/dev/null 2>&1; then exit 0; fi",
            "    fi",
            "  fi",
            "done",
            "if command -v \"$APP\" >/dev/null 2>&1; then nohup \"$APP\" >/dev/null 2>&1 & exit 0; fi",
            "case \"$APP\" in",
            "  *telegram*) nohup telegram-desktop >/dev/null 2>&1 & exit 0 ;;",
            "  *nautilus*|*file*) nohup nautilus >/dev/null 2>&1 & exit 0 ;;",
            "  *dolphin*) nohup dolphin >/dev/null 2>&1 & exit 0 ;;",
            "  *claude*) nohup claude-desktop >/dev/null 2>&1 & exit 0 ;;",
            "  *zen*) nohup zen-browser >/dev/null 2>&1 & exit 0 ;;",
            "  *kitty*|*term*) nohup kitty >/dev/null 2>&1 & exit 0 ;;",
            "esac"
        ].join("\n");

        Quickshell.execDetached(["bash", "-c", script]);
    }

    function activateWindow(clientAddr, workspaceId) {
        if (!clientAddr) return;
        let ws = Number(workspaceId) || 0;
        if (ws > 0) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + ws + " })");
        }
        Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + clientAddr + "\" })");
    }

    // =========================================================================
    // Material Design 3 Color Properties (Dual naming: standard and 'col' prefix for backwards compatibility)
    // =========================================================================
    function computeOnColor(c: color): color {
        let lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return lum > 0.55 ? "#121316" : "#FFFFFF";
    }

    property color colPrimary: "#7CD9A2"
    property color primary: colPrimary
    property color colOnPrimary: computeOnColor(colPrimary)
    property color onPrimary: colOnPrimary
    onColPrimaryChanged: {
        root.primary = root.colPrimary;
        root.colOnPrimary = root.computeOnColor(root.colPrimary);
        root.onPrimary = root.colOnPrimary;
    }
    property color colPrimaryContainer: "#00522F"
    property color primaryContainer: colPrimaryContainer
    property color colOnPrimaryContainer: "#C4EAD4"
    property color onPrimaryContainer: colOnPrimaryContainer
    property color colSecondary: "#B4BEB8"
    property color secondary: colSecondary
    property color colOnSecondary: "#1F2B24"
    property color onSecondary: colOnSecondary
    property color colSecondaryContainer: "#35433B"
    property color secondaryContainer: colSecondaryContainer
    property color colOnSecondaryContainer: "#D0DDD4"
    property color onSecondaryContainer: colOnSecondaryContainer
    property color colTertiary: "#81C784"
    property color tertiary: colTertiary
    property color colOnTertiary: "#003314"
    property color onTertiary: colOnTertiary
    property color colTertiaryContainer: "#1B5E20"
    property color tertiaryContainer: colTertiaryContainer
    property color colOnTertiaryContainer: "#A5D6A7"
    property color onTertiaryContainer: colOnTertiaryContainer
    property color colError: "#FFB4AB"
    property color error: colError
    property color colOnError: "#690005"
    property color onError: colOnError
    property color colErrorContainer: "#93000A"
    property color errorContainer: colErrorContainer
    property color colOnErrorContainer: "#FFDAD6"
    property color onErrorContainer: colOnErrorContainer
    property color colBackground: "#0E1210"
    property color background: colBackground
    property color colOnBackground: "#E1E3DF"
    property color onBackground: colOnBackground
    property color colSurface: "#0E1210"
    property color surface: colSurface
    property color colOnSurface: "#FFFFFF"
    property color onSurface: colOnSurface
    property color colHover: Qt.alpha(colOnSurface, 0.08)
    property color hover: colHover
    property color colHoverStrong: Qt.alpha(colOnSurface, 0.14)
    property color hoverStrong: colHoverStrong
    property color colSurfaceVariant: "#3F4943"
    property color surfaceVariant: colSurfaceVariant
    property color colOnSurfaceVariant: "#BFC9C2"
    property color onSurfaceVariant: colOnSurfaceVariant
    property color colSurfaceContainerLowest: "#090D0B"
    property color surfaceContainerLowest: colSurfaceContainerLowest
    property color colSurfaceContainerLow: "#131715"
    property color surfaceContainerLow: colSurfaceContainerLow
    property color colSurfaceContainer: "#171C1A"
    property color surfaceContainer: colSurfaceContainer
    property color colSurfaceContainerHigh: "#222725"
    property color surfaceContainerHigh: colSurfaceContainerHigh
    property color colSurfaceContainerHighest: "#2C322F"
    property color surfaceContainerHighest: colSurfaceContainerHighest
    property color colSurfaceDim: "#0E1210"
    property color surfaceDim: colSurfaceDim
    property color colSurfaceBright: "#3b383e"
    property color surfaceBright: colSurfaceBright
    property color colOutline: "#938f99"
    property color outline: colOutline
    property color colOutlineVariant: "#49454f"
    property color outlineVariant: colOutlineVariant
    property color colShadow: "#000000"
    property color shadow: colShadow
    property color colScrim: "#000000"
    property color scrim: colScrim
    property color colInverseSurface: "#e6e0e9"
    property color inverseSurface: colInverseSurface
    property color colInverseOnSurface: "#322f35"
    property color inverseOnSurface: colInverseOnSurface
    property color colInversePrimary: "#6750a4"
    property color inversePrimary: colInversePrimary

    // Language is set in the interface face, data in the monospace one, so a
    // clock and a window title never disagree about how a digit is shaped.
    // Both come from settings; the constants are only what to fall back on.
    property string fontFamily: "Inter"
    property string fontFamilyMono: "Iosevka Nerd Font, monospace"
    readonly property string iconFontFamily: "Material Symbols Rounded"

    readonly property QtObject rounding: QtObject {
        readonly property int small: 6
        readonly property int normal: 10
        readonly property int medium: 10
        readonly property int large: 14
        readonly property int full: 9999
    }

    readonly property QtObject fontSize: QtObject {
        readonly property int tiny: 9
        readonly property int smaller: 10
        readonly property int small: 11
        readonly property int normal: 13
        readonly property int medium: 14
        readonly property int large: 16
        readonly property int huge: 22
        readonly property int title: 20
    }

    readonly property QtObject spacing: QtObject {
        readonly property int tight: 4
        readonly property int normal: 8
        readonly property int relaxed: 12
        readonly property int loose: 12
        readonly property int spacious: 16
        readonly property int section: 16
    }

    // Single source of truth for weights
    readonly property QtObject fontWeight: QtObject {
        readonly property int item: Font.Normal
        readonly property int itemStrong: Font.Medium
        readonly property int sectionTitle: Font.DemiBold
        readonly property int cardTitle: Font.Bold
    }

    // Bar metrics
    readonly property QtObject bar: QtObject {
        readonly property int height: 26
        readonly property int hPadding: 8
        readonly property int itemHeight: 22
        readonly property int gap: 4
    }

    // Popup metrics
    readonly property QtObject popup: QtObject {
        readonly property int radius: 14
        readonly property int padding: 8
        readonly property int paddingWide: 12
        // Distance from the bar's face to a floating popup. 12 read as a
        // detached card hovering near the bar rather than something the bar
        // put there.
        readonly property int gap: 6
        readonly property int shadowMargin: 0
        readonly property int menuWidth: 260
        readonly property int statusWidth: 268
        // Тридцать точек на строку — это меню, в котором пять пунктов
        // занимают полтораста, а читается это как разогнанный список. Двадцать
        // шесть при тексте в тринадцать оставляют строке воздух и убирают
        // пустоту.
        readonly property int itemHeight: 26
        readonly property int itemRadius: 8
        readonly property int badgeHeight: 16
    }

    /// Honours the "reduce motion" accessibility setting: durations collapse to
    /// nothing rather than each animation being switched off by hand.
    property bool reduceMotion: false

    /// Master switch for palette-driven surfaces. On, the bar and its islands
    /// are re-derived every time the palette changes -- which is what makes the
    /// shell follow the wallpaper. Off, the colours picked by hand on the
    /// taskbar pages stand, and nothing moves when the background does.
    property bool colorizeShell: true

    // ── Where the palette goes ──────────────────────────────────────────────
    //
    // One seed makes one palette; these decide who wears it. The master is the
    // honest off switch: with it off nothing is regenerated at all, so every
    // colour on the machine stays the one it was last given.
    property bool themeSyncEnabled: true
    property bool themeSyncShell: true
    property bool themeSyncQuasar: true
    property bool themeSyncDesktopApps: true

    /// A target follows only while the master is on.
    readonly property bool shellFollowsPalette: root.themeSyncEnabled && root.themeSyncShell

    /// True once the palette came from a wallpaper or a chosen colour rather
    /// than from the built-in fallback. Anything that writes the palette out to
    /// another application must wait for this: the fallback is applied at every
    /// start, and syncing it would overwrite whatever the user had set with a
    /// default they never picked.
    property bool paletteIsDerived: false

    // ── Motion ──────────────────────────────────────────────────────────────
    //
    // Durations and curves in one place so the whole shell moves as one thing.
    // The curves are the Material 3 emphasized set: they leave fast and settle
    // slowly, which reads as weight rather than as a timer running out. Cubic
    // easing, which most of this shell used, is symmetric and reads as
    // mechanical next to it.
    readonly property QtObject anim: QtObject {
        readonly property int fast: root.reduceMotion ? 0 : 110
        readonly property int normal: root.reduceMotion ? 0 : 150
        readonly property int slow: root.reduceMotion ? 0 : 220
        /// For something entering or leaving the screen, not merely changing.
        readonly property int emphasized: root.reduceMotion ? 0 : 320

        /// Standard: everything that stays on screen and just moves.
        readonly property list<real> standardCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
        /// Emphasized: arrivals and departures.
        readonly property list<real> emphasizedCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
        /// Emphasized accelerate: things leaving, which should not linger.
        readonly property list<real> exitCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]
        /// A single overshoot at the end, for something that pops into place.
        readonly property list<real> springCurve: [0.34, 1.4, 0.64, 1.0, 1.0, 1.0]
    }

    // Elevation & Texture Opacity
    readonly property real shadowOpacity: 0.85
    readonly property real dotOpacityCard: 0.03
    readonly property real dotOpacityBar: 0.02



    // =========================================================================
    // Public Signals
    // =========================================================================
    signal paletteChanged()
    signal themeChanged(string mode)

    // =========================================================================
    // Internal Process / State Tracking
    // =========================================================================
    property bool _isBusy: false
    property var _pendingRequest: null
    property string _targetMode: "dark"

    // =========================================================================
    // Default Dark Palette Dictionary (Standard M3 Fallback - Quasar Emerald)
    // =========================================================================
    function _getDefaultDarkPalette() {
        return {
            "primary": "#7CD9A2",
            "on_primary": "#00391F",
            "primary_container": "#00522F",
            "on_primary_container": "#C4EAD4",
            "secondary": "#B4BEB8",
            "on_secondary": "#1F2B24",
            "secondary_container": "#35433B",
            "on_secondary_container": "#D0DDD4",
            "tertiary": "#81C784",
            "on_tertiary": "#003314",
            "tertiary_container": "#1B5E20",
            "on_tertiary_container": "#A5D6A7",
            "error": "#FFB4AB",
            "on_error": "#690005",
            "error_container": "#93000A",
            "on_error_container": "#FFDAD6",
            "background": "#0E1210",
            "on_background": "#E1E3DF",
            "surface": "#0E1210",
            "on_surface": "#FFFFFF",
            "surface_variant": "#3F4943",
            "on_surface_variant": "#BFC9C2",
            "surface_dim": "#0E1210",
            "surface_bright": "#222725",
            "surface_container_lowest": "#090D0B",
            "surface_container_low": "#131715",
            "surface_container": "#171C1A",
            "surface_container_high": "#222725",
            "surface_container_highest": "#2C322F",
            "outline": "#89938D",
            "outline_variant": "#37413D",
            "shadow": "#000000",
            "scrim": "#000000",
            "inverse_surface": "#E1E3DF",
            "inverse_on_surface": "#2C322F",
            "inverse_primary": "#006D40"
        };
    }

    // =========================================================================
    // WCAG 2.1 Luminance & Contrast Calculation Helpers
    // =========================================================================
    function _hexToRgb(hex) {
        if (!hex || typeof hex !== "string") return null;
        let h = hex.replace(/^#/, "").trim();
        if (h.length === 3) {
            h = h.split("").map(function(c) { return c + c; }).join("");
        }
        if (h.length !== 6) return null;
        const num = parseInt(h, 16);
        if (isNaN(num)) return null;
        return {
            r: (num >> 16) & 255,
            g: (num >> 8) & 255,
            b: num & 255
        };
    }

    function _calculateLuminance(rgb) {
        if (!rgb) return 0;
        const transform = function(c) {
            const s = c / 255.0;
            return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
        };
        return 0.2126 * transform(rgb.r) + 0.7152 * transform(rgb.g) + 0.0722 * transform(rgb.b);
    }

    function _calculateContrastRatio(hex1, hex2) {
        const rgb1 = _hexToRgb(hex1);
        const rgb2 = _hexToRgb(hex2);
        if (!rgb1 || !rgb2) return 1.0;
        const l1 = _calculateLuminance(rgb1);
        const l2 = _calculateLuminance(rgb2);
        const lighter = Math.max(l1, l2);
        const darker = Math.min(l1, l2);
        return (lighter + 0.05) / (darker + 0.05);
    }

    function _snakeToCamel(s) {
        return s.replace(/_([a-z])/g, function(_, letter) { return letter.toUpperCase(); });
    }

    // =========================================================================
    // Palette Application
    // =========================================================================
    function _applyPalette(pal, isDarkTheme) {
        root.colPrimary = pal.primary || "#d0bcff";
        root.primary = root.colPrimary;
        root.colOnPrimary = pal.on_primary || pal.onPrimary || "#381e72";
        root.onPrimary = root.colOnPrimary;
        root.colPrimaryContainer = pal.primary_container || pal.primaryContainer || "#4f378b";
        root.primaryContainer = root.colPrimaryContainer;
        root.colOnPrimaryContainer = pal.on_primary_container || pal.onPrimaryContainer || "#eaddff";
        root.onPrimaryContainer = root.colOnPrimaryContainer;
        root.colSecondary = pal.secondary || "#ccc2dc";
        root.secondary = root.colSecondary;
        root.colOnSecondary = pal.on_secondary || pal.onSecondary || "#332d41";
        root.onSecondary = root.colOnSecondary;
        root.colSecondaryContainer = pal.secondary_container || pal.secondaryContainer || "#4a4458";
        root.secondaryContainer = root.colSecondaryContainer;
        root.colOnSecondaryContainer = pal.on_secondary_container || pal.onSecondaryContainer || "#e8def8";
        root.onSecondaryContainer = root.colOnSecondaryContainer;
        root.colTertiary = pal.tertiary || "#efb8c8";
        root.tertiary = root.colTertiary;
        root.colOnTertiary = pal.on_tertiary || pal.onTertiary || "#492532";
        root.onTertiary = root.colOnTertiary;
        root.colTertiaryContainer = pal.tertiary_container || pal.tertiaryContainer || "#633b48";
        root.tertiaryContainer = root.colTertiaryContainer;
        root.colOnTertiaryContainer = pal.on_tertiary_container || pal.onTertiaryContainer || "#ffd8e4";
        root.onTertiaryContainer = root.colOnTertiaryContainer;
        root.colError = pal.error || "#f2b8b5";
        root.error = root.colError;
        root.colOnError = pal.on_error || pal.onError || "#601410";
        root.onError = root.colOnError;
        root.colErrorContainer = pal.error_container || pal.errorContainer || "#8c1d18";
        root.errorContainer = root.colErrorContainer;
        root.colOnErrorContainer = pal.on_error_container || pal.onErrorContainer || "#f9dedc";
        root.onErrorContainer = root.colOnErrorContainer;
        root.colBackground = pal.background || "#141218";
        root.background = root.colBackground;
        root.colOnBackground = pal.on_background || pal.onBackground || "#e6e0e9";
        root.onBackground = root.colOnBackground;
        root.colSurface = pal.surface || "#141218";
        root.surface = root.colSurface;
        root.colOnSurface = pal.on_surface || pal.onSurface || "#e6e0e9";
        root.onSurface = root.colOnSurface;
        root.colHover = Qt.alpha(root.colOnSurface, 0.08);
        root.hover = root.colHover;
        root.colHoverStrong = Qt.alpha(root.colOnSurface, 0.14);
        root.hoverStrong = root.colHoverStrong;
        root.colSurfaceVariant = pal.surface_variant || pal.surfaceVariant || "#49454f";
        root.surfaceVariant = root.colSurfaceVariant;
        root.colOnSurfaceVariant = pal.on_surface_variant || pal.onSurfaceVariant || "#cac4d0";
        root.onSurfaceVariant = root.colOnSurfaceVariant;
        root.colSurfaceContainerLowest = pal.surface_container_lowest || pal.surfaceContainerLowest || "#0f0d13";
        root.surfaceContainerLowest = root.colSurfaceContainerLowest;
        root.colSurfaceContainerLow = pal.surface_container_low || pal.surfaceContainerLow || "#1d1b20";
        root.surfaceContainerLow = root.colSurfaceContainerLow;
        root.colSurfaceContainer = pal.surface_container || pal.surfaceContainer || "#211f24";
        root.surfaceContainer = root.colSurfaceContainer;
        root.colSurfaceContainerHigh = pal.surface_container_high || pal.surfaceContainerHigh || "#2b292f";
        root.surfaceContainerHigh = root.colSurfaceContainerHigh;
        root.colSurfaceContainerHighest = pal.surface_container_highest || pal.surfaceContainerHighest || "#36343a";
        root.surfaceContainerHighest = root.colSurfaceContainerHighest;
        root.colSurfaceDim = pal.surface_dim || pal.surfaceDim || "#141218";
        root.surfaceDim = root.colSurfaceDim;
        root.colSurfaceBright = pal.surface_bright || pal.surfaceBright || "#3b383e";
        root.surfaceBright = root.colSurfaceBright;
        root.colOutline = pal.outline || "#938f99";
        root.outline = root.colOutline;
        root.colOutlineVariant = pal.outline_variant || pal.outlineVariant || "#49454f";
        root.outlineVariant = root.colOutlineVariant;
        root.colShadow = pal.shadow || "#000000";
        root.shadow = root.colShadow;
        root.colScrim = pal.scrim || "#000000";
        root.scrim = root.colScrim;
        root.colInverseSurface = pal.inverse_surface || pal.inverseSurface || "#e6e0e9";
        root.inverseSurface = root.colInverseSurface;
        root.colInverseOnSurface = pal.inverse_on_surface || pal.inverseOnSurface || "#322f35";
        root.inverseOnSurface = root.colInverseOnSurface;
        root.colInversePrimary = pal.inverse_primary || pal.inversePrimary || "#6750a4";
        root.inversePrimary = root.colInversePrimary;

        let c = {};
        for (let k in pal) {
            c[k] = pal[k];
        }
        c["primary"] = String(root.colPrimary);
        c["on_primary"] = String(root.colOnPrimary);
        c["primary_container"] = String(root.colPrimaryContainer);
        c["on_primary_container"] = String(root.colOnPrimaryContainer);
        c["secondary"] = String(root.colSecondary);
        c["on_secondary"] = String(root.colOnSecondary);
        c["secondary_container"] = String(root.colSecondaryContainer);
        c["on_secondary_container"] = String(root.colOnSecondaryContainer);
        c["tertiary"] = String(root.colTertiary);
        c["on_tertiary"] = String(root.colOnTertiary);
        c["tertiary_container"] = String(root.colTertiaryContainer);
        c["on_tertiary_container"] = String(root.colOnTertiaryContainer);
        c["error"] = String(root.colError);
        c["on_error"] = String(root.colOnError);
        c["error_container"] = String(root.colErrorContainer);
        c["on_error_container"] = String(root.colOnErrorContainer);
        c["background"] = String(root.colBackground);
        c["on_background"] = String(root.colOnBackground);
        c["surface"] = String(root.colSurface);
        c["on_surface"] = String(root.colOnSurface);
        c["surface_variant"] = String(root.colSurfaceVariant);
        c["on_surface_variant"] = String(root.colOnSurfaceVariant);
        c["outline"] = String(root.colOutline);
        c["outline_variant"] = String(root.colOutlineVariant);
        root.colors = c;

        root.isDark = isDarkTheme;
        root.mode = isDarkTheme ? "dark" : "light";
        root.ready = true;
        root.generationCount += 1;
        root.lastError = "";
        root.paletteChanged();
        root.themeChanged(isDarkTheme ? "dark" : "light");
    }

    // =========================================================================
    // Single-Flight Subprocess Execution (Zero-Orphan Invariant)
    // =========================================================================
    Process {
        id: matugenProcess
        stdinEnabled: false

        stdout: StdioCollector {
            id: matugenCollector
        }

        onExited: (exitCode, exitStatus) => {
            root._isBusy = false;
            if (exitCode === 0 && matugenCollector.text && matugenCollector.text.trim().length > 0) {
                root.loadPaletteFromJson(matugenCollector.text, root._targetMode);
            } else {
                console.warn("[AppearanceService] matugen exited with code " + exitCode
                             + " for seed " + root.wallpaperPath + "; keeping the current palette");
                root.triggerFallback();
            }

            if (root._pendingRequest !== null) {
                const req = root._pendingRequest;
                root._pendingRequest = null;
                root.generatePalette(req.source, req.mode);
            }
        }
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================

    /**
     * Eager initialization hook invoked during ShellRoot startup.
     */
    function init(): void {
        if (root.ready) return;
        console.log("[AppearanceService] Initializing Material Design 3 Appearance Singleton...");
        _applyPalette(_getDefaultDarkPalette(), true);
    }

    /**
     * Set dark or light mode
     */
    function setDarkMode(dark: bool): void {
        if (root.isDark === dark) return;
        if (root.wallpaperPath !== "") {
            generatePalette(root.wallpaperPath, dark ? "dark" : "light");
        } else {
            _applyPalette(_getDefaultDarkPalette(), dark);
        }
    }

    /**
     * Resets the active palette to the default built-in dark fallback.
     */
    function triggerFallback(force): void {
        // The built-in palette is for a shell that never managed to derive one.
        // Applying it over a palette that WAS derived turns a single unreadable
        // wallpaper into a purple desktop, and does it quietly enough to look
        // like a colour choice rather than a failure. Callers that mean it --
        // the IPC handler -- pass force.
        if (root.paletteIsDerived && !force)
            return;
        root.paletteIsDerived = false;
        _applyPalette(_getDefaultDarkPalette(), true);
    }

    /**
     * Parses Matugen JSON output. If invalid or low-contrast, falls back to default dark palette.
     */
    function loadPaletteFromJson(jsonContent: string, mode: string): bool {
        mode = mode || "dark";
        try {
            if (!jsonContent || typeof jsonContent !== "string" || jsonContent.trim() === "") {
                throw new Error("Empty JSON content");
            }

            const data = JSON.parse(jsonContent);
            if (!data || typeof data !== "object" || !data.colors) {
                throw new Error("Missing 'colors' property in Matugen JSON");
            }

            const targetMode = (mode === "light") ? "light" : "dark";
            const fb = _getDefaultDarkPalette();
            const extracted = {};

            if (data.colors[targetMode] && typeof data.colors[targetMode] === "object") {
                const scheme = data.colors[targetMode];
                for (const key in fb) {
                    const camelKey = _snakeToCamel(key);
                    let val = scheme[key] !== undefined ? scheme[key] : scheme[camelKey];
                    extracted[key] = (typeof val === "string" && val.startsWith("#")) ? val : fb[key];
                }
            } else {
                for (const key in fb) {
                    const camelKey = _snakeToCamel(key);
                    let tokenNode = data.colors[key] !== undefined ? data.colors[key] : data.colors[camelKey];
                    if (tokenNode && typeof tokenNode === "object") {
                        const modeVal = tokenNode[targetMode] !== undefined ? tokenNode[targetMode] : tokenNode["default"];
                        if (typeof modeVal === "string" && modeVal.startsWith("#")) {
                            extracted[key] = modeVal;
                        } else if (modeVal && typeof modeVal === "object" && typeof modeVal.color === "string") {
                            extracted[key] = modeVal.color;
                        } else {
                            extracted[key] = fb[key];
                        }
                    } else {
                        extracted[key] = fb[key];
                    }
                }
            }

            const primaryContrast = _calculateContrastRatio(extracted.primary, extracted.on_primary);
            if (primaryContrast < 3.0) {
                console.warn("[AppearanceService] Contrast failure: primary vs on_primary < 3.0");
                triggerFallback();
                return false;
            }

            const surfaceContrast = _calculateContrastRatio(extracted.surface, extracted.on_surface);
            if (surfaceContrast < 4.5) {
                console.warn("[AppearanceService] Contrast failure: surface vs on_surface < 4.5");
                triggerFallback();
                return false;
            }

            // Set before applying: _applyPalette emits paletteChanged, and
            // everything listening for it needs to know the palette is real.
            root.paletteIsDerived = true;
            _applyPalette(extracted, targetMode === "dark");
            return true;
        } catch (err) {
            root.lastError = err.message || String(err);
            triggerFallback();
            return false;
        }
    }

    /**
     * Re-derives the palette when the seed the user chose actually changed.
     *
     * Settings are re-read on a timer, so this has to be cheap and idempotent:
     * matugen only runs when the source or the light/dark mode moved. The
     * accent is applied straight away as well, so a missing or failing matugen
     * still leaves the user with the colour they picked rather than the
     * built-in default.
     */
    function reseedPalette(): void {
        // Off means off: nothing is regenerated, so nothing downstream moves.
        if (!root.themeSyncEnabled)
            return;

        // "Follow the wallpaper" plus "the wallpaper is not known yet" is not a
        // reason to fall through to the default accent. Doing so publishes a
        // complete, plausible palette derived from #7CD9A2, and every client
        // that is not live -- fastfetch among them -- keeps it. Wait for the
        // first real read of the wallpaper instead; it arrives a moment later.
        if (root.accentSource === "wallpaper" && root.desktopWallpaper === "")
            return;

        const wantsWallpaper = root.accentSource === "wallpaper" && root.desktopWallpaper !== "";
        const seed = wantsWallpaper ? root.desktopWallpaper : String(root.accentColor);
        const mode = root.colorScheme === "light" ? "light" : "dark";
        const stamp = mode + "|" + seed;
        if (stamp === root._paletteSeed)
            return;

        root._paletteSeed = stamp;
        if (!wantsWallpaper) {
            root.colPrimary = root.accentColor;
            root.generatePalette(seed, mode);
            return;
        }

        // matugen reads images. A video wallpaper is just as much a source of
        // colour, so one frame is pulled out of it first rather than the whole
        // feature quietly falling back to the built-in palette.
        if (root._isVideoPath(seed)) {
            root._pendingFrameMode = mode;
            root._pendingFrameSeed = seed;
            frameGrab.running = false;
            frameGrab.command = ["ffmpeg", "-y", "-loglevel", "error",
                                 "-ss", "1", "-i", seed,
                                 "-frames:v", "1", "-vf", "scale=480:-1",
                                 root.wallpaperFramePath];
            frameGrab.running = true;
            return;
        }

        root.generatePalette(seed, mode);
    }

    readonly property string wallpaperFramePath: Quickshell.cachePath("wallpaper-frame.png")
    property string _pendingFrameMode: "dark"
    /// Kept so a failed grab can say which file it choked on.
    property string _pendingFrameSeed: ""

    function _isVideoPath(path: string): bool {
        const p = String(path).toLowerCase();
        return p.endsWith(".mp4") || p.endsWith(".mkv") || p.endsWith(".webm")
            || p.endsWith(".mov") || p.endsWith(".avi") || p.endsWith(".m4v");
    }

    Process {
        id: frameGrab
        onExited: (code, status) => {
            if (code === 0) {
                root.generatePalette(root.wallpaperFramePath, root._pendingFrameMode);
            } else {
                // A frame that cannot be read is not worth guessing a palette
                // from; keep the accent the user chose instead.
                console.warn("[AppearanceService] could not read a frame from the wallpaper seed "
                             + root._pendingFrameSeed);
                root.colPrimary = root.accentColor;
            }
        }
    }

    /**
     * Triggers dynamic palette generation from a wallpaper path or source hex string.
     */
    function generatePalette(sourcePathOrHex: string, mode: string): void {
        mode = mode || "dark";
        if (!sourcePathOrHex || typeof sourcePathOrHex !== "string" || sourcePathOrHex.trim() === "") {
            triggerFallback();
            return;
        }

        const src = sourcePathOrHex.trim();
        root.wallpaperPath = src;

        if (matugenProcess.running || _isBusy) {
            _pendingRequest = { source: src, mode: mode || "dark" };
            return;
        }

        _isBusy = true;
        _targetMode = (mode === "light") ? "light" : "dark";

        if (src.startsWith("#") || /^[0-9A-Fa-f]{6}$/.test(src)) {
            const hex = src.startsWith("#") ? src : "#" + src;
            matugenProcess.command = root.themeSyncDesktopApps
                ? [ProcessHelper.WRAPPER_PATH, "matugen", "color", "hex", hex, "-j", "hex"]
                : [ProcessHelper.WRAPPER_PATH, "matugen", "color", "hex", hex, "--dry-run", "-j", "hex"];
        } else {
            // --prefer is not optional here: with several candidate source
            // colours and no terminal to ask, matugen fails outright, and the
            // fallback palette that follows looks enough like a real result to
            // hide the failure. Saturation picks the colour the wallpaper is
            // actually about rather than its darkest corner.
            // Not --dry-run.
            //
            // The user's matugen config already points at seven templates --
            // Hyprland, kitty, rofi, mako, the keyboard's LEDs, nvim and a
            // colours file -- and --dry-run is documented as "will not
            // generate templates, reload apps or run any commands", so every
            // one of them had been frozen since the day it was set up while
            // the wallpaper changed underneath. The JSON we parse comes out
            // either way; this just lets the rest of the desktop have it too.
            // --dry-run generates no templates, which is exactly what "do not
            // colour other applications" means.
            matugenProcess.command = root.themeSyncDesktopApps
                ? [ProcessHelper.WRAPPER_PATH, "matugen", "image", src, "-j", "hex",
                   "--prefer", "saturation"]
                : [ProcessHelper.WRAPPER_PATH, "matugen", "image", src, "--dry-run", "-j", "hex",
                   "--prefer", "saturation"];
        }

        matugenProcess.running = true;
    }

    Component.onDestruction: {
        if (matugenProcess.running) {
            matugenProcess.running = false;
        }
    }
    /// Applies a settings snapshot. Split out of the old polling reader so
    /// the file watches can feed it the same shape without change.
    function applyState(data): void {
        if (data.switcherStyle) root.quickSwitcherStyle = data.switcherStyle;
        if (data.overviewLayoutMode) root.overviewLayoutMode = root.normalizeOverviewMode(data.overviewLayoutMode);
        if (data.barHeight && data.barHeight >= 24) root.barCustomHeight = data.barHeight;
        if (data.barPosition) root.barPosition = data.barPosition;
        if (data.barStyle) root.barStyle = data.barStyle;
        // Форма бара и её два размера.
        //
        // Раньше их считали в reloadState и здесь не читали — значение
        // вычислялось и выбрасывалось, а остров с группами не работали вовсе.
        // Проверять такое надо сравнением: что reloadState кладёт в res, то
        // applyState обязан прочитать, иначе настройка тихо никуда не доходит.
        if (data.barShape) root.barShape = data.barShape;
        if (data.barIslandGap !== undefined) root.barIslandGap = data.barIslandGap;
        if (data.barIslandRadius !== undefined) root.barIslandRadius = data.barIslandRadius;
        if (data.activeTheme !== undefined) root.activeTheme = data.activeTheme;
        if (data.accentColor && data.accentColor.startsWith('#')) root.accentColor = data.accentColor;
        if (data.accentSource) root.accentSource = data.accentSource;
        if (data.colorScheme) root.colorScheme = data.colorScheme;
        if (data.reduceMotion !== undefined) root.reduceMotion = data.reduceMotion;
        if (data.colorizeShell !== undefined) root.colorizeShell = data.colorizeShell;
        if (data.surfacesOnFocusedMonitor !== undefined)
            root.surfacesOnFocusedMonitor = data.surfacesOnFocusedMonitor;
        if (data.themeSyncQuasar !== undefined) root.themeSyncQuasar = data.themeSyncQuasar;
        if (data.themeSyncEnabled !== undefined) root.themeSyncEnabled = data.themeSyncEnabled;
        if (data.themeSyncShell !== undefined) root.themeSyncShell = data.themeSyncShell;
        if (data.themeSyncDesktopApps !== undefined) root.themeSyncDesktopApps = data.themeSyncDesktopApps;
        if (data.fontInterface) root.fontFamily = data.fontInterface;
        if (data.fontMonospace) root.fontFamilyMono = data.fontMonospace;
        if (data.wallpaperPath) root.desktopWallpaper = data.wallpaperPath;
        if (data.barAutohide) root.barAutohide = data.barAutohide;
        if (data.barOpacity !== undefined) root.barOpacity = data.barOpacity;
        if (data.barColorMode) root.barColorMode = data.barColorMode;
        if (data.barCustomColor) root.barCustomColor = data.barCustomColor;
        if (data.barWidgetColorMode) root.barWidgetColorMode = data.barWidgetColorMode;
        if (data.barWidgetCustomColor) root.barWidgetCustomColor = data.barWidgetCustomColor;
        if (data.barModules !== undefined) root.barModules = data.barModules;
        if (data.dockEnabled !== undefined) root.dockEnabled = data.dockEnabled;
        if (data.dockIconSize !== undefined) root.dockIconSize = data.dockIconSize;
        if (data.dockAutohide !== undefined) root.dockAutohide = data.dockAutohide;
        if (Array.isArray(data.quickTiles)) root.quickTiles = data.quickTiles;
        if (data.dockBackgroundMode !== undefined) root.dockBackgroundMode = data.dockBackgroundMode;
        if (data.dockBackgroundColor !== undefined) root.dockBackgroundColor = data.dockBackgroundColor;
        if (data.dockBackgroundOpacity !== undefined)
            root.dockBackgroundOpacity = data.dockBackgroundOpacity / 100.0;
        if (data.barPinnedApps !== undefined && Array.isArray(data.barPinnedApps)) {
            let cleanList = [];
            for (let p = 0; p < data.barPinnedApps.length; p++) {
                let rawApp = data.barPinnedApps[p];
                let canon = root.canonicalAppId(rawApp);
                let exists = false;
                for (let q = 0; q < cleanList.length; q++) {
                    if (root.matchApp(cleanList[q], canon)) { exists = true; break; }
                }
                if (!exists) cleanList.push(canon);
            }
            let curPins = root.barPinnedApps || [];
            let pinsChanged = curPins.length !== cleanList.length;
            if (!pinsChanged) {
                for (let p = 0; p < cleanList.length; p++) {
                    if (curPins[p] !== cleanList[p]) { pinsChanged = true; break; }
                }
            }
            if (pinsChanged) {
                root.barPinnedApps = cleanList;
            }
        }
        if (data.workspacesCount !== undefined) root.workspacesCount = Math.max(1, Math.min(9, data.workspacesCount));
        if (data.telemetryModules !== undefined) root.telemetryModules = data.telemetryModules;
        if (data.showDividers !== undefined) root.showDividers = data.showDividers;
        if (data.showWindowContent !== undefined) root.showWindowContent = data.showWindowContent;
        if (data.windowTitleWidth !== undefined) root.barWindowTitleWidth = data.windowTitleWidth;
        if (data.showTaskView !== undefined) root.barShowTaskView = data.showTaskView;
        if (data.showRunningApps !== undefined) root.barShowRunningApps = data.showRunningApps;
        if (data.showPinnedApps !== undefined) root.barShowPinnedApps = data.showPinnedApps;
        if (data.barBackgroundMode) root.barBackgroundMode = data.barBackgroundMode;
        if (data.barBorder !== undefined) root.barBorder = data.barBorder;
        if (data.barWidgetFrames !== undefined) root.barWidgetFrames = data.barWidgetFrames;
        if (data.barWidgetRadius !== undefined) root.barWidgetRadius = data.barWidgetRadius;
        if (data.barDockRoundIcons !== undefined) root.barDockRoundIcons = data.barDockRoundIcons;
        if (data.barTextColorMode) root.barTextColorMode = data.barTextColorMode;
        if (data.barCustomTextColor) root.barCustomTextColor = data.barCustomTextColor;
        if (data.barAppIconCache !== undefined) root.barAppIconCache = data.barAppIconCache;

        // Compute dynamic background color for bar
        if (root.shellFollowsPalette && root.colorizeShell) {
            // Following the palette outranks a colour pinned by
            // hand; the pinned colour is kept, not overwritten, so
            // turning the switch off gives it straight back.
            root.barBgColor = root.colSurfaceContainer;
            root.barBorderColor = root.colSurfaceContainerHighest;
        } else if (root.barColorMode === "accent") {
            root.barBgColor = root.colPrimaryContainer;
            root.barBorderColor = root.colPrimary;
        } else if (root.barColorMode === "custom" && root.barCustomColor) {
            root.barBgColor = root.barCustomColor;
            root.barBorderColor = Qt.lighter(root.barCustomColor, 1.4);
        } else {
            // Same surface family as the panels and popups, so a
            // welded panel meets the bar in one material.
            root.barBgColor = root.colSurfaceContainer;
            root.barBorderColor = root.colSurfaceContainerHighest;
        }

        // Compute dynamic capsule & widget colors for bar
        if (root.barWidgetColorMode === "accent") {
            root.barWidgetColor = root.colPrimary;
            root.barWidgetBorderColor = Qt.lighter(root.colPrimary, 1.25);
            root.barWidgetHoverColor = Qt.lighter(root.colPrimary, 1.15);
            root.barWidgetActiveColor = Qt.lighter(root.colPrimary, 1.2);
        } else if (root.barWidgetColorMode === "custom" && root.barWidgetCustomColor) {
            root.barWidgetColor = root.barWidgetCustomColor;
            root.barWidgetBorderColor = Qt.lighter(root.barWidgetCustomColor, 1.25);
            root.barWidgetHoverColor = Qt.lighter(root.barWidgetCustomColor, 1.15);
            root.barWidgetActiveColor = Qt.lighter(root.barWidgetCustomColor, 1.2);
        } else {
            root.barWidgetColor = "#8da877";
            root.barWidgetBorderColor = "#a9c991";
            root.barWidgetHoverColor = "#a8cb92";
            root.barWidgetActiveColor = "#a4c48c";
        }

        root.reseedPalette();
    }

    // ── Settings, watched rather than polled ────────────────────────────────
    //
    // This used to launch a python interpreter every six hundred milliseconds,
    // for ever, to re-read two JSON files -- about a hundred and fifty process
    // starts a minute, which is where a shell that is doing nothing finds a
    // third of a core to spend. The files announce their own changes; nothing
    // has to ask.
    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quasar/settings.json"
        watchChanges: true
        preload: true
        // watchChanges only announces that the file moved; it does not re-read
        // it. Without this the shell reads settings once at startup and never
        // again -- which is why nothing the settings app wrote ever arrived.
        onFileChanged: settingsFile.reload()
        onTextChanged: root.reloadState()
        Component.onCompleted: root.reloadState()
    }

    FileView {
        id: switcherFile
        path: Quickshell.env("HOME") + "/.config/QuickSwitcher/state.json"
        watchChanges: true
        preload: true
        onFileChanged: switcherFile.reload()
        onTextChanged: root.reloadState()
    }

    // The last word on what is on screen.
    //
    // settings.json and the QuickSwitcher state are both caches of a decision
    // someone else makes, and both go stale: the daemon puts wallpapers up per
    // monitor and per workspace without telling either, and settings.json was
    // still naming a file that had been deleted. This one is written by the
    // thing that actually does it.
    FileView {
        id: wallpaperDaemonFile
        path: Quickshell.env("HOME") + "/.config/hypr/wallpaper-daemon/config/current.conf"
        watchChanges: true
        preload: true
        onFileChanged: wallpaperDaemonFile.reload()
        onTextChanged: {
            root.reloadState();
            root.refreshLiveWallpaper();
            wallpaperRecheck.restart();
        }
    }

    /// Обои, которые видны на экране прямо сейчас.
    ///
    /// Не «что записано в настройках» и даже не «что помнит демон», а что
    /// действительно нарисовано сверху. Демонов обоев на машине может работать
    /// несколько разом, и рисует верхний.
    ///
    /// Замер: одновременно работали hyprpaper, awww-daemon и mpvpaper. Видна
    /// была видеозапись из mpvpaper, а палитра выводилась из картинки awww,
    /// лежащей под ней. Разбор порядка слоёв вынесен в scripts/current-
    /// wallpaper.sh — там же и объяснение, почему опрос идёт именно так.
    property string liveWallpaper: ""

    Process {
        id: wallpaperQuery
        stdout: StdioCollector {
            onStreamFinished: {
                const found = String(text).trim();
                if (found !== "" && found !== root.liveWallpaper) {
                    root.liveWallpaper = found;
                    root.desktopWallpaper = found;
                    root.reseedPalette();
                }
            }
        }
    }

    /// Переспросить демона чуть позже.
    ///
    /// Переключатель применяет обои и сообщает об этом двумя отдельными
    /// процессами разом, поэтому наш вопрос может прийти раньше, чем демон
    /// успел переключиться, — и палитра отстанет на одну смену. Второй заход
    /// через полторы секунды это закрывает; если ответ тот же, ничего не
    /// пересчитывается.
    Timer {
        id: wallpaperRecheck
        interval: 1500
        repeat: false
        onTriggered: root.refreshLiveWallpaper()
    }

    function refreshLiveWallpaper(): void {
        if (wallpaperQuery.running)
            return;
        // Имя монитора нужно скрипту, чтобы выбрать строку своего экрана.
        const mon = (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor)
                  ? String(Hyprland.focusedMonitor.name) : "";
        wallpaperQuery.command = [Quickshell.env("HOME")
            + "/.config/quickshell/quasar/scripts/current-wallpaper.sh", mon];
        wallpaperQuery.running = true;
    }

    // Спрашиваем и на старте: current.conf при двух мониторах может быть от
    // чужого экрана с самого начала сеанса.
    Component.onCompleted: Qt.callLater(root.refreshLiveWallpaper)

    FileView {
        id: appIconsFile
        path: Quickshell.env("HOME") + "/.config/quasar/app_icons.json"
        watchChanges: true
        preload: true
        onFileChanged: appIconsFile.reload()
        onTextChanged: root.reloadState()
    }

    /// First non-empty line of a watched plain-text file, or "" if there is
    /// none. text() is a function on FileView, not a property -- see _readJson.
    function _firstLine(view): string {
        const raw = view ? view.text() : "";
        if (!raw || raw.length === 0)
            return "";
        const lines = String(raw).split("\n");
        for (let i = 0; i < lines.length; ++i) {
            const t = lines[i].trim();
            if (t.length > 0)
                return t;
        }
        return "";
    }

    function _readJson(view): var {
        // text() is a function on FileView, not a property. Reading it as one
        // yields the function object, whose length is its arity -- zero -- so
        // every file looked empty and every setting silently fell back to its
        // default. That is how the bar ended up back at the top of the screen.
        const raw = view ? view.text() : "";
        if (!raw || raw.length === 0)
            return null;
        try {
            return JSON.parse(raw);
        } catch (e) {
            // A file caught mid-write is not worth clearing state over; the
            // next change notification will bring a complete one.
            return null;
        }
    }

    /// Rebuilds the same `data` object the polling script used to print, so the
    /// consumer below is unchanged.
    function reloadState(): void {
        const res = {};

        const icons = root._readJson(appIconsFile);
        if (icons)
            res.barAppIconCache = icons;

        const d = root._readJson(settingsFile);
        if (d) {
            const st = ((d.windowManager || {}).switcher || {}).style || "";
            // The Control Center is the source of truth for the style; the
            // two retired names still arrive from an unmigrated settings.json.
            if (st === "isometric3d") res.overviewLayoutMode = "isometric";
            else if (st === "gnome") res.overviewLayoutMode = "gnome";
            else if (st === "windows" || st === "flatGrid" || st === "ribbon")
                res.overviewLayoutMode = "windows";

            const app = d.appearance || {};
            res.activeTheme = (app.theme === "liquid-glass") ? "liquid-glass" : "default";
            if (app.accentColor !== undefined) res.accentColor = app.accentColor;
            if (app.accentSource !== undefined) res.accentSource = app.accentSource;
            if (app.colorScheme !== undefined) res.colorScheme = app.colorScheme;
            if (app.reduceMotion !== undefined) res.reduceMotion = app.reduceMotion;
            if (app.colorizeShell !== undefined) res.colorizeShell = app.colorizeShell;

            const ts = app.themeSync || {};
            // "quasar" is the key this used to have; both are read so an older
            // settings file keeps working.
            if (ts.quasar !== undefined) res.themeSyncQuasar = ts.quasar;
            if (ts.launcher !== undefined) res.themeSyncQuasar = ts.launcher;
            if (ts.enabled !== undefined) res.themeSyncEnabled = ts.enabled;
            if (ts.shell !== undefined) res.themeSyncShell = ts.shell;
            if (ts.desktopApps !== undefined) res.themeSyncDesktopApps = ts.desktopApps;

            const fnt = app.font || {};
            if (fnt.interface) res.fontInterface = fnt.interface;
            if (fnt.monospace) res.fontMonospace = fnt.monospace;

            const wp = (d.desktop || {}).wallpaper || {};
            if (wp.path) res.wallpaperPath = wp.path;

            const dk = app.dock || {};
            if (dk.enabled !== undefined) res.dockEnabled = dk.enabled;
            if (dk.iconSize !== undefined) res.dockIconSize = dk.iconSize;
            if (dk.autohide !== undefined) res.dockAutohide = dk.autohide;

            const qp = app.quickPanel || {};
            if (Array.isArray(qp.tiles)) res.quickTiles = qp.tiles;
            if (dk.backgroundMode !== undefined) res.dockBackgroundMode = dk.backgroundMode;
            if (dk.backgroundColor !== undefined) res.dockBackgroundColor = dk.backgroundColor;
            if (dk.backgroundOpacity !== undefined) res.dockBackgroundOpacity = dk.backgroundOpacity;

            const sb = app.sidebar || {};
            if (sb.position !== undefined) res.barPosition = sb.position;
            if (sb.autohide !== undefined) res.barAutohide = sb.autohide;
            if (sb.opacity !== undefined) res.barOpacity = sb.opacity / 100.0;
            if (sb.colorMode !== undefined) res.barColorMode = sb.colorMode;
            if (sb.customColor !== undefined) res.barCustomColor = sb.customColor;
            if (sb.widgetColorMode !== undefined) res.barWidgetColorMode = sb.widgetColorMode;
            if (sb.widgetColor !== undefined) res.barWidgetCustomColor = sb.widgetColor;
            if (Array.isArray(sb.modules)) res.barModules = sb.modules;
            if (Array.isArray(sb.pinnedApps)) res.barPinnedApps = sb.pinnedApps;
            if (sb.workspacesCount !== undefined) res.workspacesCount = sb.workspacesCount;
            if (Array.isArray(sb.telemetryModules)) res.telemetryModules = sb.telemetryModules;
            if (sb.showDividers !== undefined) res.showDividers = sb.showDividers;
            if (sb.showWindowContent !== undefined) res.showWindowContent = sb.showWindowContent;
            if (sb.windowTitleWidth !== undefined) res.windowTitleWidth = sb.windowTitleWidth;
            if (sb.showTaskView !== undefined) res.showTaskView = sb.showTaskView;
            if (sb.showRunningApps !== undefined) res.showRunningApps = sb.showRunningApps;
            if (sb.showPinnedApps !== undefined) res.showPinnedApps = sb.showPinnedApps;
            if (sb.backgroundMode !== undefined) res.barBackgroundMode = sb.backgroundMode;
            if (sb.height !== undefined) res.barHeight = sb.height;
            if (sb.border !== undefined) res.barBorder = sb.border;
            if (sb.widgetFrames !== undefined) res.barWidgetFrames = sb.widgetFrames;
            if (sb.widgetRadius !== undefined) res.barWidgetRadius = sb.widgetRadius;
            if (sb.dockRoundIcons !== undefined) res.barDockRoundIcons = sb.dockRoundIcons;
            if (sb.focusedMonitorOnly !== undefined)
                res.surfacesOnFocusedMonitor = sb.focusedMonitorOnly;
            if (sb.textColorMode !== undefined) res.barTextColorMode = sb.textColorMode;
            if (sb.shape !== undefined) res.barShape = sb.shape;
            if (sb.islandGap !== undefined) res.barIslandGap = sb.islandGap;
            if (sb.islandRadius !== undefined) res.barIslandRadius = sb.islandRadius;
            if (sb.textColor !== undefined) res.barCustomTextColor = sb.textColor;

            const pan = (d.desktop || {}).panel || {};
            if (pan.height !== undefined) res.barHeight = pan.height;
            if (pan.position !== undefined && res.barPosition === undefined)
                res.barPosition = pan.position;
            if (pan.barStyle !== undefined) res.barStyle = pan.barStyle;
        }

        const d2 = root._readJson(switcherFile);
        if (d2) {
            if (d2.switcherStyle !== undefined) res.switcherStyle = d2.switcherStyle;
            if (d2.barStyle !== undefined && res.barStyle === undefined) res.barStyle = d2.barStyle;
            if (d2.overviewLayoutMode !== undefined && res.overviewLayoutMode === undefined)
                res.overviewLayoutMode = d2.overviewLayoutMode;
            if (d2.activeWallpaperPath) res.wallpaperPath = d2.activeWallpaperPath;
        }

        // Живой ответ демона главнее всего: он один знает, что на каком
        // экране. current.conf остаётся запасным — на случай, если демона нет.
        const live = root._firstLine(wallpaperDaemonFile);
        if (live) res.wallpaperPath = live;
        if (root.liveWallpaper !== "") res.wallpaperPath = root.liveWallpaper;

        root.applyState(res);
    }

}