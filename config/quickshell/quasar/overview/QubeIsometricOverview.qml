pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

Item {
    id: root

    property var screen

    /// True while this overview is still being drawn, which outlasts
    /// GlobalService.overviewOpen by the length of the closing animation.
    /// The window previews hang off this rather than off the open flag: gated
    /// on "open" they went black the instant the close began, and what faded
    /// out was a set of empty frames instead of the desktop.
    property bool stillDrawn: true

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.screen)
    property color baseColor: Qt.rgba(1.0, 1.0, 1.0, 1.0)

    // =========================================================================
    // 3D Isometric Drag & Drop State (Elevated Volumetric Dragging)
    // =========================================================================
    property bool isDragging: false
    property var draggedWinData: null
    property var draggedToplevel: null
    property string draggedAddress: ""
    property int draggedSourceWs: -1
    property real dragGroundX: 0
    // Откуда начали тащить — нужно, чтобы понять направление переноса внутри
    // своего же воркспейса.
    property real dragStartGroundX: 0
    property real dragStartGroundY: 0
    property real dragGroundY: 0
    property real dragOffsetBaseX: 0
    property real dragOffsetBaseY: 0
    property real draggedWidth: 100
    property real draggedHeight: 60
    property int hoveredWs: -1

    // Разрешение монитора для масштабирования окон
    readonly property real monW: root.monitor?.width ?? 1920
    readonly property real monH: root.monitor?.height ?? 1080

    // -------------------------------------------------------------------------
    // Размер изометрической сетки (увеличен в 1.5 раза)
    // -------------------------------------------------------------------------
    readonly property real cardSide: Math.min(width * 0.12, height * 0.21)

    readonly property real diamondWidth: cardSide * Math.SQRT2
    readonly property real diamondHeight: diamondWidth * 0.54

    readonly property real basisX: diamondWidth * 0.55
    readonly property real basisY: diamondHeight * 0.55

    readonly property real gridOriginX: width / 2
    readonly property real gridOriginY: height / 2

    // -------------------------------------------------------------------------
    // Самодостаточный сборщик окон Hyprland (zero external dependency)
    // -------------------------------------------------------------------------
    property var windowList: []

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.windowList = JSON.parse(text) || [];
                } catch (e) {
                    console.warn("Failed to parse hyprctl clients JSON:", e);
                }
            }
        }
    }

    function normalizeAddr(addr) {
        if (!addr) return "";
        let s = String(addr).trim();
        if (s.startsWith("0x") || s.startsWith("0X")) {
            s = s.substring(2);
        } else if (/^\d+$/.test(s)) {
            try {
                s = BigInt(s).toString(16);
            } catch (e) {}
        }
        return s.toLowerCase();
    }

    function resolveAppIcon(cls, initCls, title) {
        if (!cls && !initCls) return "";

        // 1. Unified Quasar icon service first
        if (typeof AppearanceService !== "undefined" && AppearanceService.taskbarIcon) {
            const taskIcon = AppearanceService.taskbarIcon(initCls, cls);
            if (taskIcon && taskIcon !== "") return taskIcon;
        }

        const raw = String(cls || initCls || "");
        const c = raw.toLowerCase();

        // 2. Curated fallback map
        const map = {
            "chatgpt": "file:///usr/share/pixmaps/chatgpt.png",
            "sober": "file:///usr/share/icons/breeze-plus/apps/48/org.vinegarhq.Sober.svg",
            "org.vinegarhq.sober": "file:///usr/share/icons/breeze-plus/apps/48/org.vinegarhq.Sober.svg",
            "codium": "vscodium", "vscodium": "vscodium", "code": "visual-studio-code", "code-oss": "vscodium",
            "kitty": "kitty", "foot": "foot", "alacritty": "Alacritty", "wezterm": "org.wezfurlong.wezterm",
            "antigravity": "antigravity", "google-chrome": "google-chrome", "chromium": "chromium",
            "brave-browser": "brave-browser", "vivaldi-stable": "vivaldi", "vivaldi": "vivaldi",
            "zen": "zen-browser", "zen-browser": "zen-browser", "firefox": "firefox",
            "telegram": "telegram", "telegram-desktop": "telegram", "org.telegram.desktop": "telegram",
            "spotify": "spotify", "discord": "discord", "vesktop": "vesktop",
            "notion": "notion-app", "kdesystemsettings": "systemsettings", "systemsettings": "systemsettings",
            "org.kde.dolphin": "system-file-manager", "dolphin": "system-file-manager",
            "thunar": "system-file-manager", "nautilus": "org.gnome.Nautilus",
            "org.quasar.settings": "preferences-system"
        };
        const target = map[c] || map[raw] || c;
        if (target.startsWith("file://") || target.startsWith("/")) return target;

        // 3. Quickshell theme search across multiple variants
        const candidates = [target, raw, c];
        const dotParts = raw.split(".");
        if (dotParts.length > 1) {
            candidates.push(dotParts[dotParts.length - 1]);
            candidates.push(dotParts[dotParts.length - 1].toLowerCase());
        }

        for (let i = 0; i < candidates.length; i++) {
            const name = candidates[i];
            if (!name) continue;
            try {
                const res = Quickshell.iconPath(name, "");
                if (res && res !== "" && res.indexOf("application-x-executable") === -1) return res;
            } catch (e) {}
        }

        return Quickshell.iconPath(c, "application-x-executable");
    }

    function matchesAppId(a, b) {
        if (!a || !b) return false;
        a = String(a).toLowerCase();
        b = String(b).toLowerCase();
        if (a === b) return true;
        const clean = s => s.replace(/^org\.[^.]+\./, "")
                            .replace(/-desktop$/, "")
                            .replace(/-browser$/, "")
                            .replace(/-stable$/, "")
                            .replace(/-bin$/, "");
        if (clean(a) === clean(b)) return true;
        if (a.includes(b) || b.includes(a)) return true;
        return false;
    }

    /// Растёт при каждом открытии обзора, а также подключении и отключении монитора;
    /// от него форсированно пересоздаются захваты миниатюр.
    property int captureEpoch: 0

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.captureEpoch++;
            root.updateWindowList();
        }
    }

    function updateWindowList(): void {
        if (!clientsProc.running) {
            clientsProc.running = true;
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["openlayer", "closelayer", "screencast"].includes(event.name)) return;
            if (event.name.startsWith("monitoradded") || event.name.startsWith("monitorremoved") || event.name.startsWith("focusedmon"))
                root.captureEpoch++;
            root.updateWindowList();
        }
    }

    Connections {
        target: GlobalService
        function onOverviewOpenChanged() {
            if (GlobalService.overviewOpen) {
                root.captureEpoch++;
                root.updateWindowList();
            } else {
                root.cancelWindowDrag();
            }
        }
    }

    Component.onCompleted: updateWindowList()

    function findWorkspaceAt(rx, ry) {
        var bestWs = -1;
        var bestDist = 999999;
        for (var i = 0; i < cardsRepeater.count; ++i) {
            var card = cardsRepeater.itemAt(i);
            if (!card) continue;
            var cx = card.mappedX;
            var cy = card.mappedY;
            var dx = Math.abs(rx - cx);
            var dy = Math.abs(ry - cy);
            var halfW = root.diamondWidth * 0.55;
            var halfH = root.diamondHeight * 0.55;
            var rhombDist = (dx / halfW) + (dy / halfH);
            if (rhombDist <= 1.25 && rhombDist < bestDist) {
                bestDist = rhombDist;
                bestWs = card.workspaceId;
            }
        }
        return bestWs;
    }

    function startWindowDrag(winData, toplevel, sourceWs, centerPtX, centerPtY, cursorPtX, cursorPtY, w, h) {
        draggedWinData = winData;
        draggedToplevel = toplevel;
        draggedAddress = (winData && winData.address) ? String(winData.address) : "";
        draggedSourceWs = sourceWs;
        draggedWidth = Math.max(100, w);
        draggedHeight = Math.max(100, h);
        dragOffsetBaseX = centerPtX - cursorPtX;
        dragOffsetBaseY = centerPtY - cursorPtY;
        dragGroundX = centerPtX;
        dragStartGroundX = centerPtX;
        dragStartGroundY = centerPtY;
        dragGroundY = centerPtY;
        isDragging = true;
        hoveredWs = findWorkspaceAt(dragGroundX, dragGroundY);
    }

    function updateWindowDrag(cursorPtX, cursorPtY) {
        if (!isDragging) return;
        dragGroundX = cursorPtX + dragOffsetBaseX;
        dragGroundY = cursorPtY + dragOffsetBaseY;
        hoveredWs = findWorkspaceAt(dragGroundX, dragGroundY);
    }

    /// Куда потащили — в осях самого воркспейса, а не экрана.
    ///
    /// Платформы нарисованы в изометрии: вправо по экрану — это наискось по
    /// рабочему столу. Сдвиг на экране (dx, dy) раскладывается по осям плиты
    /// через её же базис, который используется для расстановки платформ:
    ///
    ///     dx = (u - v) * basisX
    ///     dy = (u + v) * basisY
    ///
    /// откуда u — это «вправо» по столу, v — «вниз». Берём ту ось, по которой
    /// ушли дальше; если не ушли никуда — направления нет.
    function dragDirection(dx: real, dy: real): string {
        if (basisX <= 0 || basisY <= 0) return "";
        const u = (dx / basisX + dy / basisY) / 2;
        const v = (dy / basisY - dx / basisX) / 2;
        // Порог в четверть плиты: случайное дрожание руки не должно
        // перекладывать окна.
        if (Math.max(Math.abs(u), Math.abs(v)) < 0.25) return "";
        if (Math.abs(u) >= Math.abs(v))
            return u > 0 ? "right" : "left";
        return v > 0 ? "down" : "up";
    }

    function finishWindowDrag() {
        if (!isDragging) return;
        var targetWs = hoveredWs;
        var addr = draggedAddress;
        var srcWs = draggedSourceWs;
        var dx = dragGroundX - dragStartGroundX;
        var dy = dragGroundY - dragStartGroundY;

        isDragging = false;
        draggedWinData = null;
        draggedToplevel = null;
        draggedAddress = "";
        hoveredWs = -1;

        if (targetWs > 0 && targetWs !== srcWs && addr !== "") {
            // Optimistic update for 0ms instant UI reaction
            var updated = [];
            for (var k = 0; k < root.windowList.length; ++k) {
                var w = Object.assign({}, root.windowList[k]);
                if (String(w.address) === addr) {
                    w.workspace = Object.assign({}, w.workspace, { id: targetWs });
                    w.workspaceId = targetWs;
                }
                updated.push(w);
            }
            root.windowList = updated;

            // The Lua call above is the move. The classic dispatcher used to be
            // sent after it as a fallback, but this Hyprland parses dispatches
            // as Lua: it answered every drag with "')' expected near '9'" and
            // did nothing except fill the log.
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${targetWs}, follow = false, window = "address:${addr}" })`);
            updateWindowList();
        } else if (targetWs > 0 && targetWs === srcWs && addr !== "") {
            // Бросили на свою же плиту.
            //
            // Раньше этот случай просто отбрасывался условием
            // `targetWs !== srcWs`: окно возвращалось на место, и переставить
            // окна внутри одного стола было нельзя вовсе.
            //
            // Раскладка тут мозаичная, свободных координат у окна нет, поэтому
            // перенос — это шаг в сторону соседа, а не «положить сюда». Куда
            // именно, решает направление жеста.
            const dir = root.dragDirection(dx, dy);
            if (dir !== "") {
                // Сначала фокус, потом шаг — и шаг без аргумента window.
                //
                // Форму `move({ direction = ..., window = ... })` проверить
                // было не на чем: ни на одном столе сейчас нет двух плиточных
                // окон, а Hyprland на аргументы, которых не понимает, отвечает
                // «ok» и молча ничего не делает. Направленный перенос всегда
                // работает с окном в фокусе — эта форма и используется в
                // keybinds.lua, — поэтому берём её, а не ту, за которую нельзя
                // поручиться.
                Hyprland.dispatch(`hl.dsp.focus({ window = "address:${addr}" })`);
                Hyprland.dispatch(`hl.dsp.window.move({ direction = "${dir}" })`);
                updateWindowList();
            }
        }
    }

    function cancelWindowDrag() {
        isDragging = false;
        draggedWinData = null;
        draggedToplevel = null;
        draggedAddress = "";
        hoveredWs = -1;
    }

    function centerX(row, col) {
        return gridOriginX + (col - row) * basisX;
    }

    function centerY(row, col) {
        return gridOriginY + (row + col - 2) * basisY;
    }

    function updateAllLabelCenters() {
        for (var i = 0; i < cardsRepeater.count; ++i) {
            var item = cardsRepeater.itemAt(i);
            if (item) item.updateCenter();
        }
    }

    onWidthChanged: updateAllLabelCenters()
    onHeightChanged: updateAllLabelCenters()
    onDiamondWidthChanged: updateAllLabelCenters()
    onDiamondHeightChanged: updateAllLabelCenters()
    onBasisXChanged: updateAllLabelCenters()
    onBasisYChanged: updateAllLabelCenters()

    // Прозрачный фон без затемнения экрана
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        z: -999
    }

    MouseArea {
        anchors.fill: parent
        z: -998
        onClicked: GlobalService.closeOverview()
    }

    // =========================================================================
    // 3D Isometric Platforms with In-Plane Windows
    // =========================================================================
    Item {
        id: grid
        anchors.fill: parent

        Repeater {
            id: cardsRepeater
            model: [1, 2, 3, 4, 5, 6, 7, 8, 9]

            delegate: Item {
                id: cardContainer
                required property int index
                required property var modelData

                readonly property int row: Math.floor(index / 3)
                readonly property int col: index % 3
                readonly property int depthZ: row + col
                readonly property int workspaceId: modelData

                width: root.cardSide
                height: root.cardSide

                x: root.centerX(row, col) - width / 2
                y: root.centerY(row, col) - height / 2

                z: isActive ? 100 : depthZ

                property bool isActive: {
                    const currentWs = root.monitor?.activeWorkspace?.id
                        ?? Hyprland.focusedWorkspace?.id
                        ?? 1;
                    return Number(currentWs) === Number(modelData);
                }

                property real activeState: isActive ? 1.0 : 0.0

                Behavior on activeState {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                }

                transform: [
                    Rotation {
                        origin.x: cardContainer.width / 2
                        origin.y: cardContainer.height / 2
                        axis { x: 0; y: 0; z: 1 }
                        angle: 45
                    },
                    Scale {
                        origin.x: cardContainer.width / 2
                        origin.y: cardContainer.height / 2
                        xScale: 1.0
                        yScale: 0.54
                    }
                ]

                property real mappedX: 0
                property real mappedY: 0

                function updateCenter() {
                    var pt = cardContainer.mapToItem(root, width / 2, height / 2);
                    mappedX = pt.x;
                    mappedY = pt.y;
                }

                onXChanged: updateCenter()
                onYChanged: updateCenter()
                onWidthChanged: updateCenter()
                onHeightChanged: updateCenter()

                Component.onCompleted: updateCenter()

                readonly property var wsWindows: root.windowList.filter(function(w) {
                    return w && (w.workspace ? w.workspace.id : w.workspaceId) === cardContainer.workspaceId;
                })
                readonly property bool hasWindows: wsWindows.length > 0
                readonly property bool wsDropTarget: root.isDragging && root.hoveredWs === cardContainer.workspaceId

                scale: wsDropTarget ? 1.05 : 1.0
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                // 0. Тёмная стеклянная подложка платформы для четкого силуэта ромба
                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: cardContainer.wsDropTarget 
                        ? Qt.rgba(AppearanceService.colPrimary.r, AppearanceService.colPrimary.g, AppearanceService.colPrimary.b, 0.28)
                        : (cardContainer.isActive ? Qt.rgba(0.08, 0.06, 0.14, 0.55) : Qt.rgba(0.04, 0.04, 0.08, 0.38))
                    border.width: cardContainer.wsDropTarget ? 3 : 1
                    border.color: cardContainer.wsDropTarget 
                        ? AppearanceService.colPrimary 
                        : (cardContainer.hasWindows ? "transparent" : (cardContainer.isActive ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.35)))
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                }

                // 1. Неоновая рамка платформы (ShaderEffect) - только для пустых платформ
                ShaderEffect {
                    anchors.fill: parent
                    visible: !cardContainer.hasWindows && !cardContainer.wsDropTarget
                    property real u_activeState: cardContainer.activeState
                    property color u_color: root.baseColor
                    vertexShader: "shaders/sandbox.vert.qsb"
                    fragmentShader: "shaders/sandbox.frag.qsb"
                }

                // 2. Холст рабочего стола (занимает ровно всё внутреннее пространство карточки)
                Item {
                    id: workspaceCanvas
                    clip: true
                    
                    width: root.monW
                    height: root.monH

                    transform: Scale {
                        origin.x: 0
                        origin.y: 0
                        xScale: cardContainer.width / root.monW
                        yScale: cardContainer.height / root.monH
                    }

                    Repeater {
                        model: cardContainer.wsWindows

                        delegate: Item {
                            id: windowDelegate
                            required property var modelData
                            readonly property var winData: modelData

                            readonly property var toplevelObj: {
                                if (!winData) return null;
                                if (typeof ToplevelManager === "undefined" || !ToplevelManager.toplevels || !ToplevelManager.toplevels.values)
                                    return null;

                                const vals = ToplevelManager.toplevels.values;
                                const targetAddr = root.normalizeAddr(winData.address);

                                // 1. Точный поиск по адресу через прикреплённый HyprlandToplevel (если поддерживается)
                                for (var i = 0; i < vals.length; ++i) {
                                    var top = vals[i];
                                    if (!top) continue;
                                    if (top.HyprlandToplevel && root.normalizeAddr(top.HyprlandToplevel.address) === targetAddr) {
                                        return top;
                                    }
                                }

                                // 2. Сопоставление по appId и title с учётом дубликатов (как в WindowsOverview / GnomeOverview)
                                const winClass = String(winData.class || "").toLowerCase();
                                const winTitle = String(winData.title || "").toLowerCase();
                                let myOccurrence = 0;
                                for (let k = 0; k < root.windowList.length; k++) {
                                    if (root.windowList[k].address === winData.address) break;
                                    const c = String(root.windowList[k].class || "").toLowerCase();
                                    const t = String(root.windowList[k].title || "").toLowerCase();
                                    if ((c === winClass || root.matchesAppId(c, winClass)) && (t === winTitle || winTitle === "~")) {
                                        myOccurrence++;
                                    }
                                }

                                let seen = 0;
                                for (var j = 0; j < vals.length; ++j) {
                                    var t = vals[j];
                                    if (!t) continue;
                                    let topClass = String(t.appId || "").toLowerCase();
                                    let topTitle = String(t.title || "").toLowerCase();
                                    if ((topClass === winClass || root.matchesAppId(topClass, winClass))
                                        && (topTitle === winTitle || winTitle === "~" || winTitle.length === 0)) {
                                        if (seen === myOccurrence) return t;
                                        seen++;
                                    }
                                }

                                // 3. Фолбек: сопоставление чисто по appId
                                for (var m = 0; m < vals.length; ++m) {
                                    var candidate = vals[m];
                                    if (!candidate) continue;
                                    let candClass = String(candidate.appId || "").toLowerCase();
                                    if (candClass === winClass || root.matchesAppId(candClass, winClass)) {
                                        return candidate;
                                    }
                                }
                                return null;
                            }

                            readonly property real winRawX: (winData && winData.at) ? winData.at[0] : 0
                            readonly property real winRawY: (winData && winData.at) ? winData.at[1] : 0
                            readonly property real monOffsetX: root.monitor?.x ?? 0
                            readonly property real monOffsetY: root.monitor?.y ?? 0

                            // Защита от смещения окон при отключении внешнего монитора:
                            // Если окно осталось с координатами отключенного экрана (>= monW или < 0),
                            // проецируем его локально внутрь холста [0, monW):
                            readonly property real localX: {
                                var relX = winRawX - monOffsetX;
                                if (relX < 0 || relX >= root.monW) {
                                    relX = ((relX % Math.max(1, root.monW)) + root.monW) % root.monW;
                                }
                                return Math.max(0, Math.min(root.monW - 20, relX));
                            }

                            readonly property real localY: {
                                var relY = winRawY - monOffsetY;
                                if (relY < 0 || relY >= root.monH) {
                                    relY = ((relY % Math.max(1, root.monH)) + root.monH) % root.monH;
                                }
                                return Math.max(0, Math.min(root.monH - 20, relY));
                            }

                            readonly property real winW: {
                                var rawW = (winData && winData.size) ? winData.size[0] : 100;
                                return Math.max(20, Math.min(root.monW - localX, rawW));
                            }

                            readonly property real winH: {
                                var rawH = (winData && winData.size) ? winData.size[1] : 100;
                                return Math.max(20, Math.min(root.monH - localY, rawH));
                            }

                            x: localX
                            y: localY
                            width: winW
                            height: winH

                            Rectangle {
                                id: winBox
                                width: parent.width
                                height: parent.height
                                x: 0
                                y: 0
                                radius: 8
                                color: "#141716"
                                border.color: cardContainer.isActive ? AppearanceService.colPrimary : Qt.rgba(1.0, 1.0, 1.0, 0.85)
                                border.width: Math.max(2, Math.ceil(3.2 / (cardContainer.width / root.monW)))
                                clip: true

                                readonly property string windowAddress: (winData && winData.address) ? String(winData.address) : ""
                                readonly property bool isThisDragged: root.isDragging && root.draggedAddress === windowAddress

                                opacity: isThisDragged ? 0.22 : 1.0
                                Behavior on opacity { NumberAnimation { duration: 120 } }

                                // Реальный скриншот окна (ScreencopyView)
                                // Пересоздаётся при открытии обзора и смене мониторов (root.captureEpoch)
                                Loader {
                                    id: capture
                                    anchors.fill: parent
                                    active: root.stillDrawn && windowDelegate.toplevelObj !== null
                                    readonly property int epoch: root.captureEpoch
                                    onEpochChanged: {
                                        if (active) {
                                            active = false;
                                            active = true;
                                        }
                                    }
                                    sourceComponent: ScreencopyView {
                                        anchors.fill: parent
                                        captureSource: windowDelegate.toplevelObj
                                        live: !winBox.isThisDragged
                                        paintCursor: false
                                        visible: hasContent
                                    }
                                }

                                // Иконка приложения как фолбек (всегда масштабируется в честные ~46px экрана)
                                Image {
                                    id: fallbackIcon
                                    anchors.centerIn: parent
                                    readonly property real currentScale: (cardContainer.width / root.monW)
                                    readonly property real desiredScreenSize: 46
                                    readonly property real computedSize: currentScale > 0
                                        ? Math.min(parent.width * 0.45, parent.height * 0.45, desiredScreenSize / currentScale)
                                        : Math.min(parent.width * 0.45, parent.height * 0.45, 380)

                                    width: computedSize
                                    height: computedSize
                                    source: root.resolveAppIcon(winData.class, winData.initialClass, winData.title)
                                    fillMode: Image.PreserveAspectFit
                                    opacity: 0.90
                                    visible: !windowDelegate.toplevelObj
                                             || !(capture.item && capture.item.hasContent)
                                }

                                // Подсветка при наведении
                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: winMouseArea.containsMouse ? "#26ffffff" : "transparent"
                                }

                                ToolTip {
                                    visible: winMouseArea.containsMouse && !root.isDragging
                                    text: `${winData.title || ""}\n[${winData.class || ""}]`
                                    delay: 250
                                }

                                MouseArea {
                                    id: winMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                    property point pressLocalPos: Qt.point(0, 0)
                                    property bool draggingStarted: false

                                    onPressed: (mouse) => {
                                        pressLocalPos = Qt.point(mouse.x, mouse.y);
                                        draggingStarted = false;
                                    }

                                    onPositionChanged: (mouse) => {
                                        if (!pressed) return;
                                        var dx = mouse.x - pressLocalPos.x;
                                        var dy = mouse.y - pressLocalPos.y;
                                        if (!draggingStarted && Math.hypot(dx, dy) > 6) {
                                            draggingStarted = true;
                                            var centerPt = windowDelegate.mapToItem(root, windowDelegate.width / 2, windowDelegate.height / 2);
                                            var curRootPt = windowDelegate.mapToItem(root, mouse.x, mouse.y);
                                            root.startWindowDrag(
                                                winData,
                                                windowDelegate.toplevelObj,
                                                cardContainer.workspaceId,
                                                centerPt.x,
                                                centerPt.y,
                                                curRootPt.x,
                                                curRootPt.y,
                                                windowDelegate.width,
                                                windowDelegate.height
                                            );
                                        }
                                        if (draggingStarted) {
                                            var curPt = windowDelegate.mapToItem(root, mouse.x, mouse.y);
                                            root.updateWindowDrag(curPt.x, curPt.y);
                                        }
                                    }

                                    onReleased: (mouse) => {
                                        if (draggingStarted) {
                                            root.finishWindowDrag();
                                            draggingStarted = false;
                                        } else {
                                            if (winData && winData.address) {
                                                if (winData.workspace && winData.workspace.id) {
                                                    Hyprland.dispatch(`hl.dsp.focus({workspace = ${winData.workspace.id}})`);
                                                }
                                                Hyprland.dispatch(`hl.dsp.focus({window = 'address:${winData.address}'})`);
                                            }
                                            GlobalService.closeOverview();
                                        }
                                    }

                                    onCanceled: {
                                        if (draggingStarted) {
                                            root.cancelWindowDrag();
                                            draggingStarted = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Клик по свободной области карточки переключает воркспейс
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        Hyprland.dispatch(`hl.dsp.focus({workspace = ${modelData}})`);
                        GlobalService.closeOverview();
                    }
                }

            }
        }
    }

    // =========================================================================
    // 2D Overlay: Номера воркспейсов
    // =========================================================================
    Item {
        id: labelsOverlay
        anchors.fill: parent
        z: 500

        Repeater {
            model: cardsRepeater.count

            delegate: Item {
                id: workspaceLabelTarget
                required property int index

                property var cardItem: cardsRepeater.itemAt(index)
                readonly property real overlayWidth: root.diamondWidth
                readonly property real overlayHeight: root.diamondHeight
                readonly property bool isHoveredTarget: root.isDragging && root.hoveredWs === (cardItem ? cardItem.workspaceId : -1)

                x: cardItem ? cardItem.mappedX - overlayWidth / 2 : 0
                y: cardItem ? cardItem.mappedY - overlayHeight / 2 : 0
                width: overlayWidth
                height: overlayHeight
                visible: cardItem !== null

                Text {
                    id: labelText
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: -parent.height * 0.14
                    text: cardItem ? cardItem.workspaceId : (index + 1)
                    color: workspaceLabelTarget.isHoveredTarget ? AppearanceService.colPrimary : ((cardItem && cardItem.isActive) ? "#ffffff" : "#88ffffff")
                    font.pixelSize: workspaceLabelTarget.isHoveredTarget ? 18 : 15
                    font.weight: Font.Bold
                    opacity: (workspaceLabelTarget.isHoveredTarget || (cardItem && cardItem.isActive)) ? 1.0 : 0.45
                    z: 50
                    Behavior on font.pixelSize { NumberAnimation { duration: 120 } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
            }
        }
    }

    // =========================================================================
    // 3D Floating Drag Layer (Elevated in Volume above Platforms)
    // =========================================================================
    Item {
        id: dragLayer
        anchors.fill: parent
        z: 9999
        visible: root.isDragging

        property real liftAltitude: root.isDragging ? 60 : 0
        Behavior on liftAltitude {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
            }
        }

        // 1. Ground Footprint / Shadow on the platform plane
        Rectangle {
            id: dragGroundShadow
            z: 1
            x: root.dragGroundX - width / 2
            y: root.dragGroundY - height / 2
            width: root.draggedWidth
            height: root.draggedHeight
            radius: Math.ceil(8 / (root.cardSide / root.monW))
            color: Qt.rgba(0.0, 0.0, 0.0, 0.45)
            border.color: AppearanceService.colPrimary
            border.width: Math.max(2, Math.ceil(2.5 / (root.cardSide / root.monW)))
            opacity: dragLayer.liftAltitude > 5 ? 0.75 : 0.0

            transform: [
                Scale {
                    origin.x: dragGroundShadow.width / 2
                    origin.y: dragGroundShadow.height / 2
                    xScale: root.cardSide / root.monW
                    yScale: root.cardSide / root.monH
                },
                Rotation {
                    origin.x: dragGroundShadow.width / 2
                    origin.y: dragGroundShadow.height / 2
                    axis { x: 0; y: 0; z: 1 }
                    angle: 45
                },
                Scale {
                    origin.x: dragGroundShadow.width / 2
                    origin.y: dragGroundShadow.height / 2
                    xScale: 1.0
                    yScale: 0.54
                }
            ]

            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        // 2. Floating Window (Elevated above all platforms with perimeter accent border)
        Item {
            id: floatingWindowItem
            z: 3
            x: root.dragGroundX - width / 2
            y: root.dragGroundY - height / 2 - dragLayer.liftAltitude
            width: root.draggedWidth
            height: root.draggedHeight

            transform: [
                Scale {
                    origin.x: floatingWindowItem.width / 2
                    origin.y: floatingWindowItem.height / 2
                    xScale: root.cardSide / root.monW
                    yScale: root.cardSide / root.monH
                },
                Rotation {
                    origin.x: floatingWindowItem.width / 2
                    origin.y: floatingWindowItem.height / 2
                    axis { x: 0; y: 0; z: 1 }
                    angle: 45
                },
                Scale {
                    origin.x: floatingWindowItem.width / 2
                    origin.y: floatingWindowItem.height / 2
                    xScale: 1.05
                    yScale: 0.54 * 1.05
                }
            ]

            Rectangle {
                anchors.fill: parent
                radius: Math.ceil(8 / (root.cardSide / root.monW))
                color: "#141716"
                border.color: AppearanceService.colPrimary
                border.width: Math.max(2, Math.ceil(3.5 / (root.cardSide / root.monW)))
                clip: true

                // Screencopy view of the captured window (exact aspect ratio, zero squishing)
                ScreencopyView {
                    id: draggedShot
                    anchors.fill: parent
                    captureSource: root.draggedToplevel
                    live: true
                    paintCursor: false
                    visible: hasContent
                }

                // Fallback app icon
                Image {
                    anchors.centerIn: parent
                    readonly property real currentScale: (root.cardSide / root.monW)
                    readonly property real computedSize: currentScale > 0
                        ? Math.min(parent.width * 0.45, parent.height * 0.45, 52 / currentScale)
                        : Math.min(parent.width * 0.45, parent.height * 0.45, 380)
                    width: computedSize
                    height: computedSize
                    source: root.resolveAppIcon(root.draggedWinData?.class, root.draggedWinData?.initialClass, root.draggedWinData?.title)
                    fillMode: Image.PreserveAspectFit
                    opacity: 0.90
                    visible: !root.draggedToplevel || !draggedShot.hasContent
                }

                // Glossy accent overlay
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Qt.rgba(AppearanceService.colPrimary.r, AppearanceService.colPrimary.g, AppearanceService.colPrimary.b, 0.08)
                }
            }
        }
    }
}
