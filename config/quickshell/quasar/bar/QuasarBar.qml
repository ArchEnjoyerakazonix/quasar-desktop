pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../services"
import "../widgets"
import "."
import "popovers"

/**
 * MangoBar.qml — Exact 1:1 Monolithic Retro Forest / Olive status bar from MangoWM dots.
 *
 * Integrated modules:
 * - Left: Workspaces 1..9, Global Menu Cluster (Files, Window, Shortcuts, Info) styled in Mango retro olive, Window title |[T]|client
 * - Center: Progress bar [ ________ ]
 * - Right: Telemetry capsule deck (|time|, CPU, Temp, RAM, Bat, Swap, Vol, Net, Brightness, Launcher)
 */
Scope {
    id: root

    Variants {
        model: AppearanceService.surfaceScreens

        delegate: Component {
            PanelWindow {
                id: barWindow
                required property var modelData
                readonly property string screenName: barWindow.modelData?.name ?? ""

                screen: barWindow.modelData
                color: "transparent"

                WlrLayershell.namespace: "quickshell:statusbar"
                WlrLayershell.layer: WlrLayer.Overlay

                // Dynamic dimensions based on orientation
                readonly property bool isVertical: AppearanceService.barPosition === "left" || AppearanceService.barPosition === "right"
                // The thickness the user asked for. It used to be the literal
                // 36 written here, so the slider in the settings app moved a
                // number that nothing read.
                readonly property int thickness: Math.max(24, AppearanceService.barCustomHeight)
                // The bar's insides were drawn for a 36px bar. A thicker bar
                // should be a bigger bar, not the same one with dead space
                // above and below it, so the pills and icons are multiples of
                // this. Text is deliberately left out: the row is laid out
                // left, centre and right independently, so type that grew with
                // the bar would eventually run the three into each other.
                readonly property real ui: Math.max(0.7, Math.min(2.0, barWindow.thickness / 36))
                function sz(n: int): int { return Math.round(n * barWindow.ui); }
                /// Оторван ли бар от краёв. groups отличается от island только
                /// тем, что плитки рисуются под группами, а не одна на всё.
                readonly property bool detached: AppearanceService.barShape === "island"
                                              || AppearanceService.barShape === "groups"
                readonly property int gap: barWindow.detached
                                           ? Math.max(0, AppearanceService.barIslandGap) : 0
                /// Окно шире самого бара на зазор с каждой стороны: сам бар
                /// живёт внутри и до краёв не достаёт.
                readonly property int outerThickness: barWindow.thickness + barWindow.gap * 2

                implicitHeight: isVertical ? (screen ? screen.height : 1080) : barWindow.outerThickness
                implicitWidth: isVertical ? barWindow.outerThickness : (screen ? screen.width : 1920)

                property string rawClass: ""
                property string rawTitleText: ""
                property string activeWindowAddress: ""
                property var runningClients: []

                Process {
                    id: clientsProc
                    command: ["hyprctl", "clients", "-j"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            try {
                                let parsed = JSON.parse(text) || [];
                                parsed = parsed.filter(w => w.mapped && !w.hidden && w.workspace && w.workspace.id > 0);

                                // Which window has focus, taken from the client
                                // list itself. It used to arrive only with an
                                // activewindow event, so until the user switched
                                // windows once after a restart nothing in the dock
                                // was marked active. focusHistoryID 0 is the
                                // focused window, and it is in every reply.
                                for (let f = 0; f < parsed.length; f++) {
                                    if (parsed[f].focusHistoryID === 0) {
                                        barWindow.activeWindowAddress = String(parsed[f].address || "");
                                        if (barWindow.rawClass === "")
                                            barWindow.rawClass = String(parsed[f].class || "");
                                        break;
                                    }
                                }
                                parsed.sort((a, b) => {
                                    let wsA = a.workspace ? a.workspace.id : 0;
                                    let wsB = b.workspace ? b.workspace.id : 0;
                                    if (wsA !== wsB) return wsA - wsB;
                                    return String(a.address).localeCompare(String(b.address));
                                });
                                let cur = barWindow.runningClients || [];
                                let changed = cur.length !== parsed.length;
                                if (!changed) {
                                    for (let i = 0; i < parsed.length; i++) {
                                        if (cur[i].address !== parsed[i].address ||
                                            cur[i].class !== parsed[i].class ||
                                            cur[i].title !== parsed[i].title ||
                                            (cur[i].workspace && cur[i].workspace.id) !== (parsed[i].workspace && parsed[i].workspace.id)) {
                                            changed = true;
                                            break;
                                        }
                                    }
                                }
                                if (changed) {
                                    barWindow.runningClients = parsed;
                                }
                            } catch(e) {}
                        }
                    }
                }

                Timer {
                    id: clientsTimer
                    // Страховка, а не источник правды: список окон обновляют
                    // события Hyprland прямо под этим таймером — activewindow,
                    // openwindow, closewindow, movewindow, windowtitle. Опрос
                    // раз в полторы секунды поверх них был чистой тратой:
                    // hyprctl запускался сорок раз в минуту, чтобы узнать то,
                    // о чём уже сказали. Оставлен редким — на случай, если
                    // событие потеряется при перезапуске композитора.
                    interval: 10000
                    running: true
                    repeat: true
                    onTriggered: if (!clientsProc.running) clientsProc.running = true;
                }

                Connections {
                    target: typeof Hyprland !== "undefined" ? Hyprland : null
                    function onRawEvent(event) {
                        if (!event) return;
                        if (event.name === "activewindow") {
                            const parts = event.data ? event.data.split(",") : [];
                            barWindow.rawClass = (parts[0] || "").trim();
                            barWindow.rawTitleText = parts.slice(1).join(",").trim();
                            if (!clientsProc.running) clientsProc.running = true;
                        } else if (event.name === "activewindowv2") {
                            barWindow.activeWindowAddress = event.data ? ("0x" + event.data.trim()) : "";
                            if (!clientsProc.running) clientsProc.running = true;
                        } else if (event.name === "openwindow" || event.name === "closewindow" || event.name === "movewindow" || event.name === "windowtitle") {
                            if (!clientsProc.running) clientsProc.running = true;
                        } else if (event.name === "activelayout") {
                            // data format: "keyboard-name,Layout Name"
                            const sep = event.data ? event.data.indexOf(",") : -1;
                            if (sep !== -1) {
                                barWindow.currentLayoutFull = event.data.substring(sep + 1);
                            }
                        }
                    }
                }

                function getTaskbarAppIcon(appId, appClass) {
                    return AppearanceService.taskbarIcon(appId, appClass);
                }

                function getTaskbarMaterialSymbol(appId, appClass) {
                    const c = String(appClass || appId || "").toLowerCase();
                    if (c.indexOf("term") !== -1 || c.indexOf("kitty") !== -1) return "terminal";
                    if (c.indexOf("browser") !== -1 || c.indexOf("zen") !== -1 || c.indexOf("firefox") !== -1 || c.indexOf("chrome") !== -1) return "globe";
                    if (c.indexOf("dolphin") !== -1 || c.indexOf("file") !== -1 || c.indexOf("thunar") !== -1) return "folder";
                    if (c.indexOf("telegram") !== -1) return "send";
                    if (c.indexOf("discord") !== -1) return "forum";
                    if (c.indexOf("claude") !== -1 || c.indexOf("anthropic") !== -1) return "smart_toy";
                    if (c.indexOf("spotify") !== -1 || c.indexOf("music") !== -1) return "music_note";
                    if (c.indexOf("settings") !== -1 || c.indexOf("control") !== -1) return "settings";
                    if (c.indexOf("pavucontrol") !== -1 || c.indexOf("volume") !== -1 || c.indexOf("audio") !== -1) return "volume_up";
                    return "apps";
                }

                readonly property var taskbarItems: AppearanceService.buildTaskbarItems(
                    barWindow.runningClients, barWindow.activeWindowAddress,
                    AppearanceService.barShowPinnedApps, AppearanceService.barShowRunningApps)

                property string currentLayoutFull: "English (US)"
                readonly property string currentLayoutShort: {
                    const f = currentLayoutFull;
                    if (f.indexOf("Russian") !== -1) return "RU";
                    if (f.indexOf("English") !== -1) return "EN";
                    if (f.indexOf("German") !== -1) return "DE";
                    if (f.indexOf("French") !== -1) return "FR";
                    if (f.indexOf("Spanish") !== -1) return "ES";
                    if (f.indexOf("Japanese") !== -1) return "JP";
                    if (f.indexOf("Chinese") !== -1) return "ZH";
                    if (f.indexOf("Korean") !== -1) return "KO";
                    if (f.indexOf("Ukrainian") !== -1) return "UA";
                    // Fallback: first 2 chars
                    return f.substring(0, 2).toUpperCase();
                }

                // The title is set in the interface face, whose glyphs are not all
                // the same width, so the budget is measured rather than counted.
                FontMetrics {
                    id: titleMetrics
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                }

                function formatWindowTitle(app, rawTitle, showContent, maxTotalWidth) {
                    if (!app && !rawTitle) return "~";
                    const cleanApp = String(app || "").trim();
                    const cleanTitle = String(rawTitle || "").trim();
                    if (!showContent || cleanTitle === "") return cleanApp || cleanTitle || "~";

                    const prefix = (cleanApp !== "" ? cleanApp : "") + "[";
                    const full = prefix + cleanTitle + "]";
                    
                    const budget = maxTotalWidth || 280;
                    if (titleMetrics.advanceWidth(full) <= budget)
                        return full;

                    const suffix = "...]";
                    const room = budget - titleMetrics.advanceWidth(prefix + suffix);
                    let cut = cleanTitle.length;
                    while (cut > 1 && titleMetrics.advanceWidth(cleanTitle.substring(0, cut)) > room)
                        cut--;
                    return prefix + cleanTitle.substring(0, cut).trim() + suffix;
                }

                readonly property string formattedWindowTitle: {
                    const showContent = AppearanceService.showWindowContent;
                    const maxWidth = AppearanceService.barWindowTitleWidth || 280;
                    let app = barWindow.rawClass;
                    let title = barWindow.rawTitleText;
                    if (!app && typeof ToplevelManager !== "undefined" && ToplevelManager.activeToplevel) {
                        app = ToplevelManager.activeToplevel.appId || "";
                    }
                    if (!title && typeof ToplevelManager !== "undefined" && ToplevelManager.activeToplevel) {
                        title = ToplevelManager.activeToplevel.title || "";
                    }
                    return barWindow.formatWindowTitle(app, title, showContent, maxWidth);
                }

                readonly property string displayWindowTitle: formattedWindowTitle

                // Autohide / Dodge state calculation
                readonly property bool hasWindowsOnCurrentWorkspace: {
                    if (typeof Hyprland === "undefined" || !Hyprland.focusedWorkspace) return rawClass !== "";
                    const curWs = Hyprland.focusedWorkspace.id;
                    const clients = barWindow.runningClients || [];
                    for (let i = 0; i < clients.length; i++) {
                        if (clients[i].workspace && clients[i].workspace.id === curWs && clients[i].mapped && !clients[i].hidden) {
                            return true;
                        }
                    }
                    return false;
                }

                readonly property bool autohideActive: AppearanceService.barAutohide === "always" || 
                    (AppearanceService.barAutohide === "dodge" && hasWindowsOnCurrentWorkspace)

                property bool userHovered: false
                property int openDockMenusCount: 0
                readonly property bool hasActivePopup: {
                    const quickPanel = (typeof GlobalService !== "undefined" && Boolean(GlobalService.quickPanelOpen));
                    const hermes = (typeof GlobalService !== "undefined" && Boolean(GlobalService.hermesPanelOpen));
                    const overview = (typeof GlobalService !== "undefined" && Boolean(GlobalService.overviewOpen));
                    const menuBar = (typeof MenuBarService !== "undefined" && Boolean(MenuBarService.activeKey !== ""));
                    const dockMenu = Boolean(openDockMenusCount > 0);
                    // The planner is its own window rather than a PopupCard, so
                    // it is not covered by MenuBarService's key and has to be
                    // named here -- otherwise the bar slid away underneath it.
                    const tasks = (typeof TaskService !== "undefined" && Boolean(TaskService.panelOpen));
                    // Панель ai — тоже своё окно, а не PopupCard, по той же
                    // причине, что и планировщик: полю ввода нужна клавиатура.
                    // Значит и здесь её надо называть по имени, иначе бар
                    // уезжает из-под неё.
                    const ai = (typeof GlobalService !== "undefined" && Boolean(GlobalService.aiPanelOpen));
                    // Левый центр — своё окно, как планировщик и панель ии, и
                    // держать бар обязан ровно так же: его вызывают кнопкой с
                    // бара, и бар не должен уезжать из-под собственной кнопки.
                    const leftCenter = (typeof GlobalService !== "undefined" && Boolean(GlobalService.leftCenterOpen));
                    // Панель аудиокниг / музыки — своё окно (layer-shell),
                    // и держать бар обязана так же, как планировщик и левый центр:
                    // пока виджет висит открытым, бар не должен уезжать в autohide.
                    const audiobook = (typeof AudiobookService !== "undefined" && Boolean(AudiobookService.panelOpen));
                    return quickPanel || hermes || overview || menuBar || dockMenu || tasks || ai || leftCenter || audiobook;
                }

                readonly property bool isPointerOverBar: (Boolean(barHoverHandler && barHoverHandler.hovered) ||
                                                          Boolean(barWrapperHoverHandler && barWrapperHoverHandler.hovered))

                onIsPointerOverBarChanged: {
                    if (isPointerOverBar) {
                        hideDebounceTimer.stop();
                        barWindow.userHovered = true;
                    } else if (!hasActivePopup) {
                        hideDebounceTimer.restart();
                    }
                }

                onHasActivePopupChanged: {
                    if (hasActivePopup) {
                        hideDebounceTimer.stop();
                        barWindow.userHovered = true;
                    } else if (!isPointerOverBar) {
                        hideDebounceTimer.restart();
                    }
                }

                readonly property bool barRevealed: !autohideActive || userHovered || hasActivePopup

                // Fixed exclusiveZone: NEVER oscillates on hover or focus!
                //
                // exclusionMode has to move with it. It defaults to Auto, which
                // computes a zone from the window's own geometry and ignores
                // exclusiveZone entirely -- so an autohiding bar still took a
                // strip of the screen away from every window.
                // Nothing is reserved until settings.json has actually been
                // read. The window is created with the built-in placeholder
                // defaults, and the zone committed from those was never re-sent
                // when the real values arrived -- the bar kept a 28 px strip of
                // the screen even on "always hide". Flipping the *mode* once
                // ready is what makes the compositor take a fresh zone.
                exclusionMode: (AppearanceService.ready && AppearanceService.barAutohide === "none")
                    ? ExclusionMode.Normal : ExclusionMode.Ignore
                exclusiveZone: (AppearanceService.ready && AppearanceService.barAutohide === "none")
                    ? barWindow.outerThickness : 0

                // The layer surface takes its exclusive zone once, as it is
                // being configured -- while the placeholder defaults (28 px,
                // "none") are still in place. Everything that arrives when
                // settings.json is parsed a moment later updates the window
                // (the height did change) but never reaches the zone, so the
                // bar kept a 28 px strip even on "always hide". Dropping the
                // zone and re-committing it after the settings have landed is
                // what makes the compositor take the real value.
                function recommitExclusion(): void {
                    const reserve = AppearanceService.ready
                                 && AppearanceService.barAutohide === "none";
                    barWindow.exclusionMode = ExclusionMode.Ignore;
                    barWindow.exclusiveZone = 0;
                    Qt.callLater(function () {
                        barWindow.exclusionMode = reserve ? ExclusionMode.Normal
                                                          : ExclusionMode.Ignore;
                        barWindow.exclusiveZone = reserve ? barWindow.outerThickness : 0;
                    });
                }

                Timer {
                    // One shot, long enough after startup that settings.json
                    // has certainly been read and applied.
                    interval: 1200
                    running: true
                    repeat: false
                    onTriggered: barWindow.recommitExclusion()
                }

                Connections {
                    target: AppearanceService
                    function onBarAutohideChanged() { barWindow.recommitExclusion(); }
                    function onBarCustomHeightChanged() { barWindow.recommitExclusion(); }
                    function onReadyChanged() { barWindow.recommitExclusion(); }
                }
                visible: AppearanceService.ready

                mask: Region {
                    item: activeInputArea
                }

                Timer {
                    id: hideDebounceTimer
                    interval: 380
                    repeat: false
                    onTriggered: {
                        if (!barWindow.isPointerOverBar && !barWindow.hasActivePopup) {
                            barWindow.userHovered = false;
                        }
                    }
                }

                // One thermometer for the whole shell: the gauges and the bar
                // were reading different sensors, and this one was pinned to a
                // hwmonN path that is assigned in probe order and moves.
                readonly property int sharedTemp: SystemMonitorService.tempC
                property int sharedBat: 100
                property string sharedNetSpeed: "0.0kB/s"
                property real prevRx: 0
                property real prevTime: 0

                Process {
                    id: sharedBatProc
                    command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null || echo 100"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const val = parseInt(text.trim(), 10);
                            if (!isNaN(val)) barWindow.sharedBat = val;
                        }
                    }
                }

                Timer {
                    // Заряд не меняется на глазах: пятнадцати секунд хватает,
                    // а батарею в этой оболочке опрашивают ещё и BatteryService,
                    // и BatteryWidget — три независимых опроса одного и того же.
                    interval: 15000
                    running: true
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: sharedBatProc.running = true
                }

                Process {
                    id: sharedNetProc
                    // Одним awk, а не sh+grep+awk: тот же ответ, один процесс
                    // вместо трёх, и это каждые две секунды до конца сеанса.
                    command: ["awk", "/wlan0|eno2/ { rx += $2 } END { print rx+0 }", "/proc/net/dev"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const rx = parseFloat(text.trim());
                            const now = Date.now();
                            if (!isNaN(rx) && barWindow.prevRx > 0 && barWindow.prevTime > 0) {
                                const dBytes = rx - barWindow.prevRx;
                                const dSec = (now - barWindow.prevTime) / 1000.0;
                                if (dSec > 0 && dBytes >= 0) {
                                    const rate = dBytes / dSec;
                                    if (rate > 1024 * 1024) {
                                        barWindow.sharedNetSpeed = (rate / (1024 * 1024)).toFixed(1) + "MB/s";
                                    } else {
                                        barWindow.sharedNetSpeed = (rate / 1024).toFixed(1) + "kB/s";
                                    }
                                }
                            }
                            barWindow.prevRx = rx;
                            barWindow.prevTime = now;
                        }
                    }
                }

                Timer {
                    interval: 2000
                    running: true
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: sharedNetProc.running = true
                }

                anchors {
                    top: isVertical ? true : (AppearanceService.barPosition !== "bottom")
                    bottom: isVertical ? true : (AppearanceService.barPosition === "bottom")
                    left: !isVertical ? true : (AppearanceService.barPosition !== "right")
                    right: !isVertical ? true : (AppearanceService.barPosition === "right")
                }

                // Active input area determining pointer hit testing
                Item {
                    id: activeInputArea
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: !barWindow.isVertical ? (AppearanceService.barPosition === "bottom" ? undefined : parent.top) : parent.top
                        bottom: !barWindow.isVertical ? (AppearanceService.barPosition === "bottom" ? parent.bottom : undefined) : parent.bottom
                    }
                    height: {
                        if (barWindow.isVertical) return parent.height;
                        if (barWindow.barRevealed) return parent.height;
                        return 4;
                    }
                    width: {
                        if (!barWindow.isVertical) return parent.width;
                        if (barWindow.barRevealed) return parent.width;
                        return 4;
                    }

                    HoverHandler {
                        id: barHoverHandler
                        blocking: false
                    }
                }

                // Bar Wrapper with autohide sliding animation
                Item {
                    id: barWrapper
                    anchors.fill: parent

                    HoverHandler {
                        id: barWrapperHoverHandler
                        blocking: false
                    }

                    transform: Translate {
                        y: {
                            if (isVertical) return 0;
                            if (barWindow.barRevealed) return 0;
                            // Far enough to clear a bar of any thickness.
                            const d = barWindow.thickness + 4;
                            return AppearanceService.barPosition === "bottom" ? d : -d;
                        }
                        x: {
                            if (!isVertical) return 0;
                            if (barWindow.barRevealed) return 0;
                            const d = barWindow.thickness + 8;
                            return AppearanceService.barPosition === "right" ? d : -d;
                        }
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }

                    // Tell popups what this bar currently is, so they can weld to
                    // the hull, fall back to the island, or stay detached.
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barSurfaceVisible"
                        value: barWindow.barRevealed
                               && (AppearanceService.isLiquidGlass
                                   || AppearanceService.barBackgroundMode !== "transparent")
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barRevealed"
                        value: barWindow.barRevealed
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barIslandHeight"
                        // Та же мера, что у подложек групп: столы, меню, показания.
                        value: barWindow.sz(24)
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barSurfaceColour"
                        // Read off the hull itself: whatever it paints is what a
                        // popup must match, whichever colour mode produced it.
                        value: barHull.color
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barSurfaceOpacity"
                        value: barHull.opacity
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barSurfaceRadius"
                        value: barHull.radius
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        // A popup welding itself on has to know how deep to sit
                        // to bury the hull's outline and its specular line.
                        property: "barSurfaceBorder"
                        value: barHull.border.width
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barSurfaceBorderColour"
                        value: barHull.border.color
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barWindowThickness"
                        value: barWindow.isVertical ? barWindow.width : barWindow.height
                    }
                    Binding {
                        target: typeof GlobalService !== "undefined" ? GlobalService : null
                        property: "barSurfaceInset"
                        value: barWindow.isVertical ? barHull.anchors.leftMargin
                                                    : barHull.anchors.topMargin
                    }

                    // Monolithic Hull Container (Background & Border Only)
                    Rectangle {
                        id: barHull
                        // Вплотную к экрану в режиме edge: корпус, не достающий
                        // до углов, читается как полоска возле края, а от него
                        // здесь просят быть самим краем рабочего стола.
                        //
                        // В island и groups — наоборот, оторванность и есть
                        // смысл: отступ задаётся зазором, а окно на него
                        // заранее толще.
                        anchors.fill: parent
                        anchors.topMargin: barWindow.gap
                        anchors.bottomMargin: barWindow.gap
                        anchors.leftMargin: barWindow.isVertical ? barWindow.gap
                                                                 : barWindow.gap * 2
                        anchors.rightMargin: barWindow.isVertical ? barWindow.gap
                                                                  : barWindow.gap * 2

                        // Ноль в настройке значит «по толщине»: полностью
                        // круглые торцы, остров читается пилюлей, а не плашкой.
                        radius: {
                            if (!barWindow.detached) return 0;
                            const r = AppearanceService.barIslandRadius;
                            return r > 0 ? r : Math.round(height / 2);
                        }

                        // В режиме групп единого корпуса нет вовсе: плитки
                        // рисуются под каждой группой отдельно, между ними
                        // видны обои.
                        visible: AppearanceService.barShape !== "groups"

                        color: AppearanceService.isLiquidGlass
                               ? AppearanceService.glassFill
                               : (AppearanceService.barBackgroundMode === "transparent" ? "transparent" : AppearanceService.barBgColor)
                        opacity: AppearanceService.isLiquidGlass
                                 ? 1.0
                                 : (AppearanceService.barBackgroundMode === "glass" ? AppearanceService.barOpacity : 1.0)
                        border.width: AppearanceService.isLiquidGlass
                                      ? 1
                                      : ((AppearanceService.barBackgroundMode === "transparent" || !AppearanceService.barBorder) ? 0 : 1.5)
                        border.color: AppearanceService.isLiquidGlass
                                      ? AppearanceService.glassRimSoft
                                      : (AppearanceService.barBackgroundMode === "transparent" ? "transparent" : AppearanceService.barBorderColor)

                        Behavior on color { ColorAnimation { duration: 180 } }
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        Behavior on border.color { ColorAnimation { duration: 180 } }

                        LiquidGlassOverlay {
                            radius: barHull.radius
                            sheenOpacity: 0.14
                            showBorder: false
                        }

                        // Legibility scrim.
                        //
                        // A transparent bar used to sit over the wallpaper,
                        // because reserving its strip pushed every window out
                        // of the way. An autohiding bar reserves nothing, so it
                        // now floats over window content instead -- and white
                        // text over a light application is unreadable.
                        //
                        // This is a fade, not a plate: it is invisible over a
                        // dark background and only asserts itself over a light
                        // one, so the transparent look survives. Tinted with
                        // the palette background, which is the colour the bar's
                        // text was picked to contrast against.
                        Rectangle {
                            anchors.fill: parent
                            z: -1
                            visible: !AppearanceService.isLiquidGlass
                                     && AppearanceService.barBackgroundMode === "transparent"
                                     && AppearanceService.barAutohide !== "none"
                            gradient: Gradient {
                                orientation: barWindow.isVertical ? Gradient.Horizontal
                                                                  : Gradient.Vertical
                                GradientStop {
                                    position: 0.0
                                    color: Qt.alpha(AppearanceService.colBackground,
                                                    AppearanceService.barPosition === "bottom" ? 0.18 : 0.5)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Qt.alpha(AppearanceService.colBackground,
                                                    AppearanceService.barPosition === "bottom" ? 0.5 : 0.18)
                                }
                            }
                        }

                        // Specular highlight line for glass dock
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 1
                            height: 1
                            radius: parent.radius
                            visible: AppearanceService.barBackgroundMode === "glass"
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, 0.15) }
                                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.35) }
                                GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, 0.15) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }
                    }

                    // Horizontal Bar Layout (Top / Bottom)
                    Item {
                        id: horizontalBarContent
                        visible: !barWindow.isVertical
                        // По корпусу, а не по окну. Корпус в режиме острова
                        // ужимается и скругляется, а содержимое оставалось во
                        // всю ширину: крайние значки срезало скруглением —
                        // видно на снимке, первая цифра и значок справа
                        // уходили под закругление.
                        anchors.fill: barHull
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6

                        // Плитки под группами.
                        //
                        // В режиме groups единого корпуса нет: каждая группа
                        // получает свой скруглённый подклад, а между ними
                        // видны обои. Размер берётся с самой группы, а не
                        // задаётся числом, — иначе плитка разъезжается с
                        // содержимым, стоит кому-то показать или спрятать
                        // виджет.
                        Repeater {
                            model: AppearanceService.barShape === "groups"
                                   ? [leftSection, centerTaskbarDock, rightSection]
                                   : []

                            delegate: Rectangle {
                                required property var modelData

                                // Пустая группа плитки не заслуживает: пустой
                                // кружок посреди бара выглядит поломкой.
                                visible: modelData !== null && modelData.visible
                                         && modelData.width > 1
                                z: -1
                                x: modelData ? modelData.x - 9 : 0
                                width: modelData ? modelData.width + 18 : 0
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                radius: {
                                    const r = AppearanceService.barIslandRadius;
                                    return r > 0 ? r : Math.round(height / 2);
                                }
                                color: AppearanceService.isLiquidGlass
                                       ? AppearanceService.glassFill
                                       : (AppearanceService.barBackgroundMode === "transparent"
                                          ? "transparent" : AppearanceService.barBgColor)
                                opacity: AppearanceService.isLiquidGlass
                                         ? 1.0
                                         : (AppearanceService.barBackgroundMode === "glass"
                                            ? AppearanceService.barOpacity : 1.0)
                                border.width: AppearanceService.isLiquidGlass
                                              ? 1
                                              : ((AppearanceService.barBackgroundMode === "transparent"
                                                  || !AppearanceService.barBorder) ? 0 : 1.5)
                                border.color: AppearanceService.isLiquidGlass
                                              ? AppearanceService.glassRimSoft
                                              : AppearanceService.barBorderColor

                                LiquidGlassOverlay {
                                    radius: parent.radius
                                    sheenOpacity: 0.14
                                    showBorder: false
                                }

                                Behavior on x { NumberAnimation { duration: 140 } }
                                Behavior on width { NumberAnimation { duration: 140 } }
                            }
                        }


                        // =============================================================
                        // LEFT SECTION: Workspaces + Global Menus + Active Window Title
                        // =============================================================
                        RowLayout {
                            id: leftSection
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            // 0. Left Centre Trigger: [ Panel Mark ]
                            //
                            // Пара к логотипу на правом краю: тот открывает
                            // быструю панель, этот — левый центр. Оба острова
                            // ничего не рисуют, пока на них не навели, и оба
                            // одинаково узки, чтобы бар читался симметрично.
                            Rectangle {
                                id: leftCenterTrigger
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: 28
                                radius: height / 2
                                color: leftCenterHover.hovered || GlobalService.leftCenterOpen
                                     ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                border.width: 0
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                // Рисованная метка, а не шрифтовой значок: то же,
                                // что и сам центр — карточка во всю высоту и рельс
                                // кнопок вдоль её левого края.
                                Image {
                                    anchors.centerIn: parent
                                    width: barWindow.sz(16)
                                    height: barWindow.sz(16)
                                    sourceSize: Qt.size(48, 48)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: {
                                        const c = encodeURIComponent(AppearanceService.getWidgetTextColor("leftcenter"));
                                        return "data:image/svg+xml;utf8,<svg viewBox=\"0 0 24 24\" xmlns=\"http://www.w3.org/2000/svg\">" +
                                               "<g fill=\"none\" stroke=\"" + c + "\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\">" +
                                               "<rect x=\"2.8\" y=\"4.4\" width=\"18.4\" height=\"15.2\" rx=\"3.6\"/>" +
                                               "<path d=\"M 9.2 4.4 L 9.2 19.6\"/>" +
                                               "</g>" +
                                               "<path d=\"M 9.2 4.4 L 6.4 4.4 A 3.6 3.6 0 0 0 2.8 8.0 L 2.8 16.0 A 3.6 3.6 0 0 0 6.4 19.6 L 9.2 19.6 Z\" fill=\"" + c + "\" fill-opacity=\"0.5\"/>" +
                                               "</svg>";
                                    }
                                }

                                HoverHandler { id: leftCenterHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: GlobalService.toggleLeftCenter()
                                }
                            }

                            // 1. Retro Workspaces Box: [ 1 2 3 4 5 ]
                            Rectangle {
                                id: wsGroup
                                visible: AppearanceService.isModuleEnabled("workspaces")
                                implicitHeight: barWindow.sz(24)
                                implicitWidth: wsRow.implicitWidth + 10
                                // Same group treatment as the readouts on the right:
                                // one container, no outline.
                                radius: height / 2
                                color: AppearanceService.barWidgetFrames ? AppearanceService.barIslandColour : "transparent"
                                border.width: 0

                                /// Размер кружка рабочего стола — одно число на
                                /// всё: на саму кнопку, на бегунок под ней и на
                                /// шаг между ними.
                                ///
                                /// Раньше их было два. Высота кнопки и обе стороны
                                /// бегунка считались через sz(), а ширина кнопки
                                /// стояла голой восемнадцаткой. При баре в 28 точек
                                /// sz(18) = 14, то есть кнопка выходила 18×14 —
                                /// не круг, — а бегунок 14×14 ложился в неё по
                                /// левому краю. Цифра же центрировалась по кнопке,
                                /// и оттого сидела на две точки правее середины
                                /// кружка.
                                readonly property int wsCell: barWindow.sz(18)

                                // The marker slides between workspaces instead of
                                // being repainted on each one, so a switch reads as
                                // a movement rather than two separate blinks.
                                Rectangle {
                                    id: wsMarker
                                    readonly property int current: (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace)
                                        ? Hyprland.focusedWorkspace.id : 1
                                    visible: wsMarker.current >= 1
                                             && wsMarker.current <= AppearanceService.workspacesCount
                                    y: (parent.height - height) / 2
                                    x: wsRow.x + (wsMarker.current - 1) * (wsGroup.wsCell + wsRow.spacing)
                                    width: wsGroup.wsCell
                                    height: wsGroup.wsCell
                                    radius: height / 2
                                    color: Qt.alpha(AppearanceService.colPrimary, 0.85)

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: AppearanceService.anim.normal
                                            easing.type: Easing.Bezier
                                            easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                                        }
                                    }
                                }

                                RowLayout {
                                    id: wsRow
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Repeater {
                                        model: AppearanceService.workspacesCount
                                        delegate: Rectangle {
                                            id: wsBtn
                                            required property int index
                                            readonly property int wsId: index + 1
                                            readonly property bool isCurrent: (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace)
                                                ? (Hyprland.focusedWorkspace.id === wsId)
                                                : (wsId === 1)

                                            implicitWidth: wsGroup.wsCell
                                            implicitHeight: wsGroup.wsCell
                                            radius: height / 2
                                            // The active one is painted by the
                                            // sliding marker behind this row.
                                            color: (!wsBtn.isCurrent && wsHover.hovered)
                                                ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                                : "transparent"
                                            border.width: 0

                                            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: wsBtn.wsId
                                                font.family: AppearanceService.fontFamilyMono
                                                font.pixelSize: 11
                                                font.weight: wsBtn.isCurrent ? Font.DemiBold : Font.Medium
                                                color: wsBtn.isCurrent ? AppearanceService.colOnPrimary
                                                                       : AppearanceService.colOnSurfaceVariant
                                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                            }

                                            HoverHandler { id: wsHover }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsBtn.wsId + " })")
                                            }
                                        }
                                    }
                                }
                            }

                            // Vertical divider (Hidden)
                            Rectangle {
                                visible: false
                                Layout.leftMargin: 2
                                Layout.rightMargin: 2
                                implicitWidth: 1
                                implicitHeight: barWindow.sz(14)
                                color: AppearanceService.colOutlineVariant
                            }

                            // Global Menus: Files, Window, Shortcuts, Info
                            //
                            // Своя капсула, как у рабочих столов слева и у ряда
                            // показаний справа. Раньше группа меню была
                            // единственной без подклада: на баре выходило, что
                            // половина залита, половина прозрачна, и настройка
                            // «рамки виджетов» выглядела работающей через раз.
                            Item {
                                id: menuCluster
                                visible: !barWindow.isVertical && AppearanceService.isModuleEnabled("menus")
                                implicitWidth: menuRow.implicitWidth
                                implicitHeight: barWindow.sz(24)

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.leftMargin: -6
                                    anchors.rightMargin: -6
                                    radius: height / 2
                                    color: AppearanceService.barWidgetFrames
                                           ? AppearanceService.barIslandColour : "transparent"
                                    border.width: 0
                                    z: -1
                                }

                            RowLayout {
                                id: menuRow
                                anchors.centerIn: parent
                                spacing: 4
                                FilesMenu     { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                WindowMenu    { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                ShortcutsMenu { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                InfoMenu      { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                TasksMenu     { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("tasks") }
                                AudioMenu     { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("audiobook") }
                                AmbientMenu   { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("ambient") }
                                VideoMenu     { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("video") }
                                CompanionMenu { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("companion") }
                            }
                            }

                            // Vertical divider (Hidden)
                            Rectangle {
                                visible: false
                                Layout.leftMargin: 2
                                Layout.rightMargin: 2
                                implicitWidth: 1
                                implicitHeight: barWindow.sz(14)
                                color: AppearanceService.colOutlineVariant
                            }

                            // Window title capsule badge
                            Rectangle {
                                id: winTitleCapsule
                                visible: AppearanceService.isModuleEnabled("windowTitle") && barWindow.formattedWindowTitle !== ""
                                implicitHeight: barWindow.sz(22)
                                readonly property real availableTitleWidth: {
                                    const dockLeft = centerTaskbarDock.visible ? (horizontalBarContent.width / 2 - centerTaskbarDock.implicitWidth / 2) : (rightSection.x > 0 ? rightSection.x : horizontalBarContent.width);
                                    if (dockLeft <= 0) return AppearanceService.barWindowTitleWidth || 280;
                                    const titleStart = leftSection.x + winTitleCapsule.x;
                                    const space = dockLeft - titleStart - 12;
                                    return space > 20 ? space : 20;
                                }
                                implicitWidth: Math.min(winTitleText.implicitWidth + 12, availableTitleWidth)
                                // The focused window's name is a label, not a
                                // control: boxing it made the bar's one piece of
                                // running text look like another button.
                                radius: height / 2
                                color: "transparent"
                                border.width: 0
                                clip: true

                                Text {
                                    id: winTitleText
                                    anchors.centerIn: parent
                                    text: barWindow.formattedWindowTitle
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    // Regular weight, and dimmer than the menu:
                                    // it says what is focused, it is not asking
                                    // to be read first.
                                    font.weight: Font.Normal
                                    color: AppearanceService.colOnSurfaceVariant
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 8)
                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                }
                            }
                        }

                        // =============================================================
                        // CENTER: Windows 11-Style Centered Taskbar Dock (FIXED TO ABSOLUTE CENTER)
                        // =============================================================
                        // Капсула под доком — третья и последняя. Теперь подклад
                        // получают все три группы бара, и «рамки виджетов»
                        // означают одно и то же в любой его части.
                        Rectangle {
                            visible: AppearanceService.barWidgetFrames
                                     && centerTaskbarDock.visible && centerTaskbarDock.width > 1
                            anchors.horizontalCenter: centerTaskbarDock.horizontalCenter
                            anchors.verticalCenter: centerTaskbarDock.verticalCenter
                            width: centerTaskbarDock.width + 12
                            height: barWindow.sz(24)
                            radius: height / 2
                            color: AppearanceService.barIslandColour
                            border.width: 0
                            z: -1
                        }

                        RowLayout {
                            id: centerTaskbarDock
                            visible: AppearanceService.isModuleEnabled("pinnedApps") && (AppearanceService.barShowTaskView || AppearanceService.barShowRunningApps || AppearanceService.barShowPinnedApps)
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            width: implicitWidth
                            spacing: 3

                            // ---- сколько места доку вообще можно занять ----
                            //
                            // Три группы бара привязаны независимо: левая к
                            // левому краю, док к центру экрана, правая к
                            // правому. Ширину никто не ограничивал, и при
                            // нехватке места они просто наезжали друг на друга.
                            // Заголовок окна от этого уже защищён — считает
                            // зазор и режет себя; здесь то же самое для дока.
                            //
                            // Док центрирован, поэтому ему доступен удвоенный
                            // МЕНЬШИЙ из двух зазоров: вырасти в одну сторону,
                            // не вырастая в другую, он не может.
                            //
                            // Слева меряем до НАЧАЛА заголовка, а не до его
                            // конца: заголовок сам ужимается по ширине дока, и
                            // мерить его ширину отсюда значило бы завести
                            // круговую зависимость.
                            readonly property real budget: {
                                const w = horizontalBarContent.width;
                                if (w <= 0)
                                    return 0;
                                const leftEdge  = leftSection.x + winTitleCapsule.x + 24;
                                const rightEdge = (rightSection.x > 0 ? rightSection.x : w) - 8;
                                const half = Math.min(w / 2 - leftEdge, rightEdge - w / 2);
                                return Math.max(0, half * 2);
                            }

                            readonly property real appSlot:
                                (AppearanceService.barDockRoundIcons ? 26 : 34) + centerTaskbarDock.spacing
                            readonly property real overflowSlot: 30 + centerTaskbarDock.spacing

                            /// Сколько иконок влезает. Если влезают не все —
                            /// из бюджета вычитается ещё и счётчик остатка:
                            /// показать «+3» важнее, чем впихнуть третью
                            /// иконку и умолчать про остальные.
                            readonly property int maxApps: {
                                const total = (barWindow.taskbarItems || []).length;
                                if (total === 0)
                                    return 0;

                                // Пока бар не разложился, ширина нулевая и
                                // бюджет выходит нулевым. Резать по нему — это
                                // мигание «+N» на каждом запуске: до того как
                                // место известно, не прячем ничего.
                                if (centerTaskbarDock.budget <= 0)
                                    return total;

                                const fixed = (taskViewBtn.visible ? taskViewBtn.implicitWidth + centerTaskbarDock.spacing : 0)
                                            + (searchBtn.visible ? searchBtn.implicitWidth + centerTaskbarDock.spacing : 0);

                                const room = centerTaskbarDock.budget - fixed;
                                const fits = Math.floor(room / centerTaskbarDock.appSlot);
                                if (fits >= total)
                                    return total;

                                return Math.max(0, Math.floor((room - centerTaskbarDock.overflowSlot)
                                                              / centerTaskbarDock.appSlot));
                            }

                            readonly property var shownItems: {
                                const all = barWindow.taskbarItems || [];
                                return centerTaskbarDock.maxApps >= all.length
                                    ? all
                                    : all.slice(0, centerTaskbarDock.maxApps);
                            }

                            readonly property var hiddenItems: {
                                const all = barWindow.taskbarItems || [];
                                return centerTaskbarDock.maxApps >= all.length
                                    ? []
                                    : all.slice(centerTaskbarDock.maxApps);
                            }

                            readonly property int hiddenCount: centerTaskbarDock.hiddenItems.length

                            // 1. Task View / Window Switcher Button
                            Rectangle {
                                id: taskViewBtn
                                visible: AppearanceService.barShowTaskView
                                implicitWidth: 22
                                implicitHeight: barWindow.sz(26)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                // Same rule as the dock beside it: nothing at rest,
                                // a fill under the pointer, accent while the
                                // overview it opens is up.
                                color: {
                                    if (GlobalService.overviewOpen) return Qt.alpha(AppearanceService.colPrimary, 0.22);
                                    if (taskViewHover.hovered) return Qt.alpha(AppearanceService.colOnSurface, 0.12);
                                    return "transparent";
                                }
                                border.width: 0

                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    // Two windows overlapping -- the mark
                                    // Windows puts on task view. Chosen by
                                    // rendering the candidates at this exact
                                    // size: most "obvious" code points turn out
                                    // to be a bell, a pencil or a digit.
                                    text: ""
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 13
                                    color: GlobalService.overviewOpen ? AppearanceService.colPrimary
                                                                      : AppearanceService.colOnSurfaceVariant
                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                }

                                // Active Indicator Pill
                                Rectangle {
                                    visible: GlobalService.overviewOpen
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitHeight: 2
                                    implicitWidth: 16
                                    radius: 1
                                    color: AppearanceService.barWidgetTextColor

                                    Behavior on implicitWidth {
                                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                                    }
                                }

                                HoverHandler { id: taskViewHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (GlobalService.overviewOpen) {
                                             GlobalService.closeOverview();
                                        } else {
                                             GlobalService.openOverview();
                                        }
                                    }
                                }
                            }

                            // 1b. Search: a magnifier, the way Windows puts one
                            // next to task view. The launcher itself is Quasar's
                            // -- this runs the very command SUPER+Space runs, so
                            // there is one search to maintain, not two.
                            Rectangle {
                                id: searchBtn
                                Layout.leftMargin: -4
                                implicitWidth: 22
                                implicitHeight: barWindow.sz(26)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: searchHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                                           : "transparent"
                                border.width: 0

                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf002"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 13
                                    color: AppearanceService.colOnSurfaceVariant
                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                }

                                HoverHandler { id: searchHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached([
                                        Quickshell.env("HOME") + "/.local/bin/launch_quasar.sh"
                                    ])
                                }
                            }

                            // Vertical divider between Task View and Dock Apps (Hidden)
                            Rectangle {
                                visible: false
                                Layout.leftMargin: 2
                                Layout.rightMargin: 2
                                implicitWidth: 1
                                implicitHeight: barWindow.sz(16)
                                color: Qt.alpha(AppearanceService.barWidgetBorderColor, 0.5)
                            }

                            // 2. Running and Pinned App Icons
                            Repeater {
                                model: centerTaskbarDock.shownItems
                                delegate: Rectangle {
                                    id: appDockBtn
                                    required property var modelData

                                    readonly property bool isRunning: Boolean(modelData.isRunning)
                                    readonly property bool isPinned: Boolean(modelData.isPinned)
                                    readonly property string clientAddr: String(modelData.address || "")
                                    readonly property bool isActiveWindow: isRunning && (
                                        (clientAddr !== "" && clientAddr === barWindow.activeWindowAddress) ||
                                        (modelData.clientClass && modelData.clientClass === barWindow.rawClass)
                                    )
                                    property bool menuOpen: false
                                    onMenuOpenChanged: {
                                        if (menuOpen) barWindow.openDockMenusCount++;
                                        else barWindow.openDockMenusCount = Math.max(0, barWindow.openDockMenusCount - 1);
                                    }

                                    implicitWidth: AppearanceService.barDockRoundIcons ? 26 : 34
                                    implicitHeight: barWindow.sz(26)
                                    radius: AppearanceService.barDockRoundIcons ? 13 : ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                    color: {
                                        if (isActiveWindow) return AppearanceService.getWidgetActiveColor("dock");
                                        if (dockBtnHover.hovered) return AppearanceService.getWidgetHoverColor("dock");
                                        return AppearanceService.getWidgetColor("dock");
                                    }
                                    // No outline: an application icon already has
                                    // its own silhouette, and a row of seven
                                    // bordered squares reads as a fence. The fill
                                    // under it carries hover and focus instead.
                                    border.width: 0

                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                    readonly property string iconResolved: barWindow.getTaskbarAppIcon(modelData.appId, modelData.clientClass)

                                    Item {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                        // The indicator needs a band of its own:
                                        // centred, the icon sat on top of it.
                                        anchors.verticalCenterOffset: appDockBtn.isRunning ? -3 : 0
                                        Behavior on anchors.verticalCenterOffset {
                                            NumberAnimation { duration: AppearanceService.anim.normal }
                                        }
                                        scale: dockBtnHover.hovered ? 1.12 : 1.0
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: AppearanceService.anim.normal
                                                easing.type: Easing.Bezier
                                                easing.bezierCurve: AppearanceService.anim.springCurve
                                            }
                                        }
                                        width: barWindow.sz(20)
                                        height: barWindow.sz(20)

                                        Image {
                                            id: appDockIcon
                                            anchors.fill: parent
                                            source: appDockBtn.iconResolved
                                            fillMode: Image.PreserveAspectFit
                                            visible: status === Image.Ready && appDockBtn.iconResolved !== ""
                                            asynchronous: true
                                        }

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            visible: !appDockIcon.visible || appDockIcon.status !== Image.Ready || appDockBtn.iconResolved === ""
                                            iconSize: barWindow.sz(16)
                                            text: barWindow.getTaskbarMaterialSymbol(modelData.appId, modelData.clientClass)
                                            color: AppearanceService.barWidgetTextColor
                                        }
                                    }

                                    // Running Indicator Pill
                                    Rectangle {
                                        visible: appDockBtn.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 1
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        implicitHeight: 3
                                        implicitWidth: appDockBtn.isActiveWindow ? (AppearanceService.barDockRoundIcons ? 12 : 18) : (AppearanceService.barDockRoundIcons ? 4 : 6)
                                        radius: height / 2
                                        // Accent means focused, muted means merely open: the
                                        // indicator answers "which one am I typing into"
                                        // without having to be read.
                                        color: appDockBtn.isActiveWindow ? AppearanceService.colPrimary
                                                                    : AppearanceService.colOnSurfaceVariant

                                        Behavior on implicitWidth {
                                            NumberAnimation {
                                                duration: AppearanceService.anim.normal
                                                easing.type: Easing.Bezier
                                                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                                            }
                                        }
                                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                    }

                                    // Direct left-click Pin Badge on Hover (for unpinned running apps)
                                    Rectangle {
                                        visible: dockBtnHover.hovered && appDockBtn.isRunning && !appDockBtn.isPinned
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 1
                                        width: barWindow.sz(12)
                                        height: barWindow.sz(12)
                                        radius: 6
                                        color: pinBadgeMouse.containsMouse ? AppearanceService.colPrimary : Qt.rgba(0, 0, 0, 0.75)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.5)
                                        z: 10

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            iconSize: barWindow.sz(8)
                                            text: "keep"
                                            color: pinBadgeMouse.containsMouse ? AppearanceService.colOnPrimary : AppearanceService.colOnSurface
                                        }

                                        MouseArea {
                                            id: pinBadgeMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                AppearanceService.pinApp(appDockBtn.modelData.appId || appDockBtn.modelData.clientClass);
                                            }
                                        }
                                    }

                                    HoverHandler { id: dockBtnHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.RightButton) {
                                                appDockBtn.menuOpen = !appDockBtn.menuOpen;
                                                return;
                                            }
                                            if (appDockBtn.isRunning && appDockBtn.clientAddr) {
                                                let wsId = appDockBtn.modelData.workspaceId || 0;
                                                AppearanceService.activateWindow(appDockBtn.clientAddr, wsId);
                                            } else {
                                                AppearanceService.launchApp(appDockBtn.modelData.appId, appDockBtn.modelData.clientClass);
                                            }
                                        }
                                    }

                                    PopupCard {
                                        anchorItem: appDockBtn
                                        weldable: true
                                        open: appDockBtn.menuOpen
                                        cardWidth: 210
                                        onDismissed: appDockBtn.menuOpen = false

                                        content: [
                                            MenuItemRow {
                                                icon: appDockBtn.isPinned ? "keep_off" : "keep"
                                                label: appDockBtn.isPinned ? LocaleService.t("dock.unpin", "Unpin from taskbar") : LocaleService.t("dock.pin", "Pin to taskbar")
                                                strong: true
                                                accent: AppearanceService.colPrimary
                                                onTriggered: {
                                                    appDockBtn.menuOpen = false;
                                                    AppearanceService.togglePinApp(appDockBtn.modelData.appId || appDockBtn.modelData.clientClass);
                                                }
                                            },
                                            MenuItemRow {
                                                visible: appDockBtn.isRunning
                                                icon: "close"
                                                label: LocaleService.t("dock.close", "Close window")
                                                onTriggered: {
                                                    appDockBtn.menuOpen = false;
                                                    if (appDockBtn.clientAddr) {
                                                        Hyprland.dispatch("hl.dsp.window.close({ window = \"address:" + appDockBtn.clientAddr + "\" })");
                                                    }
                                                }
                                            }
                                        ]
                                    }
                                }
                            }

                            // Остаток, не влезший в бюджет. Молча прятать
                            // иконки нельзя: пропавшее окно выглядит как
                            // потерянное окно. Счётчик говорит, сколько их, и
                            // ведёт туда, где они все видны.
                            Rectangle {
                                id: overflowChip
                                visible: centerTaskbarDock.hiddenCount > 0
                                implicitWidth: 30
                                implicitHeight: barWindow.sz(26)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: overflowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                                             : "transparent"
                                border.width: 0

                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "+" + centerTaskbarDock.hiddenCount
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: Qt.alpha(AppearanceService.colOnSurface, 0.75)
                                }

                                property bool menuOpen: false
                                // Бар на автоскрытии уезжает, когда мышь уходит.
                                // Тот же счётчик, что держит открытое меню иконки,
                                // держит и этот список.
                                onMenuOpenChanged: {
                                    if (menuOpen) barWindow.openDockMenusCount++;
                                    else barWindow.openDockMenusCount = Math.max(0, barWindow.openDockMenusCount - 1);
                                }

                                // Список закрывается сам, когда прятать стало
                                // нечего: иначе он остался бы висеть пустым.
                                onVisibleChanged: if (!visible) menuOpen = false

                                HoverHandler { id: overflowHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: overflowChip.menuOpen = !overflowChip.menuOpen
                                }

                                // Не overview, а те самые иконки, что не влезли:
                                // тот же ряд, просто перенесённый строкой ниже.
                                // Подписей нет намеренно — в доке их тоже нет, и
                                // список с названиями читался бы как другое меню,
                                // а не как продолжение дока.
                                PopupCard {
                                    id: overflowPopup
                                    anchorItem: overflowChip
                                    weldable: true
                                    open: overflowChip.menuOpen
                                    onDismissed: overflowChip.menuOpen = false

                                    // Карточка висит по центру кнопки «+N», а не
                                    // свисает из-под её левого края: ряд иконок —
                                    // продолжение центрированного дока, и свисать
                                    // ему вбок не с чего.
                                    centred: true

                                    readonly property real slot: AppearanceService.barDockRoundIcons ? 26 : 34
                                    cardPadding: 8
                                    // cardWidth — ширина ВСЕЙ карточки: contentCol
                                    // получает cardWidth минус два отступа. Забыть
                                    // их здесь значит обрезать ряд ровно на эти
                                    // 16 пикселей, что и случилось в первый раз.
                                    cardWidth: centerTaskbarDock.hiddenCount * overflowPopup.slot
                                             + Math.max(0, centerTaskbarDock.hiddenCount - 1) * 5
                                             + overflowPopup.cardPadding * 2

                                    content: [
                                        RowLayout {
                                            spacing: 5

                                            Repeater {
                                                model: centerTaskbarDock.hiddenItems

                                                delegate: Rectangle {
                                                    id: spillBtn
                                                    required property var modelData

                                                    readonly property string clientAddr: String(modelData.address || "")
                                                    readonly property bool isRunning: Boolean(modelData.isRunning)
                                                    readonly property string iconResolved:
                                                        barWindow.getTaskbarAppIcon(modelData.appId, modelData.clientClass)

                                                    implicitWidth: overflowPopup.slot
                                                    implicitHeight: barWindow.sz(26)
                                                    radius: AppearanceService.barDockRoundIcons
                                                        ? 13
                                                        : ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                                    color: spillHover.hovered ? AppearanceService.getWidgetHoverColor("dock")
                                                                              : AppearanceService.getWidgetColor("dock")
                                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                                    Item {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        anchors.verticalCenterOffset: spillBtn.isRunning ? -3 : 0
                                                        width: barWindow.sz(20)
                                                        height: barWindow.sz(20)
                                                        scale: spillHover.hovered ? 1.12 : 1.0
                                                        Behavior on scale {
                                                            NumberAnimation {
                                                                duration: AppearanceService.anim.normal
                                                                easing.type: Easing.Bezier
                                                                easing.bezierCurve: AppearanceService.anim.springCurve
                                                            }
                                                        }

                                                        Image {
                                                            id: spillIcon
                                                            anchors.fill: parent
                                                            source: spillBtn.iconResolved
                                                            fillMode: Image.PreserveAspectFit
                                                            visible: status === Image.Ready && spillBtn.iconResolved !== ""
                                                            asynchronous: true
                                                        }

                                                        MaterialSymbol {
                                                            anchors.centerIn: parent
                                                            visible: !spillIcon.visible
                                                            iconSize: barWindow.sz(16)
                                                            text: barWindow.getTaskbarMaterialSymbol(spillBtn.modelData.appId,
                                                                                                     spillBtn.modelData.clientClass)
                                                            color: AppearanceService.barWidgetTextColor
                                                        }
                                                    }

                                                    // Та же полоска, что у иконок в доке: без неё
                                                    // не отличить запущенное окно от ярлыка.
                                                    Rectangle {
                                                        visible: spillBtn.isRunning
                                                        anchors.bottom: parent.bottom
                                                        anchors.bottomMargin: 1
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        implicitHeight: 3
                                                        implicitWidth: AppearanceService.barDockRoundIcons ? 4 : 6
                                                        radius: height / 2
                                                        color: AppearanceService.colOnSurfaceVariant
                                                    }

                                                    HoverHandler { id: spillHover }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            overflowChip.menuOpen = false;
                                                            if (spillBtn.isRunning && spillBtn.clientAddr)
                                                                AppearanceService.activateWindow(spillBtn.clientAddr,
                                                                                                 spillBtn.modelData.workspaceId || 0);
                                                            else
                                                                AppearanceService.launchApp(spillBtn.modelData.appId,
                                                                                            spillBtn.modelData.clientClass);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    ]
                                }
                            }

                        }

                        // =============================================================
                        // RIGHT SECTION: Media Progress Bar + Authentic Capsule Row
                        // =============================================================
                        // Frames on means one container around the group, not one
                        // around each readout: a row of eleven capsules reads as a
                        // fence, and the numbers inside it stop being a sentence.
                        Rectangle {
                            visible: AppearanceService.barWidgetFrames && rightSection.width > 0
                            anchors.right: rightSection.right
                            anchors.rightMargin: -6
                            anchors.verticalCenter: rightSection.verticalCenter
                            width: rightSection.width + 12
                            height: barWindow.sz(24)
                            radius: height / 2
                            color: AppearanceService.barIslandColour
                            border.width: 0
                            z: -1
                        }

                        RowLayout {
                            id: rightSection
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            // Now playing: title and real progress.
                            //
                            // This was a fixed 120px capsule with an 80px line
                            // painted in the middle of it -- the same picture
                            // whatever was playing and however far in it was.
                            Item {
                                id: mediaPill
                                visible: AppearanceService.isModuleEnabled("media")
                                         && (typeof MprisService !== "undefined" && MprisService.hasPlayer)
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: mediaRow.implicitWidth + 12

                                readonly property real progress: (typeof MprisService !== "undefined"
                                    && MprisService.length > 0)
                                    ? Math.max(0, Math.min(1, MprisService.position / MprisService.length))
                                    : 0

                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: mediaHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                                              : "transparent"
                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                }

                                RowLayout {
                                    id: mediaRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    // Прогресс — кольцом вокруг значка, а не линией
                                    // под текстом.
                                    //
                                    // Линия лежала впритык под буквами и кончалась
                                    // там, где кончилась прослушанная часть, — то
                                    // есть посреди слова. Читалась она как
                                    // подчёркнутая ссылка, оборванная на полуслове.
                                    // Кольцо вокруг «пауза/играть» говорит сразу
                                    // обе вещи: это плеер, и вот сколько прошло.
                                    Item {
                                        id: mediaRing
                                        Layout.alignment: Qt.AlignVCenter
                                        implicitWidth: barWindow.sz(17)
                                        implicitHeight: barWindow.sz(17)

                                        readonly property real r: width / 2 - 1.2
                                        readonly property color ink: AppearanceService.getWidgetTextColor("media")

                                        Shape {
                                            anchors.fill: parent
                                            preferredRendererType: Shape.CurveRenderer

                                            // Дорожка — весь круг, едва заметная.
                                            ShapePath {
                                                strokeColor: Qt.alpha(mediaRing.ink, 0.22)
                                                strokeWidth: 1.6
                                                fillColor: "transparent"
                                                capStyle: ShapePath.RoundCap
                                                PathAngleArc {
                                                    centerX: mediaRing.width / 2
                                                    centerY: mediaRing.height / 2
                                                    radiusX: mediaRing.r
                                                    radiusY: mediaRing.r
                                                    startAngle: 0
                                                    sweepAngle: 360
                                                }
                                            }

                                            // Пройденное — от полудня по часовой.
                                            ShapePath {
                                                strokeColor: AppearanceService.colPrimary
                                                strokeWidth: 1.6
                                                fillColor: "transparent"
                                                capStyle: ShapePath.RoundCap
                                                PathAngleArc {
                                                    centerX: mediaRing.width / 2
                                                    centerY: mediaRing.height / 2
                                                    radiusX: mediaRing.r
                                                    radiusY: mediaRing.r
                                                    startAngle: -90
                                                    sweepAngle: 360 * mediaPill.progress
                                                    Behavior on sweepAngle {
                                                        NumberAnimation { duration: AppearanceService.anim.slow }
                                                    }
                                                }
                                            }
                                        }

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            // Треугольник «играть» визуально легче
                                            // двух полос паузы — сдвигаем его на
                                            // полточки, чтобы в кольце он стоял
                                            // по центру тяжести, а не по рамке.
                                            anchors.horizontalCenterOffset: MprisService.isPlaying ? 0 : 0.5
                                            iconSize: barWindow.sz(11)
                                            text: MprisService.isPlaying ? "pause" : "play_arrow"
                                            color: MprisService.isPlaying ? AppearanceService.colPrimary
                                                                          : mediaRing.ink
                                            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                        }
                                    }

                                    // Заголовок растворяется к краю, а не рубится.
                                    //
                                    // Заголовки роликов длинные, и «…» ставилось
                                    // посреди слова: «Арман Царукян дал п…».
                                    // Мягкий спад последних символов говорит
                                    // «дальше есть ещё» и не оставляет обрубка.
                                    // Слой включается только когда текст правда
                                    // не влезает — короткому ничего не мешает.
                                    Item {
                                        id: titleClip
                                        Layout.alignment: Qt.AlignVCenter
                                        readonly property int limit: 150
                                        readonly property bool truncated: titleText.implicitWidth > titleClip.limit
                                        implicitWidth: Math.min(titleText.implicitWidth, titleClip.limit)
                                        implicitHeight: titleText.implicitHeight
                                        clip: true

                                        Text {
                                            id: titleText
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: MprisService.trackTitle
                                            font.family: AppearanceService.fontFamily
                                            font.pixelSize: 11
                                            // Тот же цвет, что у соседних показаний,
                                            // а не свой: иначе плеер выпадал из
                                            // строки, как чужой виджет.
                                            color: AppearanceService.getWidgetTextColor("media")
                                        }

                                        layer.enabled: titleClip.truncated
                                        layer.effect: MultiEffect {
                                            maskEnabled: true
                                            maskSource: titleFade
                                            maskThresholdMin: 0.0
                                            maskSpreadAtMin: 1.0
                                        }
                                    }

                                    Item {
                                        id: titleFade
                                        width: titleClip.width
                                        height: titleClip.height
                                        visible: false
                                        layer.enabled: true
                                        Rectangle {
                                            anchors.fill: parent
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0;  color: "white" }
                                                GradientStop { position: 0.72; color: "white" }
                                                GradientStop { position: 1.0;  color: "transparent" }
                                            }
                                        }
                                    }
                                }

                                HoverHandler { id: mediaHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    onClicked: function(mouse) {
                                        if (typeof MprisService === "undefined") return;
                                        if (mouse.button === Qt.MiddleButton) MprisService.next();
                                        else MprisService.playPause();
                                    }
                                    onWheel: (wheel) => {
                                        if (typeof MprisService === "undefined") return;
                                        if (wheel.angleDelta.y > 0) MprisService.next();
                                        else MprisService.previous();
                                    }
                                }
                            }

                            // Date Capsule: Fri, 4 Sep
                            Rectangle {
                                id: dateReadout
                                visible: AppearanceService.isModuleEnabled("telemetry")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: dateLabel.implicitWidth + 12
                                radius: height / 2
                                color: dateHover.hovered || dateReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                border.width: 0
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:date", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: dateHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:date", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: dateReadout.everPopped
                                    sourceComponent: CalendarPopover {
                                        anchorItem: dateReadout
                                        open: dateReadout.popped
                                        onDismissed: MenuBarService.close("readout:date", barWindow.screenName)
                                    }
                                }

                                Text {
                                    id: dateLabel
                                    anchors.centerIn: parent
                                    text: LocaleService.formatDate(new Date(), "ddd, d MMM")
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("date")
                                }

                                Timer {
                                    interval: 10000
                                    running: true
                                    repeat: true
                                    onTriggered: dateLabel.text = LocaleService.formatDate(new Date(), "ddd, d MMM")
                                }
                            }

                            // 1. Clock Capsule: 04:10
                            Rectangle {
                                id: clockReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:clock", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: clockReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:clock", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: clockReadout.everPopped
                                    sourceComponent: ClockPopover {
                                        anchorItem: clockReadout
                                        open: clockReadout.popped
                                        onDismissed: MenuBarService.close("readout:clock", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("clock")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: clockLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: clockReadoutHover.hovered || clockReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: clockLabel
                                    anchors.centerIn: parent
                                    text: Qt.formatTime(new Date(), "hh:mm")
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("clock")
                                }

                                Timer {
                                    interval: 1000
                                    running: true
                                    repeat: true
                                    onTriggered: clockLabel.text = Qt.formatTime(new Date(), "hh:mm")
                                }
                            }

                            // 2. CPU Capsule: 3% 
                            Rectangle {
                                id: cpuReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:cpu", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: cpuReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:cpu", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: cpuReadout.everPopped
                                    sourceComponent: CpuPopover {
                                        anchorItem: cpuReadout
                                        open: cpuReadout.popped
                                        onDismissed: MenuBarService.close("readout:cpu", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("cpu")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: cpuLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: cpuReadoutHover.hovered || cpuReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: cpuLabel
                                    anchors.centerIn: parent
                                    text: (SystemMonitorService.cpuPercent) + "% "
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("cpu")
                                }
                            }

                            // 3. Temp Capsule: 56°C 
                            Rectangle {
                                id: tempReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:temp", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: tempReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:temp", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: tempReadout.everPopped
                                    sourceComponent: TemperaturePopover {
                                        anchorItem: tempReadout
                                        open: tempReadout.popped
                                        onDismissed: MenuBarService.close("readout:temp", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("temp")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: tempLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: tempReadoutHover.hovered || tempReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: tempLabel
                                    anchors.centerIn: parent
                                    text: (barWindow.sharedTemp > 0 ? barWindow.sharedTemp : "--") + "°C "
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("temp")
                                }
                            }

                            // 4. Memory Capsule: 22% 
                            Rectangle {
                                id: ramReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:ram", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: ramReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:ram", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: ramReadout.everPopped
                                    sourceComponent: MemoryPopover {
                                        anchorItem: ramReadout
                                        open: ramReadout.popped
                                        onDismissed: MenuBarService.close("readout:ram", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("ram")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: memLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: ramReadoutHover.hovered || ramReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: memLabel
                                    anchors.centerIn: parent
                                    text: (SystemMonitorService.memPercent) + "% "
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("ram")
                                }
                            }

                            // 5. Swap/Disk Capsule: 8% 󰍛
                            Rectangle {
                                id: swapReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:swap", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: swapReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:swap", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: swapReadout.everPopped
                                    sourceComponent: SwapPopover {
                                        anchorItem: swapReadout
                                        open: swapReadout.popped
                                        onDismissed: MenuBarService.close("readout:swap", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("swap")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: swapLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: swapReadoutHover.hovered || swapReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: swapLabel
                                    anchors.centerIn: parent
                                    text: (SystemMonitorService.swapPercent || 8) + "% 󰍛"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("swap")
                                }
                            }

                            // 6. Volume Capsule: 79% 󰕾
                            Rectangle {
                                id: volumeReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:volume", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: volumeReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:volume", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: volumeReadout.everPopped
                                    sourceComponent: VolumePopover {
                                        anchorItem: volumeReadout
                                        open: volumeReadout.popped
                                        onDismissed: MenuBarService.close("readout:volume", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("volume")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: volLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: volumeReadoutHover.hovered || volumeReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: volLabel
                                    anchors.centerIn: parent
                                    readonly property int volPct: (typeof AudioService !== "undefined") ? Math.round(AudioService.volume * 100) : 50
                                    text: volPct + "% " + ((typeof AudioService !== "undefined" && AudioService.muted) ? "󰝟" : "󰕾")
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("volume")
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                         if (typeof AudioService !== "undefined") AudioService.toggleMute();
                                    }
                                    onWheel: (wheel) => {
                                        if (typeof AudioService === "undefined") return;
                                        if (wheel.angleDelta.y > 0) AudioService.incrementVolume(0.02);
                                        else if (wheel.angleDelta.y < 0) AudioService.decrementVolume(0.02);
                                    }
                                }
                            }

                            // 7. Network Speed Capsule: 200.2kB/s 󰕒
                            Rectangle {
                                id: networkReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:network", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: networkReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:network", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: networkReadout.everPopped
                                    sourceComponent: NetworkPopover {
                                        anchorItem: networkReadout
                                        open: networkReadout.popped
                                        onDismissed: MenuBarService.close("readout:network", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("network")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: netSpeedLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: networkReadoutHover.hovered || networkReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: netSpeedLabel
                                    anchors.centerIn: parent
                                    text: barWindow.sharedNetSpeed + " 󰕒"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("network")
                                }
                            }

                            // 8. Brightness Capsule: 100% 󰖨
                            Rectangle {
                                id: brightnessReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:brightness", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: brightnessReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:brightness", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: brightnessReadout.everPopped
                                    sourceComponent: BrightnessPopover {
                                        anchorItem: brightnessReadout
                                        open: brightnessReadout.popped
                                        onDismissed: MenuBarService.close("readout:brightness", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("brightness")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: brightLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: brightnessReadoutHover.hovered || brightnessReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: brightLabel
                                    anchors.centerIn: parent
                                    readonly property int brPct: (typeof BrightnessService !== "undefined") ? Math.round(BrightnessService.screenBrightness * 100) : 100
                                    text: brPct + "% 󰖨"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("brightness")
                                }

                                MouseArea {
                                    // Wheel only: taking the buttons as well
                                    // would swallow the press that opens the
                                    // card. Scrolling a side bar to change
                                    // brightness is worth keeping.
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    onWheel: (wheel) => {
                                        if (typeof BrightnessService === "undefined") return;
                                        if (wheel.angleDelta.y > 0) BrightnessService.incrementScreenBrightness(0.05);
                                        else if (wheel.angleDelta.y < 0) BrightnessService.decrementScreenBrightness(0.05);
                                    }
                                }
                            }

                            // 9. Battery Capsule: 100% 󰁹
                            Rectangle {
                                id: batteryReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:battery", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: batteryReadoutHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:battery", barWindow.screenName) }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: batteryReadout.everPopped
                                    sourceComponent: BatteryPopover {
                                        anchorItem: batteryReadout
                                        open: batteryReadout.popped
                                        onDismissed: MenuBarService.close("readout:battery", barWindow.screenName)
                                    }
                                }
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("battery")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: batLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: batteryReadoutHover.hovered || batteryReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                Text {
                                    id: batLabel
                                    anchors.centerIn: parent
                                    text: barWindow.sharedBat + "% 󰁹"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("battery")
                                }
                            }

                            // 9.5. Keyboard Layout Capsule: EN / RU
                            Rectangle {
                                id: keyboardReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:keyboard", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: keyboardReadoutHover; cursorShape: Qt.PointingHandCursor }

                                // Built the first time it is asked for. Eleven popup windows
                                // created at startup and never opened cost ten percent of a
                                // core between them, for nothing anyone had looked at.
                                Loader {
                                    active: keyboardReadout.everPopped
                                    sourceComponent: KeyboardPopover {
                                        anchorItem: keyboardReadout
                                        open: keyboardReadout.popped
                                        onDismissed: MenuBarService.close("readout:keyboard", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: kbdLabel.implicitWidth + 12
                                radius: height / 2
                                // Part of the readout group, not a capsule of its own.
                                color: keyboardReadoutHover.hovered || keyboardReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                border.width: 0
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                Text {
                                    id: kbdLabel
                                    anchors.centerIn: parent
                                    text: barWindow.currentLayoutShort + " 󰌌"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("keyboard")
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    onClicked: function(mouse) {
                                        // Left opens the layout list, middle
                                        // cycles the way the bar always has,
                                        // right jumps to the settings page.
                                        if (mouse.button === Qt.RightButton)
                                            kbdSettingsProc.running = true;
                                        else if (mouse.button === Qt.MiddleButton)
                                            KeyboardService.next();
                                        else
                                            MenuBarService.click("readout:keyboard", barWindow.screenName);
                                    }
                                }


                                Process {
                                    id: kbdSettingsProc
                                    command: ["quasar-control-center", "quasar-settings://general/keyboard"]
                                    running: false
                                }
                            }

                            // 10. Power / Launcher Trigger: [ Quasar Logo ]
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("launcher")
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: 30
                                // The last outlined island on the bar. Like the
                                // menu and the dock, it draws nothing until the
                                // pointer arrives.
                                radius: height / 2
                                color: archHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                border.width: 0
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                Image {
                                    anchors.centerIn: parent
                                    width: barWindow.sz(22)
                                    height: barWindow.sz(15)
                                    sourceSize: Qt.size(66, 45)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: {
                                        const c = encodeURIComponent(AppearanceService.getWidgetTextColor("launcher"));
                                        return "data:image/svg+xml;utf8,<svg viewBox=\"16 110 480 292\" xmlns=\"http://www.w3.org/2000/svg\"><g transform=\"translate(256 256) scale(1.15) translate(-256 -256)\"><ellipse cx=\"256\" cy=\"256\" rx=\"205\" ry=\"52\" transform=\"rotate(-22 256 256)\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\" stroke-linecap=\"round\"/><circle cx=\"256\" cy=\"256\" r=\"128\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\"/><path d=\"M 256.0,156.0 L 342.6,206.0 L 342.6,306.0 L 256.0,356.0 L 169.4,306.0 L 169.4,206.0 Z\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\" stroke-linejoin=\"round\"/></g></svg>";
                                    }
                                }

                                HoverHandler { id: archHover }

                                PanelAnchor {}

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: GlobalService.toggleQuickPanel()
                                    onPressAndHold: GlobalService.toggleSettings()
                                }
                            }
                        }
                    }

                    // =============================================================
                    // VERTICAL BAR LAYOUT (Left / Right)
                    // Mirrors horizontal bar: Top (Left items), Center (Dock items), Bottom (Right items)
                    // =============================================================
                    Item {
                        id: verticalBarContent
                        visible: barWindow.isVertical
                        anchors.fill: parent
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6

                        // 1. TOP SECTION (Mirrors Horizontal Left Section)
                        ColumnLayout {
                            id: vTopSection
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3

                            // Power / Launcher Trigger: [ Quasar Logo ]
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("launcher")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(24)
                                implicitWidth: barWindow.sz(30)
                                // The last outlined island on the bar. Like the
                                // menu and the dock, it draws nothing until the
                                // pointer arrives.
                                radius: height / 2
                                color: vArchHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                border.width: 0
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                Image {
                                    anchors.centerIn: parent
                                    width: barWindow.sz(22)
                                    height: barWindow.sz(15)
                                    sourceSize: Qt.size(66, 45)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: {
                                        const c = encodeURIComponent(AppearanceService.getWidgetTextColor("launcher"));
                                        return "data:image/svg+xml;utf8,<svg viewBox=\"16 110 480 292\" xmlns=\"http://www.w3.org/2000/svg\"><g transform=\"translate(256 256) scale(1.15) translate(-256 -256)\"><ellipse cx=\"256\" cy=\"256\" rx=\"205\" ry=\"52\" transform=\"rotate(-22 256 256)\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\" stroke-linecap=\"round\"/><circle cx=\"256\" cy=\"256\" r=\"128\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\"/><path d=\"M 256.0,156.0 L 342.6,206.0 L 342.6,306.0 L 256.0,356.0 L 169.4,306.0 L 169.4,206.0 Z\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\" stroke-linejoin=\"round\"/></g></svg>";
                                    }
                                }

                                HoverHandler { id: vArchHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: GlobalService.toggleQuickPanel()
                                    onPressAndHold: GlobalService.toggleSettings()
                                }
                            }

                            // Retro Workspaces Box: Vertical [ 1 2 3 4 5 ]
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("workspaces")
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: barWindow.sz(28)
                                implicitHeight: vWsCol.implicitHeight + 6
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("workspaces")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("workspaces")

                                ColumnLayout {
                                    id: vWsCol
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Repeater {
                                        model: AppearanceService.workspacesCount
                                        delegate: Rectangle {
                                            id: vWsBtn
                                            required property int index
                                            readonly property int wsId: index + 1
                                            readonly property bool isCurrent: (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace)
                                                ? (Hyprland.focusedWorkspace.id === wsId)
                                                : (wsId === 1)

                                            implicitWidth: barWindow.sz(22)
                                            implicitHeight: barWindow.sz(18)
                                            radius: 3
                                            color: isCurrent ? AppearanceService.getWidgetActiveColor("workspaces") : (vWsHover.hovered ? Qt.darker(AppearanceService.getWidgetColor("workspaces"), 1.15) : "transparent")
                                            border.width: isCurrent ? 1 : 0
                                            border.color: Qt.darker(AppearanceService.getWidgetBorderColor("workspaces"), 1.15)

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: vWsBtn.wsId
                                                font.family: AppearanceService.fontFamilyMono
                                                font.pixelSize: barWindow.sz(11)
                                                font.bold: true
                                                color: AppearanceService.getWidgetTextColor("workspaces")
                                                opacity: vWsBtn.isCurrent || vWsHover.hovered ? 1.0 : 0.7
                                            }

                                            HoverHandler { id: vWsHover }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + vWsBtn.wsId + " })")
                                            }
                                        }
                                    }
                                }
                            }

                            // Divider between Workspaces and Menus (Hidden)
                            Rectangle {
                                visible: false
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: barWindow.sz(18)
                                implicitHeight: 1
                                color: AppearanceService.colOutlineVariant
                            }

                            // Global Menus: Files, Window, Shortcuts, Info
                            ColumnLayout {
                                visible: barWindow.isVertical && AppearanceService.isModuleEnabled("menus")
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 3
                                FilesMenu     { screenName: barWindow.screenName; visible: barWindow.isVertical }
                                WindowMenu    { screenName: barWindow.screenName; visible: barWindow.isVertical }
                                ShortcutsMenu { screenName: barWindow.screenName; visible: barWindow.isVertical }
                                InfoMenu      { screenName: barWindow.screenName; visible: barWindow.isVertical }
                                TasksMenu     { screenName: barWindow.screenName
                                                visible: barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("tasks") }
                                AudioMenu     { screenName: barWindow.screenName
                                                visible: barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("audiobook") }
                                AmbientMenu   { screenName: barWindow.screenName
                                                visible: barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("ambient") }
                                VideoMenu     { screenName: barWindow.screenName
                                                visible: barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("video") }
                                CompanionMenu { screenName: barWindow.screenName
                                                visible: barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("companion") }
                            }

                            // Divider between Menus and Window Title (Hidden)
                            Rectangle {
                                visible: false
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: barWindow.sz(18)
                                implicitHeight: 1
                                color: AppearanceService.colOutlineVariant
                            }

                            // Active Window Retro Capsule
                            Rectangle {
                                id: vWinBadge
                                visible: AppearanceService.isModuleEnabled("windowTitle")
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: barWindow.sz(28)
                                Layout.fillHeight: true
                                Layout.maximumHeight: 220
                                Layout.minimumHeight: 60
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vWinHover.hovered ? AppearanceService.getWidgetHoverColor("windowTitle")
                                                         : AppearanceService.getWidgetColor("windowTitle")
                                border.width: 1
                                border.color: vWinHover.hovered
                                    ? Qt.lighter(AppearanceService.getWidgetBorderColor("windowTitle"), 1.25)
                                    : AppearanceService.getWidgetBorderColor("windowTitle")
                                clip: true

                                Item {
                                    anchors.centerIn: parent
                                    width: vWinBadge.height
                                    height: vWinBadge.width
                                    rotation: 90

                                    Text {
                                        anchors.centerIn: parent
                                        text: barWindow.formattedWindowTitle
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: barWindow.sz(11)
                                        font.bold: true
                                        color: AppearanceService.getWidgetTextColor("windowTitle")
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, vWinBadge.height - 16)
                                    }
                                }

                                HoverHandler { id: vWinHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Hyprland.dispatch("hl.dsp.global(\"quickshell:overviewWorkspacesToggle\")")
                                }
                            }
                        }

                        // 2. CENTER DOCK (Mirrors Horizontal Center Dock, anchored to verticalCenter)
                        ColumnLayout {
                            id: vCenterDock
                            visible: AppearanceService.isModuleEnabled("pinnedApps") && (AppearanceService.barShowTaskView || AppearanceService.barShowRunningApps || AppearanceService.barShowPinnedApps)
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4

                            // Window Switcher / Task View Button
                            Rectangle {
                                id: vTaskViewBtn
                                visible: AppearanceService.barShowTaskView
                                implicitWidth: barWindow.sz(28)
                                implicitHeight: barWindow.sz(24)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: {
                                    if (GlobalService.overviewOpen) return AppearanceService.getWidgetActiveColor("taskview");
                                    if (vTaskViewHover.hovered) return AppearanceService.getWidgetHoverColor("taskview");
                                    return AppearanceService.getWidgetColor("taskview");
                                }
                                border.width: 1
                                border.color: {
                                    if (GlobalService.overviewOpen) return Qt.lighter(AppearanceService.getWidgetBorderColor("taskview"), 1.25);
                                    if (vTaskViewHover.hovered) return Qt.lighter(AppearanceService.getWidgetBorderColor("taskview"), 1.18);
                                    return AppearanceService.getWidgetBorderColor("taskview");
                                }

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: GlobalService.overviewOpen ? -1 : 0
                                    text: "󱂬"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: barWindow.sz(13)
                                    font.bold: true
                                    color: AppearanceService.barWidgetTextColor
                                }

                                // Active Indicator Pill
                                Rectangle {
                                    visible: GlobalService.overviewOpen
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitHeight: 2
                                    implicitWidth: barWindow.sz(14)
                                    radius: 1
                                    color: AppearanceService.barWidgetTextColor
                                }

                                HoverHandler { id: vTaskViewHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (GlobalService.overviewOpen) {
                                            GlobalService.closeOverview();
                                        } else {
                                            GlobalService.openOverview();
                                        }
                                    }
                                }
                            }

                            // Divider between Task View and Dock Apps (Hidden)
                            Rectangle {
                                visible: false
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: 2
                                Layout.bottomMargin: 2
                                implicitWidth: barWindow.sz(16)
                                implicitHeight: 1
                                color: Qt.alpha(AppearanceService.barWidgetBorderColor, 0.5)
                            }

                            // Running and Pinned App Icons
                            Repeater {
                                model: barWindow.taskbarItems
                                delegate: Rectangle {
                                    id: vAppDockBtn
                                    required property var modelData

                                    readonly property bool isRunning: Boolean(modelData.isRunning)
                                    readonly property bool isPinned: Boolean(modelData.isPinned)
                                    readonly property string clientAddr: String(modelData.address || "")
                                    readonly property bool isActiveWindow: isRunning && (
                                        (clientAddr !== "" && clientAddr === barWindow.activeWindowAddress) ||
                                        (modelData.clientClass && modelData.clientClass === barWindow.rawClass)
                                    )

                                    implicitWidth: AppearanceService.barDockRoundIcons ? 26 : 30
                                    implicitHeight: AppearanceService.barDockRoundIcons ? 26 : 28
                                    radius: AppearanceService.barDockRoundIcons ? 13 : ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                    color: {
                                        if (isActiveWindow) return AppearanceService.getWidgetActiveColor("dock");
                                        if (vDockBtnHover.hovered) return AppearanceService.getWidgetHoverColor("dock");
                                        return AppearanceService.getWidgetColor("dock");
                                    }
                                    // No outline: an application icon already has
                                    // its own silhouette, and a row of seven
                                    // bordered squares reads as a fence. The fill
                                    // under it carries hover and focus instead.
                                    border.width: 0

                                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                    property bool menuOpen: false
                                    onMenuOpenChanged: {
                                        if (menuOpen) barWindow.openDockMenusCount++;
                                        else barWindow.openDockMenusCount = Math.max(0, barWindow.openDockMenusCount - 1);
                                    }
                                    readonly property string iconResolved: barWindow.getTaskbarAppIcon(modelData.appId, modelData.clientClass)

                                    Item {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                        // The indicator needs a band of its own:
                                        // centred, the icon sat on top of it.
                                        anchors.verticalCenterOffset: vAppDockBtn.isRunning ? -3 : 0
                                        Behavior on anchors.verticalCenterOffset {
                                            NumberAnimation { duration: AppearanceService.anim.normal }
                                        }
                                        scale: vDockBtnHover.hovered ? 1.12 : 1.0
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: AppearanceService.anim.normal
                                                easing.type: Easing.Bezier
                                                easing.bezierCurve: AppearanceService.anim.springCurve
                                            }
                                        }
                                        width: barWindow.sz(20)
                                        height: barWindow.sz(20)

                                        Image {
                                            id: vAppDockIcon
                                            anchors.fill: parent
                                            source: vAppDockBtn.iconResolved
                                            fillMode: Image.PreserveAspectFit
                                            visible: status === Image.Ready && vAppDockBtn.iconResolved !== ""
                                            asynchronous: true
                                        }

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            visible: !vAppDockIcon.visible || vAppDockIcon.status !== Image.Ready || vAppDockBtn.iconResolved === ""
                                            iconSize: barWindow.sz(16)
                                            text: barWindow.getTaskbarMaterialSymbol(modelData.appId, modelData.clientClass)
                                            color: AppearanceService.barWidgetTextColor
                                        }
                                    }

                                    // Running Indicator Pill
                                    Rectangle {
                                        visible: vAppDockBtn.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 1
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        implicitHeight: 3
                                        implicitWidth: vAppDockBtn.isActiveWindow ? (AppearanceService.barDockRoundIcons ? 12 : 18) : (AppearanceService.barDockRoundIcons ? 4 : 6)
                                        radius: height / 2
                                        // Accent means focused, muted means merely open: the
                                        // indicator answers "which one am I typing into"
                                        // without having to be read.
                                        color: vAppDockBtn.isActiveWindow ? AppearanceService.colPrimary
                                                                    : AppearanceService.colOnSurfaceVariant

                                        Behavior on implicitWidth {
                                            NumberAnimation {
                                                duration: AppearanceService.anim.normal
                                                easing.type: Easing.Bezier
                                                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                                            }
                                        }
                                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                    }

                                    // Direct left-click Pin Badge on Hover (for unpinned running apps)
                                    Rectangle {
                                        visible: vDockBtnHover.hovered && vAppDockBtn.isRunning && !vAppDockBtn.isPinned
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 1
                                        width: barWindow.sz(12)
                                        height: barWindow.sz(12)
                                        radius: 6
                                        color: vPinBadgeMouse.containsMouse ? AppearanceService.colPrimary : Qt.rgba(0, 0, 0, 0.75)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.5)
                                        z: 10

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            iconSize: barWindow.sz(8)
                                            text: "keep"
                                            color: vPinBadgeMouse.containsMouse ? AppearanceService.colOnPrimary : AppearanceService.colOnSurface
                                        }

                                        MouseArea {
                                            id: vPinBadgeMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                AppearanceService.pinApp(vAppDockBtn.modelData.appId || vAppDockBtn.modelData.clientClass);
                                            }
                                        }
                                    }

                                    HoverHandler { id: vDockBtnHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: (mouse) => {
                                            if (mouse.button === Qt.RightButton) {
                                                vAppDockBtn.menuOpen = !vAppDockBtn.menuOpen;
                                                return;
                                            }
                                            if (vAppDockBtn.isRunning && vAppDockBtn.clientAddr !== "") {
                                                let wsId = vAppDockBtn.modelData.workspaceId || 0;
                                                AppearanceService.activateWindow(vAppDockBtn.clientAddr, wsId);
                                            } else {
                                                AppearanceService.launchApp(vAppDockBtn.modelData.appId, vAppDockBtn.modelData.clientClass);
                                            }
                                        }
                                    }

                                    PopupCard {
                                        anchorItem: vAppDockBtn
                                        weldable: true
                                        open: vAppDockBtn.menuOpen
                                        cardWidth: 210
                                        onDismissed: vAppDockBtn.menuOpen = false

                                        content: [
                                            MenuItemRow {
                                                icon: vAppDockBtn.isPinned ? "keep_off" : "keep"
                                                label: vAppDockBtn.isPinned ? LocaleService.t("dock.unpin", "Unpin from taskbar") : LocaleService.t("dock.pin", "Pin to taskbar")
                                                strong: true
                                                accent: AppearanceService.colPrimary
                                                onTriggered: {
                                                    vAppDockBtn.menuOpen = false;
                                                    AppearanceService.togglePinApp(vAppDockBtn.modelData.appId || vAppDockBtn.modelData.clientClass);
                                                }
                                            },
                                            MenuItemRow {
                                                visible: vAppDockBtn.isRunning
                                                icon: "close"
                                                label: LocaleService.t("dock.close", "Close window")
                                                onTriggered: {
                                                    vAppDockBtn.menuOpen = false;
                                                    if (vAppDockBtn.clientAddr) {
                                                        Hyprland.dispatch("hl.dsp.window.close({ window = \"address:" + vAppDockBtn.clientAddr + "\" })");
                                                    }
                                                }
                                            }
                                        ]
                                    }
                                }
                            }
                        }

                        // Same treatment the horizontal bar gives its readouts:
                        // one container around the group rather than a frame
                        // around each number. Without it the vertical bar's
                        // telemetry was bare text sitting on the strip while
                        // the horizontal bar's sat in an island.
                        Rectangle {
                            visible: AppearanceService.barWidgetFrames && vBottomSection.height > 0
                            anchors.bottom: vBottomSection.bottom
                            anchors.bottomMargin: -barWindow.sz(6)
                            anchors.horizontalCenter: vBottomSection.horizontalCenter
                            width: barWindow.sz(28)
                            height: vBottomSection.height + barWindow.sz(12)
                            radius: width / 2
                            color: AppearanceService.barIslandColour
                            border.width: 0
                            z: -1
                        }

                        // 3. BOTTOM SECTION: Media + Telemetry + Clock + Keyboard (Mirrors Horizontal Right Section)
                        ColumnLayout {
                            id: vBottomSection
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3

                            // Media Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("media") && (typeof MprisService !== "undefined" && MprisService.hasPlayer)
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(24)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("media")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("media")

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    iconSize: barWindow.sz(14)
                                    text: "music_note"
                                    color: AppearanceService.barWidgetTextColor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (typeof MprisService !== "undefined") MprisService.playPause();
                                    }
                                }
                            }

                            // CPU Pill
                            Rectangle {
                                id: vCpuReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vcpu", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                TapHandler { onTapped: MenuBarService.click("readout:vcpu", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vCpuReadout.everPopped
                                    sourceComponent: CpuPopover {
                                        anchorItem: vCpuReadout
                                        open: vCpuReadout.popped
                                        onDismissed: MenuBarService.close("readout:vcpu", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("cpu")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                // Was wired to the keyboard readout's hover
                                // state, so the CPU pill lit up when the
                                // pointer was nowhere near it.
                                color: vCpuHover.hovered || vCpuReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                HoverHandler { id: vCpuHover }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: ""
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.getWidgetTextColor("cpu")
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (SystemMonitorService.cpuPercent) + "%"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.getWidgetTextColor("cpu")
                                    }
                                }
                            }

                            // Temp Pill
                            Rectangle {
                                id: vTempReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vtemp", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vTempHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vtemp", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vTempReadout.everPopped
                                    sourceComponent: TemperaturePopover {
                                        anchorItem: vTempReadout
                                        open: vTempReadout.popped
                                        onDismissed: MenuBarService.close("readout:vtemp", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("temp")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vTempHover.hovered || vTempReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: ""
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (barWindow.sharedTemp > 0 ? barWindow.sharedTemp + "°" : "--")
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Memory Pill
                            Rectangle {
                                id: vRamReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vram", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vRamHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vram", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vRamReadout.everPopped
                                    sourceComponent: MemoryPopover {
                                        anchorItem: vRamReadout
                                        open: vRamReadout.popped
                                        onDismissed: MenuBarService.close("readout:vram", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("ram")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vRamHover.hovered || vRamReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: ""
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (SystemMonitorService.memPercent) + "%"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Swap Pill
                            Rectangle {
                                id: vSwapReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vswap", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vSwapHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vswap", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vSwapReadout.everPopped
                                    sourceComponent: SwapPopover {
                                        anchorItem: vSwapReadout
                                        open: vSwapReadout.popped
                                        onDismissed: MenuBarService.close("readout:vswap", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("swap")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vSwapHover.hovered || vSwapReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰍛"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (SystemMonitorService.swapPercent || 8) + "%"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Net Speed Pill
                            Rectangle {
                                id: vNetReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vnet", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vNetHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vnet", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vNetReadout.everPopped
                                    sourceComponent: NetworkPopover {
                                        anchorItem: vNetReadout
                                        open: vNetReadout.popped
                                        onDismissed: MenuBarService.close("readout:vnet", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("network")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vNetHover.hovered || vNetReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰕒"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: {
                                            let s = barWindow.sharedNetSpeed.replace("kB/s", "k").replace("MB/s", "M");
                                            return s.length > 5 ? s.substring(0, 5) : s;
                                        }
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Brightness Pill
                            Rectangle {
                                id: vBrightnessReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vbrightness", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vBrightnessHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vbrightness", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vBrightnessReadout.everPopped
                                    sourceComponent: BrightnessPopover {
                                        anchorItem: vBrightnessReadout
                                        open: vBrightnessReadout.popped
                                        onDismissed: MenuBarService.close("readout:vbrightness", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("brightness")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vBrightnessHover.hovered || vBrightnessReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰖨"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        readonly property int brPct: (typeof BrightnessService !== "undefined") ? Math.round(BrightnessService.screenBrightness * 100) : 100
                                        text: brPct + "%"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onWheel: (wheel) => {
                                        if (typeof BrightnessService === "undefined") return;
                                        if (wheel.angleDelta.y > 0) BrightnessService.incrementScreenBrightness(0.05);
                                        else if (wheel.angleDelta.y < 0) BrightnessService.decrementScreenBrightness(0.05);
                                    }
                                }
                            }

                            // Volume Pill
                            Rectangle {
                                id: vVolumeReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vvolume", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vVolumeHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vvolume", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vVolumeReadout.everPopped
                                    sourceComponent: VolumePopover {
                                        anchorItem: vVolumeReadout
                                        open: vVolumeReadout.popped
                                        onDismissed: MenuBarService.close("readout:vvolume", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("volume")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vVolumeHover.hovered || vVolumeReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (typeof AudioService !== "undefined" && AudioService.muted) ? "󰝟" : "󰕾"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        readonly property int volPct: (typeof AudioService !== "undefined") ? Math.round(AudioService.volume * 100) : 50
                                        text: volPct + "%"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }

                                MouseArea {
                                    // Wheel only. A click used to mute; it now
                                    // opens the card, where mute lives -- the
                                    // same bargain the horizontal readout made.
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    onWheel: (wheel) => {
                                        if (typeof AudioService === "undefined") return;
                                        if (wheel.angleDelta.y > 0) AudioService.incrementVolume(0.02);
                                        else if (wheel.angleDelta.y < 0) AudioService.decrementVolume(0.02);
                                    }
                                }
                            }

                            // Battery Pill
                            Rectangle {
                                id: vBatteryReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vbattery", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vBatteryHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vbattery", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vBatteryReadout.everPopped
                                    sourceComponent: BatteryPopover {
                                        anchorItem: vBatteryReadout
                                        open: vBatteryReadout.popped
                                        onDismissed: MenuBarService.close("readout:vbattery", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("battery")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vBatteryHover.hovered || vBatteryReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰁹"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: barWindow.sharedBat + "%"
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Vertical Date Capsule
                            Rectangle {
                                id: vDateReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vdate", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vDateHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vdate", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vDateReadout.everPopped
                                    sourceComponent: CalendarPopover {
                                        anchorItem: vDateReadout
                                        open: vDateReadout.popped
                                        onDismissed: MenuBarService.close("readout:vdate", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(28)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vDateHover.hovered || vDateReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        id: vDateD
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Qt.formatDate(new Date(), "dd")
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(9)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        id: vDateM
                                        Layout.alignment: Qt.AlignHCenter
                                        text: LocaleService.formatDate(new Date(), "MMM")
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(8)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }

                                Timer {
                                    interval: 10000
                                    running: true
                                    repeat: true
                                    onTriggered: {
                                        const now = new Date();
                                        vDateD.text = Qt.formatDate(now, "dd");
                                        vDateM.text = LocaleService.formatDate(now, "MMM");
                                    }
                                }
                            }

                            // Vertical Clock Capsule
                            Rectangle {
                                id: vClockReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vclock", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;

                                HoverHandler { id: vClockHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: MenuBarService.click("readout:vclock", barWindow.screenName) }

                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vClockReadout.everPopped
                                    sourceComponent: ClockPopover {
                                        anchorItem: vClockReadout
                                        open: vClockReadout.popped
                                        onDismissed: MenuBarService.close("readout:vclock", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("clock")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(30)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vClockHover.hovered || vClockReadout.popped
                                    ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                border.width: 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        id: vClockH
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Qt.formatTime(new Date(), "hh")
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        id: vClockM
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Qt.formatTime(new Date(), "mm")
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: barWindow.sz(10)
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }

                                Timer {
                                    interval: 1000
                                    running: true
                                    repeat: true
                                    onTriggered: {
                                        const now = new Date();
                                        vClockH.text = Qt.formatTime(now, "hh");
                                        vClockM.text = Qt.formatTime(now, "mm");
                                    }
                                }
                            }

                            // Keyboard Layout Pill
                            Rectangle {
                                id: vKeyboardReadout
                                // Open-state lives in the single active key, not here: a
                                // private boolean is a surface nothing else can close,
                                // which is how the planner and this popover ended up on
                                // screen together.
                                readonly property bool popped: MenuBarService.isOpen("readout:vkeyboard", barWindow.screenName)
                                property bool everPopped: false
                                onPoppedChanged: if (popped) everPopped = true;


                                // Built the first time it is asked for, like the horizontal row.
                                Loader {
                                    active: vKeyboardReadout.everPopped
                                    sourceComponent: KeyboardPopover {
                                        anchorItem: vKeyboardReadout
                                        open: vKeyboardReadout.popped
                                        onDismissed: MenuBarService.close("readout:vkeyboard", barWindow.screenName)
                                    }
                                }

                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("keyboard")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: barWindow.sz(22)
                                implicitWidth: barWindow.sz(28)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vKbdHover.hovered || vKeyboardReadout.popped ? AppearanceService.getWidgetHoverColor("keyboard") : AppearanceService.getWidgetColor("keyboard")
                                border.width: 1
                                border.color: vKbdHover.hovered ? Qt.lighter(AppearanceService.getWidgetBorderColor("keyboard"), 1.2) : AppearanceService.getWidgetBorderColor("keyboard")

                                Text {
                                    anchors.centerIn: parent
                                    text: KeyboardService.shortName
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: barWindow.sz(10)
                                    font.bold: true
                                    color: AppearanceService.barWidgetTextColor
                                }

                                HoverHandler { id: vKbdHover }

                                MouseArea {
                                    // Left opens the layout card, middle cycles
                                    // the way the bar always has, right jumps to
                                    // the settings page -- the horizontal
                                    // readout's bargain, verbatim.
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton)
                                            kbdSettingsProc.running = true;
                                        else if (mouse.button === Qt.MiddleButton)
                                            KeyboardService.next();
                                        else
                                            MenuBarService.click("readout:vkeyboard", barWindow.screenName);
                                    }
                                }
                            }
                        }
                    }

                }
            }
        }
    }
}
