pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../services"
import "../widgets"
import "."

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
        model: Quickshell.screens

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
                implicitHeight: isVertical ? (screen ? screen.height : 1080) : 36
                implicitWidth: isVertical ? 36 : (screen ? screen.width : 1920)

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
                    interval: 1500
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
                    let dynamicIcon = AppearanceService.getAppIcon(appId, appClass);
                    if (dynamicIcon && dynamicIcon !== "") return dynamicIcon;

                    return "";
                }


                function getTaskbarMaterialSymbol(appId, appClass) {
                    const c = String(appClass || appId || "").toLowerCase();
                    if (c.indexOf("term") !== -1 || c.indexOf("kitty") !== -1) return "terminal";
                    if (c.indexOf("browser") !== -1 || c.indexOf("zen") !== -1 || c.indexOf("firefox") !== -1 || c.indexOf("chrome") !== -1) return "globe";
                    if (c.indexOf("dolphin") !== -1 || c.indexOf("file") !== -1 || c.indexOf("thunar") !== -1) return "folder";
                    if (c.indexOf("telegram") !== -1) return "send";
                    if (c.indexOf("spotify") !== -1 || c.indexOf("music") !== -1) return "music_note";
                    if (c.indexOf("settings") !== -1 || c.indexOf("control") !== -1) return "settings";
                    if (c.indexOf("pavucontrol") !== -1 || c.indexOf("volume") !== -1 || c.indexOf("audio") !== -1) return "volume_up";
                    return "apps";
                }

                readonly property var taskbarItems: {
                    const showPinned = AppearanceService.barShowPinnedApps;
                    const showRunning = AppearanceService.barShowRunningApps;
                    if (!showPinned && !showRunning) return [];

                    let items = [];
                    let claimedAddresses = {};
                    const rawPinnedList = AppearanceService.barPinnedApps || [];
                    const clients = barWindow.runningClients || [];

                    // 1. Deduplicate pinned list on the fly so dirty configs never spawn duplicate icons
                    let pinnedList = [];
                    for (let p = 0; p < rawPinnedList.length; p++) {
                        let candidate = rawPinnedList[p];
                        let exists = false;
                        for (let q = 0; q < pinnedList.length; q++) {
                            if (AppearanceService.matchApp(pinnedList[q], candidate)) {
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
                                if (AppearanceService.matchApp(pinId, cCls) || AppearanceService.matchApp(pinId, cInit)) {
                                    matchedClients.push(c);
                                    claimedAddresses[c.address] = true;
                                }
                            }
                            let activeClient = null;
                            for (let k = 0; k < matchedClients.length; k++) {
                                if (matchedClients[k].address === barWindow.activeWindowAddress) {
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
                            let canon = AppearanceService.canonicalAppId(cls);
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
                                if (c.address === barWindow.activeWindowAddress) {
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

                function formatWindowTitle(app, rawTitle, showContent, maxTotalWidth) {
                    if (!app && !rawTitle) return "~";
                    const cleanApp = String(app || "").trim();
                    const cleanTitle = String(rawTitle || "").trim();
                    if (!showContent || cleanTitle === "") return cleanApp || cleanTitle || "~";

                    const prefix = (cleanApp !== "" ? cleanApp : "") + "[";
                    const full = prefix + cleanTitle + "]";
                    
                    // In Iosevka Nerd Font, 13px bold, each character is ~7.8px wide
                    const charW = 7.8;
                    const maxChars = Math.max(8, Math.floor((maxTotalWidth || 280) / charW));
                    if (full.length <= maxChars) {
                        return full;
                    }

                    const suffix = "...]";
                    const availChars = Math.max(3, maxChars - prefix.length - suffix.length);
                    return prefix + cleanTitle.substring(0, availChars).trim() + suffix;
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
                    const tasks = (typeof TaskService !== "undefined" && Boolean(TaskService.panelOpen));
                    const ai = (typeof GlobalService !== "undefined" && Boolean(GlobalService.aiPanelOpen));
                    const leftCenter = (typeof GlobalService !== "undefined" && Boolean(GlobalService.leftCenterOpen));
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
                // exclusionMode defaults to Auto, which derives a zone from the
                // window's geometry and ignores exclusiveZone: without this an
                // autohiding bar still reserves a strip of the screen.
                // Nothing is reserved until settings.json has actually been
                // read. The window is created with the built-in placeholder
                // defaults, and the zone committed from those was never re-sent
                // when the real values arrived -- the bar kept a 28 px strip of
                // the screen even on "always hide". Flipping the *mode* once
                // ready is what makes the compositor take a fresh zone.
                exclusionMode: (AppearanceService.ready && AppearanceService.barAutohide === "none")
                    ? ExclusionMode.Normal : ExclusionMode.Ignore
                exclusiveZone: (AppearanceService.ready && AppearanceService.barAutohide === "none")
                    ? (isVertical ? 36 : 34) : 0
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

                property int sharedTemp: 52
                property int sharedBat: 100
                property string sharedNetSpeed: "0.0kB/s"
                property real prevRx: 0
                property real prevTime: 0

                Process {
                    id: sharedTempProc
                    command: ["sh", "-c", "t=$(cat /sys/class/hwmon/hwmon9/temp1_input 2>/dev/null || cat /sys/class/hwmon/hwmon1/temp1_input 2>/dev/null || echo 52000); echo $((t/1000))"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const val = parseInt(text.trim(), 10);
                            if (!isNaN(val) && val > 0) barWindow.sharedTemp = val;
                        }
                    }
                }

                Timer {
                    interval: 3000
                    running: true
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: sharedTempProc.running = true
                }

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
                    interval: 5000
                    running: true
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: sharedBatProc.running = true
                }

                Process {
                    id: sharedNetProc
                    command: ["sh", "-c", "grep -E 'wlan0|eno2' /proc/net/dev | awk '{rx+=$2} END {print rx}'"]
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
                            return AppearanceService.barPosition === "bottom" ? 38 : -38;
                        }
                        x: {
                            if (!isVertical) return 0;
                            if (barWindow.barRevealed) return 0;
                            return AppearanceService.barPosition === "right" ? 44 : -44;
                        }
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }

                    // Monolithic Hull Container (Background & Border Only)
                    Rectangle {
                        id: barHull
                        anchors.fill: parent
                        anchors.leftMargin: isVertical ? 5 : 4
                        anchors.rightMargin: isVertical ? 5 : 4
                        anchors.topMargin: isVertical ? 4 : 3
                        anchors.bottomMargin: isVertical ? 4 : 3

                        radius: 5
                        color: AppearanceService.barBackgroundMode === "transparent" ? "transparent" : AppearanceService.barBgColor
                        opacity: AppearanceService.barBackgroundMode === "glass" ? AppearanceService.barOpacity : 1.0
                        border.width: (AppearanceService.barBackgroundMode === "transparent" || !AppearanceService.barBorder) ? 0 : 1.5
                        border.color: AppearanceService.barBackgroundMode === "transparent" ? "transparent" : AppearanceService.barBorderColor

                        Behavior on color { ColorAnimation { duration: 180 } }
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        Behavior on border.color { ColorAnimation { duration: 180 } }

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
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6

                        // =============================================================
                        // LEFT SECTION: Workspaces + Global Menus + Active Window Title
                        // =============================================================
                        RowLayout {
                            id: leftSection
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            // 1. Retro Workspaces Box: [ 1 2 3 4 5 ]
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("workspaces")
                                implicitHeight: 22
                                implicitWidth: wsRow.implicitWidth + 8
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("workspaces")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("workspaces")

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

                                            implicitWidth: 16
                                            implicitHeight: 16
                                            radius: 3
                                            color: isCurrent ? AppearanceService.getWidgetActiveColor("workspaces") : (wsHover.hovered ? Qt.darker(AppearanceService.getWidgetColor("workspaces"), 1.15) : "transparent")
                                            border.width: isCurrent ? 1 : 0
                                            border.color: Qt.darker(AppearanceService.getWidgetBorderColor("workspaces"), 1.15)

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: wsBtn.wsId
                                                font.family: "Iosevka Nerd Font, monospace"
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: AppearanceService.barWidgetTextColor
                                                opacity: wsBtn.isCurrent || wsHover.hovered ? 1.0 : 0.7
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
                                implicitHeight: 14
                                color: "#3f543c"
                            }

                            // Global Menus: Files, Window, Shortcuts, Info
                            RowLayout {
                                visible: !barWindow.isVertical && AppearanceService.isModuleEnabled("menus")
                                spacing: 4
                                FilesMenu     { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                WindowMenu    { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                ShortcutsMenu { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                InfoMenu      { screenName: barWindow.screenName; visible: !barWindow.isVertical }
                                AudioMenu     { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("audiobook") }
                                AmbientMenu   { screenName: barWindow.screenName
                                                visible: !barWindow.isVertical
                                                         && AppearanceService.isModuleEnabled("ambient") }
                            }

                            // Vertical divider (Hidden)
                            Rectangle {
                                visible: false
                                Layout.leftMargin: 2
                                Layout.rightMargin: 2
                                implicitWidth: 1
                                implicitHeight: 14
                                color: "#3f543c"
                            }

                            // Window title capsule badge
                            Rectangle {
                                id: winTitleCapsule
                                visible: AppearanceService.isModuleEnabled("windowTitle") && barWindow.formattedWindowTitle !== ""
                                implicitHeight: 22
                                readonly property real availableTitleWidth: {
                                    const dockLeft = centerTaskbarDock.visible ? (horizontalBarContent.width / 2 - centerTaskbarDock.implicitWidth / 2) : (rightSection.x > 0 ? rightSection.x : horizontalBarContent.width);
                                    if (dockLeft <= 0) return AppearanceService.barWindowTitleWidth || 280;
                                    const titleStart = leftSection.x + winTitleCapsule.x;
                                    const space = dockLeft - titleStart - 12;
                                    return space > 20 ? space : 20;
                                }
                                implicitWidth: Math.min(winTitleText.implicitWidth + 14, availableTitleWidth)
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("windowTitle")
                                border.width: AppearanceService.barWidgetFrames ? 1 : 0
                                border.color: AppearanceService.getWidgetBorderColor("windowTitle")
                                clip: true

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: winTitleText
                                    anchors.centerIn: parent
                                    text: barWindow.formattedWindowTitle
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("windowTitle")
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 10)
                                }
                            }
                        }

                        // =============================================================
                        // CENTER: Windows 11-Style Centered Taskbar Dock (FIXED TO ABSOLUTE CENTER)
                        // =============================================================
                        RowLayout {
                            id: centerTaskbarDock
                            visible: AppearanceService.isModuleEnabled("pinnedApps") && (AppearanceService.barShowTaskView || AppearanceService.barShowRunningApps || AppearanceService.barShowPinnedApps)
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            width: implicitWidth
                            spacing: 5

                            // 1. Task View / Window Switcher Button
                            Rectangle {
                                id: taskViewBtn
                                visible: AppearanceService.barShowTaskView
                                implicitWidth: 34
                                implicitHeight: 26
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: {
                                    if (GlobalService.overviewOpen) return AppearanceService.getWidgetActiveColor("taskview");
                                    if (taskViewHover.hovered) return AppearanceService.getWidgetHoverColor("taskview");
                                    return AppearanceService.getWidgetColor("taskview");
                                }
                                border.width: AppearanceService.barWidgetFrames ? 1 : 0
                                border.color: {
                                    if (GlobalService.overviewOpen) return Qt.lighter(AppearanceService.getWidgetBorderColor("taskview"), 1.25);
                                    if (taskViewHover.hovered) return Qt.lighter(AppearanceService.getWidgetBorderColor("taskview"), 1.18);
                                    return AppearanceService.getWidgetBorderColor("taskview");
                                }

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: GlobalService.overviewOpen ? -1 : 0
                                    text: "󱂬"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("taskview")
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

                            // Vertical divider between Task View and Dock Apps (Hidden)
                            Rectangle {
                                visible: false
                                Layout.leftMargin: 2
                                Layout.rightMargin: 2
                                implicitWidth: 1
                                implicitHeight: 16
                                color: Qt.alpha(AppearanceService.barWidgetBorderColor, 0.5)
                            }

                            // 2. Running and Pinned App Icons
                            Repeater {
                                model: barWindow.taskbarItems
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
                                    implicitHeight: 26
                                    radius: AppearanceService.barDockRoundIcons ? 13 : ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                    color: {
                                        if (isActiveWindow) return AppearanceService.getWidgetActiveColor("dock");
                                        if (dockBtnHover.hovered) return AppearanceService.getWidgetHoverColor("dock");
                                        return AppearanceService.getWidgetColor("dock");
                                    }
                                    border.width: 1
                                    border.color: {
                                        if (isActiveWindow) return Qt.lighter(AppearanceService.getWidgetBorderColor("dock"), 1.25);
                                        if (dockBtnHover.hovered) return Qt.lighter(AppearanceService.getWidgetBorderColor("dock"), 1.18);
                                        return AppearanceService.getWidgetBorderColor("dock");
                                    }

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    readonly property string iconResolved: barWindow.getTaskbarAppIcon(modelData.appId, modelData.clientClass)

                                    Item {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: appDockBtn.isRunning ? -1 : 0
                                        width: 20
                                        height: 20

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
                                            iconSize: 16
                                            text: barWindow.getTaskbarMaterialSymbol(modelData.appId, modelData.clientClass)
                                            color: AppearanceService.barWidgetTextColor
                                        }
                                    }

                                    // Running Indicator Pill
                                    Rectangle {
                                        visible: appDockBtn.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 2
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        implicitHeight: 2
                                        implicitWidth: appDockBtn.isActiveWindow ? (AppearanceService.barDockRoundIcons ? 10 : 16) : (AppearanceService.barDockRoundIcons ? 5 : 8)
                                        radius: 1
                                        color: AppearanceService.barWidgetTextColor

                                        Behavior on implicitWidth {
                                            NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                                        }
                                    }

                                    // Direct left-click Pin Badge on Hover (for unpinned running apps)
                                    Rectangle {
                                        visible: dockBtnHover.hovered && appDockBtn.isRunning && !appDockBtn.isPinned
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 1
                                        width: 12
                                        height: 12
                                        radius: 6
                                        color: pinBadgeMouse.containsMouse ? AppearanceService.colPrimary : Qt.rgba(0, 0, 0, 0.75)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.5)
                                        z: 10

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            iconSize: 8
                                            text: "keep"
                                            color: pinBadgeMouse.containsMouse ? "#000000" : "#ffffff"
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
                        }

                        // =============================================================
                        // RIGHT SECTION: Media Progress Bar + Authentic Capsule Row
                        // =============================================================
                        RowLayout {
                            id: rightSection
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            // Progress bar [ ________ ]
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("media") && (typeof MprisService !== "undefined" && MprisService.hasPlayer)
                                implicitHeight: 22
                                implicitWidth: 120
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("media")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("media")

                                // Track underline or audio progress
                                Rectangle {
                                    anchors.centerIn: parent
                                    implicitWidth: 80
                                    implicitHeight: 2
                                    color: AppearanceService.getWidgetTextColor("media")
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (typeof MprisService !== "undefined") MprisService.playPause();
                                    }
                                }
                            }

                            // Date Capsule: Fri, 4 Sep
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry")
                                implicitHeight: 22
                                implicitWidth: dateLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("date")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("date")

                                Text {
                                    id: dateLabel
                                    anchors.centerIn: parent
                                    text: LocaleService.formatDate(new Date(), "ddd, d MMM")
                                    font.family: "Iosevka Nerd Font, monospace"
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("clock")
                                implicitHeight: 22
                                implicitWidth: clockLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("clock")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("clock")

                                Text {
                                    id: clockLabel
                                    anchors.centerIn: parent
                                    text: Qt.formatTime(new Date(), "hh:mm")
                                    font.family: "Iosevka Nerd Font, monospace"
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("cpu")
                                implicitHeight: 22
                                implicitWidth: cpuLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("cpu")
                                border.width: AppearanceService.barWidgetFrames ? 1 : 0
                                border.color: AppearanceService.getWidgetBorderColor("cpu")

                                Text {
                                    id: cpuLabel
                                    anchors.centerIn: parent
                                    text: (SystemMonitorService.cpuPercent) + "% "
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("cpu")
                                }
                            }

                            // 3. Temp Capsule: 56°C 
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("temp")
                                implicitHeight: 22
                                implicitWidth: tempLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("temp")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("temp")

                                Text {
                                    id: tempLabel
                                    anchors.centerIn: parent
                                    text: barWindow.sharedTemp + "°C "
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("temp")
                                }
                            }

                            // 4. Memory Capsule: 22% 
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("ram")
                                implicitHeight: 22
                                implicitWidth: memLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("ram")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("ram")

                                Text {
                                    id: memLabel
                                    anchors.centerIn: parent
                                    text: (SystemMonitorService.memPercent) + "% "
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("ram")
                                }
                            }

                            // 5. Swap/Disk Capsule: 8% 󰍛
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("swap")
                                implicitHeight: 22
                                implicitWidth: swapLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("swap")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("swap")

                                Text {
                                    id: swapLabel
                                    anchors.centerIn: parent
                                    text: (SystemMonitorService.swapPercent || 8) + "% 󰍛"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("swap")
                                }
                            }

                            // 6. Volume Capsule: 79% 󰕾
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("volume")
                                implicitHeight: 22
                                implicitWidth: volLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("volume")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("volume")

                                Text {
                                    id: volLabel
                                    anchors.centerIn: parent
                                    readonly property int volPct: (typeof AudioService !== "undefined") ? Math.round(AudioService.volume * 100) : 50
                                    text: volPct + "% " + ((typeof AudioService !== "undefined" && AudioService.muted) ? "󰝟" : "󰕾")
                                    font.family: "Iosevka Nerd Font, monospace"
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("network")
                                implicitHeight: 22
                                implicitWidth: netSpeedLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("network")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("network")

                                Text {
                                    id: netSpeedLabel
                                    anchors.centerIn: parent
                                    text: barWindow.sharedNetSpeed + " 󰕒"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("network")
                                }
                            }

                            // 8. Brightness Capsule: 100% 󰖨
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("brightness")
                                implicitHeight: 22
                                implicitWidth: brightLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("brightness")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("brightness")

                                Text {
                                    id: brightLabel
                                    anchors.centerIn: parent
                                    readonly property int brPct: (typeof BrightnessService !== "undefined") ? Math.round(BrightnessService.screenBrightness * 100) : 100
                                    text: brPct + "% 󰖨"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("brightness")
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

                            // 9. Battery Capsule: 100% 󰁹
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("battery")
                                implicitHeight: 22
                                implicitWidth: batLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("battery")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("battery")

                                Text {
                                    id: batLabel
                                    anchors.centerIn: parent
                                    text: barWindow.sharedBat + "% 󰁹"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("battery")
                                }
                            }

                            // 9.5. Keyboard Layout Capsule: EN / RU
                            Rectangle {
                                id: kbdCapsule
                                visible: AppearanceService.isModuleEnabled("telemetry")
                                implicitHeight: 22
                                implicitWidth: kbdLabel.implicitWidth + 12
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: kbdHover.hovered ? AppearanceService.getWidgetHoverColor("keyboard") : AppearanceService.getWidgetColor("keyboard")
                                border.width: 1
                                border.color: kbdHover.hovered ? Qt.lighter(AppearanceService.getWidgetBorderColor("keyboard"), 1.2) : AppearanceService.getWidgetBorderColor("keyboard")

                                Text {
                                    id: kbdLabel
                                    anchors.centerIn: parent
                                    text: barWindow.currentLayoutShort + " 󰌌"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: AppearanceService.getWidgetTextColor("keyboard")
                                }

                                HoverHandler { id: kbdHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: function(mouse) {
                                        if (mouse.button === Qt.RightButton) {
                                            kbdSettingsProc.running = true;
                                        } else {
                                            kbdSwitchProc.running = true;
                                        }
                                    }
                                }


                                Process {
                                    id: kbdSwitchProc
                                    command: ["hyprctl", "switchxkblayout", "at-translated-set-2-keyboard", "next"]
                                    running: false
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
                                implicitHeight: 22
                                implicitWidth: 30
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: archHover.hovered ? AppearanceService.getWidgetHoverColor("launcher") : AppearanceService.getWidgetColor("launcher")
                                border.width: 1
                                border.color: archHover.hovered ? Qt.lighter(AppearanceService.getWidgetBorderColor("launcher"), 1.25) : AppearanceService.getWidgetBorderColor("launcher")

                                Image {
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 15
                                    sourceSize: Qt.size(66, 45)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: {
                                        const c = encodeURIComponent(AppearanceService.getWidgetTextColor("launcher"));
                                        return "data:image/svg+xml;utf8,<svg viewBox=\"16 110 480 292\" xmlns=\"http://www.w3.org/2000/svg\"><g transform=\"translate(256 256) scale(1.15) translate(-256 -256)\"><ellipse cx=\"256\" cy=\"256\" rx=\"205\" ry=\"52\" transform=\"rotate(-22 256 256)\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\" stroke-linecap=\"round\"/><circle cx=\"256\" cy=\"256\" r=\"128\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\"/><path d=\"M 256.0,156.0 L 342.6,206.0 L 342.6,306.0 L 256.0,356.0 L 169.4,306.0 L 169.4,206.0 Z\" fill=\"none\" stroke=\"" + c + "\" stroke-width=\"24\" stroke-linejoin=\"round\"/></g></svg>";
                                    }
                                }

                                HoverHandler { id: archHover }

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
                                implicitHeight: 24
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vArchHover.hovered ? Qt.lighter(AppearanceService.barWidgetActiveColor, 1.25) : AppearanceService.barWidgetActiveColor
                                border.width: 1
                                border.color: Qt.lighter(AppearanceService.barWidgetBorderColor, 1.2)

                                Image {
                                    anchors.centerIn: parent
                                    width: 18
                                    height: 18
                                    sourceSize: Qt.size(36, 36)
                                    source: "file://" + Quickshell.env("HOME") + "/.local/share/pixmaps/quasar.svg"
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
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
                                implicitWidth: 28
                                implicitHeight: vWsCol.implicitHeight + 6
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: "#1b281e"
                                border.width: 1
                                border.color: "#3f543c"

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

                                            implicitWidth: 22
                                            implicitHeight: 18
                                            radius: 3
                                            color: isCurrent ? AppearanceService.barWidgetActiveColor : (vWsHover.hovered ? "#2b3d2f" : "transparent")

                                            Text {
                                                anchors.centerIn: parent
                                                text: vWsBtn.wsId
                                                font.family: "Iosevka Nerd Font, monospace"
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: vWsBtn.isCurrent ? AppearanceService.barWidgetTextColor : AppearanceService.barWidgetColor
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
                                implicitWidth: 18
                                implicitHeight: 1
                                color: "#3f543c"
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
                            }

                            // Divider between Menus and Window Title (Hidden)
                            Rectangle {
                                visible: false
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 18
                                implicitHeight: 1
                                color: "#3f543c"
                            }

                            // Active Window Retro Capsule
                            Rectangle {
                                id: vWinBadge
                                visible: AppearanceService.isModuleEnabled("windowTitle")
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 28
                                Layout.fillHeight: true
                                Layout.maximumHeight: 220
                                Layout.minimumHeight: 60
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vWinHover.hovered ? "#2b3d2f" : "#1b281e"
                                border.width: 1
                                border.color: vWinHover.hovered ? "#7ba273" : "#3f543c"
                                clip: true

                                Item {
                                    anchors.centerIn: parent
                                    width: vWinBadge.height
                                    height: vWinBadge.width
                                    rotation: 90

                                    Text {
                                        anchors.centerIn: parent
                                        text: barWindow.formattedWindowTitle
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#cbe3c3"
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
                                implicitWidth: 32
                                implicitHeight: 30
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

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: GlobalService.overviewOpen ? -1 : 0
                                    iconSize: 18
                                    text: "select_window"
                                    color: AppearanceService.barWidgetTextColor
                                }

                                // Active Indicator Pill
                                Rectangle {
                                    visible: GlobalService.overviewOpen
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitHeight: 2
                                    implicitWidth: 14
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
                                implicitWidth: 16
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
                                    border.width: 1
                                    border.color: {
                                        if (isActiveWindow) return Qt.lighter(AppearanceService.getWidgetBorderColor("dock"), 1.25);
                                        if (vDockBtnHover.hovered) return Qt.lighter(AppearanceService.getWidgetBorderColor("dock"), 1.18);
                                        return AppearanceService.getWidgetBorderColor("dock");
                                    }

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    property bool menuOpen: false
                                    onMenuOpenChanged: {
                                        if (menuOpen) barWindow.openDockMenusCount++;
                                        else barWindow.openDockMenusCount = Math.max(0, barWindow.openDockMenusCount - 1);
                                    }
                                    readonly property string iconResolved: barWindow.getTaskbarAppIcon(modelData.appId, modelData.clientClass)

                                    Item {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: vAppDockBtn.isRunning ? -1 : 0
                                        width: 20
                                        height: 20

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
                                            iconSize: 16
                                            text: barWindow.getTaskbarMaterialSymbol(modelData.appId, modelData.clientClass)
                                            color: AppearanceService.barWidgetTextColor
                                        }
                                    }

                                    // Running Indicator Pill
                                    Rectangle {
                                        visible: vAppDockBtn.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 2
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        implicitHeight: 2
                                        implicitWidth: vAppDockBtn.isActiveWindow ? (AppearanceService.barDockRoundIcons ? 10 : 14) : (AppearanceService.barDockRoundIcons ? 5 : 7)
                                        radius: 1
                                        color: AppearanceService.barWidgetTextColor

                                        Behavior on implicitWidth {
                                            NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                                        }
                                    }

                                    // Direct left-click Pin Badge on Hover (for unpinned running apps)
                                    Rectangle {
                                        visible: vDockBtnHover.hovered && vAppDockBtn.isRunning && !vAppDockBtn.isPinned
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 1
                                        width: 12
                                        height: 12
                                        radius: 6
                                        color: vPinBadgeMouse.containsMouse ? AppearanceService.colPrimary : Qt.rgba(0, 0, 0, 0.75)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.5)
                                        z: 10

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            iconSize: 8
                                            text: "keep"
                                            color: vPinBadgeMouse.containsMouse ? "#000000" : "#ffffff"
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
                                implicitHeight: 24
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("media")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("media")

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    iconSize: 14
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("cpu")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("cpu")
                                border.width: AppearanceService.barWidgetFrames ? 1 : 0
                                border.color: AppearanceService.getWidgetBorderColor("cpu")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: ""
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.getWidgetTextColor("cpu")
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (SystemMonitorService.cpuPercent) + "%"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.getWidgetTextColor("cpu")
                                    }
                                }
                            }

                            // Temp Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("temp")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("temp")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("temp")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: ""
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: barWindow.sharedTemp + "°"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Memory Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("ram")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("ram")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("ram")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: ""
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (SystemMonitorService.memPercent) + "%"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Swap Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("swap")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("swap")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("swap")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰍛"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (SystemMonitorService.swapPercent || 8) + "%"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Net Speed Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("network")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("network")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("network")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰕒"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: {
                                            let s = barWindow.sharedNetSpeed.replace("kB/s", "k").replace("MB/s", "M");
                                            return s.length > 5 ? s.substring(0, 5) : s;
                                        }
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Brightness Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("brightness")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("brightness")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("brightness")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰖨"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        readonly property int brPct: (typeof BrightnessService !== "undefined") ? Math.round(BrightnessService.screenBrightness * 100) : 100
                                        text: brPct + "%"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("volume")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("volume")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("volume")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: (typeof AudioService !== "undefined" && AudioService.muted) ? "󰝟" : "󰕾"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        readonly property int volPct: (typeof AudioService !== "undefined") ? Math.round(AudioService.volume * 100) : 50
                                        text: volPct + "%"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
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

                            // Battery Pill
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("battery")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("battery")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("battery")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "󰁹"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: barWindow.sharedBat + "%"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                }
                            }

                            // Vertical Date Capsule
                            Rectangle {
                                visible: AppearanceService.isModuleEnabled("telemetry")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 28
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("date")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("date")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        id: vDateD
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Qt.formatDate(new Date(), "dd")
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        id: vDateM
                                        Layout.alignment: Qt.AlignHCenter
                                        text: LocaleService.formatDate(new Date(), "MMM")
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 8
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("clock")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 30
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: AppearanceService.getWidgetColor("clock")
                                border.width: 1
                                border.color: AppearanceService.getWidgetBorderColor("clock")

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        id: vClockH
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Qt.formatTime(new Date(), "hh")
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: AppearanceService.barWidgetTextColor
                                    }
                                    Text {
                                        id: vClockM
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Qt.formatTime(new Date(), "mm")
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 10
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
                                visible: AppearanceService.isModuleEnabled("telemetry") && AppearanceService.isTelemetryEnabled("keyboard")
                                Layout.alignment: Qt.AlignHCenter
                                implicitHeight: 22
                                implicitWidth: 28
                                radius: ((AppearanceService.barWidgetRadius !== undefined) ? AppearanceService.barWidgetRadius : 4)
                                color: vKbdHover.hovered ? AppearanceService.getWidgetHoverColor("keyboard") : AppearanceService.getWidgetColor("keyboard")
                                border.width: 1
                                border.color: vKbdHover.hovered ? Qt.lighter(AppearanceService.getWidgetBorderColor("keyboard"), 1.2) : AppearanceService.getWidgetBorderColor("keyboard")

                                Text {
                                    anchors.centerIn: parent
                                    text: (barWindow.kbdLayout || "EN").toUpperCase()
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: AppearanceService.barWidgetTextColor
                                }

                                HoverHandler { id: vKbdHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.LeftButton) kbdSwitchProc.running = true;
                                        else if (mouse.button === Qt.RightButton) kbdSettingsProc.running = true;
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
