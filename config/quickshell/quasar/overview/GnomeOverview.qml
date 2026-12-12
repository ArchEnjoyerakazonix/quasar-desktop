pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"

/**
 * GnomeOverview.qml -- the Activities overview, as GNOME lays it out.
 *
 * The thing that makes this layout what it is, and what the first attempt at it
 * got wrong, is that a workspace is drawn as a *desktop*: the wallpaper with the
 * windows sitting on it where they actually are, to scale. Not a grid of cards.
 * So there are two sizes of the same picture --
 *
 *   the strip   small canvases, one per workspace, to pick from;
 *   the stage   the chosen canvas, large, with its neighbours peeking in at the
 *               edges so it reads as one long desk you slide along.
 *
 * Search hands off to Quasar, the launcher this desktop already has.
 */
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
    readonly property real monW: root.monitor?.width ?? 1920
    readonly property real monH: root.monitor?.height ?? 1080
    readonly property real aspect: root.monW / root.monH

    property var clients: []
    property int activeWorkspace: 1
    property int shownWorkspace: 1
    property int selected: -1

    // A video wallpaper cannot be shown in an Image; the canvases fall back to
    // a plain ground rather than a broken source.
    /// Что демон обоев реально держит на экране. Спрашиваем его напрямую,
    /// потому что AppearanceService эти поля заполняет не всегда, и тогда
    /// холсты оставались без обоев — а под ними была чёрная подложка, из-за
    /// чего каждый непокрытый окнами кусок читался как чёрная рамка.
    /// Проверено подстановкой пути вручную: обои появились.
    FileView {
        id: daemonWallpaper
        path: Quickshell.env("HOME") + "/.config/hypr/wallpaper-daemon/config/current.conf"
        watchChanges: true
        onFileChanged: daemonWallpaper.reload()
    }

    readonly property string wallpaper: {
        const still = /\.(png|jpe?g|webp|bmp)$/i;
        const a = String(AppearanceService.wallpaperPath || "");
        if (still.test(a)) return a;
        const b = String(AppearanceService.desktopWallpaper || "");
        if (still.test(b)) return b;
        // Последняя инстанция — файл демона. Видео он тоже может назвать,
        // и тогда обоев в overview не будет: кадр из видео здесь не достать.
        const c = String(daemonWallpaper.text() || "").trim().split("\n")[0].trim();
        return still.test(c) ? c : "";
    }

    readonly property int pad: 24
    // The surface already starts below the bar, so the search field only needs
    // a hairline of clearance -- anything more reads as a gap under the bar.
    readonly property int topPad: 6

    /// Полоса начинается под баром, а не под верхом экрана: оверлей лежит на
    /// весь экран, и без этого отступа верх карточек уезжал под бар. Считается
    /// от настоящей высоты бара, чтобы не разъехаться, если её поменяют; когда
    /// бар снизу или сбоку, отступать не от чего.
    readonly property int barClearance: AppearanceService.barPosition === "top"
        ? Math.max(24, AppearanceService.barCustomHeight)
        : 0
    readonly property int dockReserve: 104
    readonly property int stripH: Math.round(root.height * 0.085)
    readonly property int gap: 16

    // How many empty workspaces trail the used ones. One by default, the way
    // GNOME always keeps a spare; the + button adds more.
    property int spareWorkspaces: 1

    readonly property var workspaces: {
        const seen = {};
        const list = root.clients || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i].workspace;
            if (w && w.id > 0) seen[w.id] = true;
        }
        seen[root.activeWorkspace] = true;
        const ids = Object.keys(seen).map(Number).sort((a, b) => a - b);
        let last = ids.length ? ids[ids.length - 1] : 0;
        for (let k = 0; k < Math.max(1, root.spareWorkspaces); k++)
            ids.push(++last);
        return ids;
    }

    function windowsOn(wsId) {
        const out = [];
        const list = root.clients || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i].workspace;
            if (w && w.id === wsId) out.push(list[i]);
        }
        return out;
    }

    readonly property var shownWindows: root.windowsOn(root.shownWorkspace)

    // ---- data -------------------------------------------------------------
    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text) || [];
                    parsed = parsed.filter(w => w.mapped && !w.hidden
                                           && w.workspace && w.workspace.id > 0);
                    root.clients = parsed;
                } catch (e) {
                    console.warn("GnomeOverview: could not parse hyprctl clients:", e);
                }
            }
        }
    }

    function refresh(): void {
        if (!clientsProc.running)
            clientsProc.running = true;
        root.activeWorkspace = (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace)
            ? Hyprland.focusedWorkspace.id : 1;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["screencast", "openlayer", "closelayer"].includes(event.name)) return;
            root.refresh();
        }
    }

    Connections {
        target: GlobalService
        function onOverviewOpenChanged() {
            if (!GlobalService.overviewOpen) return;
            root.refresh();
            root.shownWorkspace = root.activeWorkspace;
            root.selected = -1;
            root.spareWorkspaces = 1;
            keyHandler.forceActiveFocus();
        }
    }

    Component.onCompleted: refresh()

    /**
     * The Wayland toplevel behind a Hyprland client, so a live capture can be
     * hung on it. Toplevels carry no address, so they are matched on class and
     * title, counting duplicates -- otherwise three terminals all capture the
     * first one. Shared by the strip and the stage; it was written twice and
     * the two copies had already started to differ.
     */
    function toplevelFor(win, list, idx) {
        if (!win || typeof ToplevelManager === "undefined" || !ToplevelManager.toplevels
            || !ToplevelManager.toplevels.values)
            return null;
        const vals = ToplevelManager.toplevels.values;
        const cls = String(win.class || "").toLowerCase();
        const title = String(win.title || "").toLowerCase();
        let mine = 0;
        for (let i = 0; i < idx && i < list.length; i++) {
            if (list[i].class === win.class && list[i].title === win.title) mine++;
        }
        let seen = 0;
        for (let j = 0; j < vals.length; ++j) {
            const t = vals[j];
            if (!t) continue;
            if (String(t.appId || "").toLowerCase() === cls
                && (String(t.title || "").toLowerCase() === title || title === "~")) {
                if (seen === mine) return t;
                seen++;
            }
        }
        return null;
    }

    function focusWindow(win): void {
        if (!win || !win.address) return;
        if (win.workspace && win.workspace.id)
            Hyprland.dispatch(`hl.dsp.focus({workspace = ${win.workspace.id}})`);
        Hyprland.dispatch(`hl.dsp.focus({window = 'address:${win.address}'})`);
        GlobalService.closeOverview();
    }

    function gotoWorkspace(id): void {
        Hyprland.dispatch(`hl.dsp.focus({workspace = ${id}})`);
        GlobalService.closeOverview();
    }

    function stepWorkspace(delta): void {
        const ids = root.workspaces;
        const at = ids.indexOf(root.shownWorkspace);
        root.shownWorkspace = ids[(at + delta + ids.length) % ids.length];
        root.selected = -1;
    }

    // ---- no backdrop ------------------------------------------------------
    // Nothing is painted behind the overview: the search field, the workspace
    // strip and the canvases sit straight on the live desktop. A click on the
    // empty space still closes it, so the dismiss area stays -- transparent.
    MouseArea {
        anchors.fill: parent
        onClicked: GlobalService.closeOverview()
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: GlobalService.overviewOpen

        Keys.onPressed: event => {
            const n = root.shownWindows.length;
            switch (event.key) {
            // Arrows walk the reel of workspaces -- that is the axis this
            // layout is built on. Tab picks a window inside the one you land on.
            case Qt.Key_Left:
            case Qt.Key_Up:
                root.stepWorkspace(-1); event.accepted = true; break;
            case Qt.Key_Right:
            case Qt.Key_Down:
                root.stepWorkspace(1); event.accepted = true; break;
            case Qt.Key_Tab:
                if (n) root.selected = (root.selected + 1) % n;
                event.accepted = true; break;
            case Qt.Key_Backtab:
                if (n) root.selected = (root.selected - 1 + n) % n;
                event.accepted = true; break;
            case Qt.Key_Home:
                root.shownWorkspace = root.workspaces[0];
                root.selected = -1; event.accepted = true; break;
            case Qt.Key_End:
                root.shownWorkspace = root.workspaces[root.workspaces.length - 1];
                root.selected = -1; event.accepted = true; break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (n && root.selected >= 0) root.focusWindow(root.shownWindows[root.selected]);
                else root.gotoWorkspace(root.shownWorkspace);
                event.accepted = true; break;
            case Qt.Key_Escape:
                GlobalService.closeOverview(); event.accepted = true; break;
            }
        }
    }

    // ---- workspace strip --------------------------------------------------
    Row {
        id: strip

        anchors.horizontalCenter: parent.horizontalCenter
        // Опущена к холсту: низ полосы стоит чуть выше его верхней кромки.
        // Ограничение снизу не даёт ей уехать под бар, если холст окажется
        // высоко (маленький экран, крупный док).
        y: Math.max(root.barClearance + root.topPad,
                    stage.y + (stage.height - stage.canvasH) / 2 - root.stripH - 10)
        height: root.stripH
        spacing: 10

        Repeater {
            model: root.workspaces

            delegate: Item {
                id: wsCard

                required property int modelData
                readonly property bool current: wsCard.modelData === root.shownWorkspace

                height: root.stripH
                width: Math.round(root.stripH * root.aspect)

                // Форма карточки. Живёт отдельно от содержимого, потому что
                // служит ему маской: clip в Qt Quick режет по прямоугольнику,
                // а не по скруглению, и картинка обоев закрашивала углы
                // квадратно поверх круглой подложки — скругления не было видно
                // вовсе, хотя radius стоял.
                Rectangle {
                    id: wsShape
                    anchors.fill: parent
                    radius: 14
                    color: "black"
                    visible: false
                    layer.enabled: true
                    layer.samples: 4
                }

                Rectangle {
                    anchors.fill: parent
                    // Форма и её маска обязаны совпадать: разойдись радиусы —
                    // по краю останется полоска неприкрытой подложки.
                    radius: 14
                    color: "#0b0d10"
                    // Обводки у неактивных нет: на тёмной теме
                    // colOutlineVariant читается как чёрная рамка вокруг
                    // каждой карточки, и полоса превращалась в решётку.
                    // Текущий воркспейс по-прежнему обведён акцентом.
                    border.width: wsCard.current ? 2 : 0
                    border.color: AppearanceService.colPrimary
                    clip: true

                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: wsShape
                    }

                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    Image {
                        anchors.fill: parent
                        visible: root.wallpaper !== ""
                        source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }

                    // The windows, where they really are. Neutral glass, not the
                    // accent colour -- filled accent blocks turned every
                    // thumbnail into one flat slab.
                    Repeater {
                        model: root.windowsOn(wsCard.modelData)

                        delegate: Rectangle {
                            id: mini

                            required property var modelData
                            required property int index

                            readonly property real sx: (wsCard.width - 2) / root.monW
                            readonly property real sy: (wsCard.height - 2) / root.monH

                            x: 1 + Math.max(0, ((mini.modelData.at ? mini.modelData.at[0] : 0)
                                                - (root.monitor?.x ?? 0)) * mini.sx)
                            y: 1 + Math.max(0, ((mini.modelData.at ? mini.modelData.at[1] : 0)
                                                - (root.monitor?.y ?? 0)) * mini.sy)
                            width: Math.max(4, (mini.modelData.size ? mini.modelData.size[0] : 100) * mini.sx)
                            height: Math.max(3, (mini.modelData.size ? mini.modelData.size[1] : 100) * mini.sy)
                            radius: 2
                            color: Qt.rgba(0.05, 0.06, 0.08, 0.82)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)
                            clip: true

                            // Live here too: a strip of flat grey boxes says a
                            // workspace is busy, not which workspace it is.
                            ScreencopyView {
                                anchors.fill: parent
                                anchors.margins: 1
                                captureSource: root.stillDrawn
                                    ? root.toplevelFor(mini.modelData,
                                                       root.windowsOn(wsCard.modelData), mini.index)
                                    : null
                                live: true
                                paintCursor: false
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.windowsOn(wsCard.modelData).length === 0
                        text: wsCard.modelData
                        color: Qt.rgba(1, 1, 1, 0.5)
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.shownWorkspace = wsCard.modelData;
                        root.selected = -1;
                    }
                    onDoubleClicked: root.gotoWorkspace(wsCard.modelData)
                }
            }
        }

        // Add another empty workspace. Hyprland makes a workspace the moment
        // something goes to it, so this only has to widen the strip and put the
        // new one under the pointer; Enter or a double click then moves there.
        Item {
            height: root.stripH
            width: Math.round(root.stripH * 0.45)

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 8, root.stripH * 0.38)
                height: width
                radius: width / 2
                color: plusHover.hovered ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                         : Qt.alpha(AppearanceService.colOnSurface, 0.10)
                border.width: 1
                border.color: plusHover.hovered ? AppearanceService.colPrimary
                                                : Qt.alpha(AppearanceService.colOutlineVariant, 0.5)

                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: plusHover.hovered ? AppearanceService.colPrimary
                                             : Qt.alpha(AppearanceService.colOnSurface, 0.6)
                    font.pixelSize: Math.max(14, root.stripH * 0.3)
                }
            }

            HoverHandler { id: plusHover }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.spareWorkspaces += 1;
                    const ids = root.workspaces;
                    root.shownWorkspace = ids[ids.length - 1];
                    root.selected = -1;
                }
            }
        }
    }

    // ---- the stage: workspace canvases, the chosen one centred ------------
    Item {
        id: stage

        anchors.horizontalCenter: parent.horizontalCenter
        // Считается от бара, а не от полосы воркспейсов. Раньше зависела от
        // неё — и полосу нельзя было опустить, не утащив сетку следом.
        y: root.barClearance + root.topPad + root.stripH + root.gap + 6
        width: parent.width
        // The dock keeps its band at the bottom, the way the overview leaves
        // room for it rather than running underneath.
        height: parent.height - stage.y - root.pad - root.dockReserve
        clip: true

        readonly property real canvasW: Math.min(root.width * 0.54, stage.height * root.aspect)
        readonly property real canvasH: stage.canvasW / root.aspect
        /// Шаг прокрутки обязан совпадать с зазором ленты: разойдутся —
        /// холсты перестанут вставать по центру, и промах будет копиться
        /// с каждым воркспейсом.
        readonly property int canvasGap: 0
        readonly property int step: Math.round(stage.canvasW + stage.canvasGap)
        readonly property int index: Math.max(0, root.workspaces.indexOf(root.shownWorkspace))

        Row {
            id: reel

            y: (stage.height - stage.canvasH) / 2
            spacing: stage.canvasGap
            // Slide the reel so the chosen canvas sits in the middle; the ones
            // either side stay visible at the edges, which is what tells you
            // there is more desk to the left and right.
            x: stage.width / 2 - stage.canvasW / 2 - stage.index * stage.step

            Behavior on x {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: root.workspaces

                delegate: Rectangle {
                    id: canvas

                    required property int modelData
                    readonly property bool current: canvas.modelData === root.shownWorkspace

                    width: stage.canvasW
                    height: stage.canvasH
                    radius: 18
                    // Прозрачная, а не чёрная. Это подложка под обои и превью: везде,
                    // где обои ещё не загрузились или захват окна не отдал первый
                    // кадр, чёрная подложка проступала чёрным прямоугольником —
                    // теми самыми «рамками», которые пропадали после клика, когда
                    // кадр наконец приходил. Измерено подменой цвета: полосы на
                    // стыке холстов окрасились вместе с ней.
                    color: "transparent"
                    clip: true

                    // No frame. The chosen workspace is the one at full
                    // brightness; an outline on top of that only boxed the
                    // picture in.
                    // Соседи приглушены, но читаемы: на половине яркости они
                    // выглядели тёмной рамкой вокруг текущего, а не соседними
                    // воркспейсами.
                    opacity: canvas.current ? 1.0 : 0.88
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        visible: root.wallpaper !== ""
                        source: root.wallpaper !== "" ? "file://" + root.wallpaper : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !canvas.current
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.shownWorkspace = canvas.modelData;
                            root.selected = -1;
                        }
                    }

                    Repeater {
                        model: root.windowsOn(canvas.modelData)

                        delegate: Item {
                            id: win

                            required property var modelData
                            required property int index

                            readonly property real sx: (canvas.width - 2) / root.monW
                            readonly property real sy: (canvas.height - 2) / root.monH
                            readonly property bool current: canvas.current && win.index === root.selected

                            x: 1 + Math.max(0, ((win.modelData.at ? win.modelData.at[0] : 0)
                                                - (root.monitor?.x ?? 0)) * win.sx)
                            y: 1 + Math.max(0, ((win.modelData.at ? win.modelData.at[1] : 0)
                                                - (root.monitor?.y ?? 0)) * win.sy)
                            width: Math.max(24, (win.modelData.size ? win.modelData.size[0] : 100) * win.sx)
                            height: Math.max(18, (win.modelData.size ? win.modelData.size[1] : 100) * win.sy)

                            readonly property var toplevelObj:
                                root.toplevelFor(win.modelData,
                                                 root.windowsOn(canvas.modelData), win.index)

                            Rectangle {
                                id: winPlate

                                anchors.fill: parent
                                radius: 10
                                // Прозрачная, а не чёрная — и это не вкус, а
                                // измеренный факт. Захват окна сохраняет альфу:
                                // у окон с клиентской отрисовкой (Electron и
                                // подобные) полупрозрачна вся площадь, а поля
                                // под тень прозрачны целиком. Подложка видна
                                // сквозь захват насквозь, поэтому её цвет и
                                // становится цветом «рамки» вокруг превью.
                                // Проверено подменой цвета на ядовито-розовый:
                                // превью окрасилось целиком.
                                color: "transparent"
                                clip: true

                                // Selection lifts the window instead of drawing
                                // a frame round it: a hard outline over a live
                                // capture reads as part of the window.
                                scale: win.current ? 1.035 : (winHover.hovered ? 1.015 : 1.0)
                                Behavior on scale {
                                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                                }

                                ScreencopyView {
                                    id: shot

                                    anchors.fill: parent

                                    captureSource: (root.stillDrawn && win.toplevelObj)
                                                   ? win.toplevelObj : null
                                    live: true
                                    paintCursor: false
                                    // Пока первый кадр не пришёл, не рисуем ничего:
                                    // пустой захват перекрывал обои прямоугольником.
                                    visible: shot.hasContent
                                }

                                Rectangle {
                                    anchors { top: parent.top; right: parent.right; margins: 5 }
                                    width: 20
                                    height: 20
                                    radius: 10
                                    visible: canvas.current && (winHover.hovered || closeHover.hovered)
                                    color: closeHover.hovered ? "#C42B1C" : Qt.rgba(0, 0, 0, 0.6)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.18)

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✕"
                                        color: "#FFFFFF"
                                        font.pixelSize: 10
                                    }

                                    HoverHandler { id: closeHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (win.modelData.address)
                                                Hyprland.dispatch('hl.dsp.window.close({ window = "address:'
                                                                  + win.modelData.address + '" })');
                                            root.refresh();
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                id: winHover
                                enabled: canvas.current
                                onHoveredChanged: if (hovered) root.selected = win.index
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: canvas.current
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.focusWindow(win.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
