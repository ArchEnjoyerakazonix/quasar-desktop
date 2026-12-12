pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets"

/**
 * WindowsOverview.qml -- the window switcher, Windows-style.
 *
 * A row of window cards in the middle of the screen, floating straight over
 * the desktop. Replaces the flat-grid and ribbon layouts, which said "Active
 * Windows (6)" and showed the application class on every card -- the one thing
 * that cannot tell three terminals apart.
 *
 * The traits taken from Windows, on purpose:
 *   * no container behind the cards and no dimming of what is underneath: the
 *     cards are the whole switcher, and the desktop stays exactly as it was;
 *   * the app icon and the WINDOW TITLE above each thumbnail, because with
 *     sibling windows the picture alone is not an identity;
 *   * most-recently-used order, with the previous window preselected, so one
 *     press and Enter is the "go back" gesture;
 *   * a close button in the thumbnail's top-right corner on hover.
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

    property var windowList: []
    property int selectedIndex: 0

    // ---- look ------------------------------------------------------------
    readonly property int gap: 12
    readonly property int inset: 6        // plate padding around the thumbnail
    readonly property int headerH: 26
    readonly property int wantedColumns: 5
    readonly property real maxThumbW: 300

    readonly property real maxPanelW: Math.max(320, root.width * 0.86)
    readonly property real maxPanelH: Math.max(200, root.height * 0.80)
    readonly property real innerW: maxPanelW
    readonly property int count: root.windowList.length

    // Rows are balanced, not filled: six windows with room for five in a row
    // become 3 x 2, not 5 + 1 with half the panel empty.
    readonly property int fitColumns: Math.max(1, Math.floor((innerW + gap) / (180 + inset * 2 + gap)))
    readonly property int rowsNeeded: Math.ceil(Math.max(1, count) / Math.min(wantedColumns, fitColumns))
    readonly property int columnCount: Math.max(1, Math.min(fitColumns, wantedColumns,
                                                Math.ceil(Math.max(1, count) / rowsNeeded)))
    readonly property int rowCount: Math.ceil(Math.max(1, count) / columnCount)

    readonly property real plateW: Math.min(maxThumbW + inset * 2,
                                            (innerW - gap * (columnCount - 1)) / columnCount)
    readonly property real thumbW: plateW - inset * 2
    /// Соотношение плитки — от настоящего монитора, а не от числа 1.6.
    /// С 1.6 полноэкранное окно (у нас 16:9) уже не заполняло плитку, а окно
    /// на полэкрана — оно выше, чем шире — вписывалось с огромными полями по
    /// бокам. Теперь полноэкранное ложится ровно, а прочие сохраняют свою
    /// форму, вместо того чтобы тонуть в чужой.
    readonly property real monitorAspect: (root.monitor && root.monitor.height > 0)
        ? (root.monitor.width / root.monitor.height)
        : (16 / 9)
    readonly property real thumbH: thumbW / root.monitorAspect
    readonly property real plateH: thumbH + headerH + inset * 2

    function resolveAppIcon(cls, initCls) {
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

    // ---- window list -----------------------------------------------------
    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text) || [];
                    parsed = parsed.filter(w => w.mapped && !w.hidden && w.workspace && w.workspace.id > 0);
                    // focusHistoryID 0 is the focused window, 1 the one before
                    // it: that is exactly alt-tab order.
                    parsed.sort((a, b) => (a.focusHistoryID ?? 999) - (b.focusHistoryID ?? 999));
                    root.windowList = parsed;
                    if (root.selectedIndex >= parsed.length)
                        root.selectedIndex = Math.max(0, parsed.length - 1);
                } catch (e) {
                    console.warn("WindowsOverview: could not parse hyprctl clients:", e);
                }
            }
        }
    }

    function updateWindowList(): void {
        if (!clientsProc.running)
            clientsProc.running = true;
    }

    function focusWindow(win): void {
        if (!win || !win.address)
            return;
        if (win.workspace && win.workspace.id)
            Hyprland.dispatch(`hl.dsp.focus({workspace = ${win.workspace.id}})`);
        Hyprland.dispatch(`hl.dsp.focus({window = 'address:${win.address}'})`);
    }

    function closeWindowAt(i: int): void {
        const win = root.windowList[i];
        if (!win || !win.address)
            return;
        Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${win.address}" })`);
        // The list is rebuilt from the compositor rather than spliced here, so
        // a close that does not go through leaves the switcher truthful.
        root.updateWindowList();
    }

    function activateCurrent(): void {
        if (root.count > root.selectedIndex)
            root.focusWindow(root.windowList[root.selectedIndex]);
        GlobalService.closeOverview();
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["openlayer", "closelayer", "screencast"].includes(event.name)) return;
            root.updateWindowList();
        }
    }

    Connections {
        target: GlobalService
        function onOverviewOpenChanged() {
            if (!GlobalService.overviewOpen)
                return;
            root.updateWindowList();
            // Windows opens on the window you were in last, not on the one you
            // are already looking at.
            root.selectedIndex = root.count > 1 ? 1 : 0;
            keyHandler.forceActiveFocus();
        }
    }

    Component.onCompleted: updateWindowList()

    // ---- dismiss ---------------------------------------------------------
    // Click-away only. Nothing is painted over the desktop: Windows does not
    // dim what is behind the switcher, and neither do we.
    MouseArea {
        anchors.fill: parent
        onClicked: GlobalService.closeOverview()
    }

    // ---- keyboard --------------------------------------------------------
    Item {
        id: keyHandler
        focus: GlobalService.overviewOpen

        Keys.onPressed: event => {
            if (root.count === 0)
                return;
            switch (event.key) {
            case Qt.Key_Tab:
            case Qt.Key_Right:
                root.selectedIndex = (root.selectedIndex + 1) % root.count;
                event.accepted = true;
                break;
            case Qt.Key_Backtab:
            case Qt.Key_Left:
                root.selectedIndex = (root.selectedIndex - 1 + root.count) % root.count;
                event.accepted = true;
                break;
            case Qt.Key_Down:
                root.selectedIndex = Math.min(root.selectedIndex + root.columnCount, root.count - 1);
                event.accepted = true;
                break;
            case Qt.Key_Up:
                root.selectedIndex = Math.max(root.selectedIndex - root.columnCount, 0);
                event.accepted = true;
                break;
            case Qt.Key_Home:
                root.selectedIndex = 0;
                event.accepted = true;
                break;
            case Qt.Key_End:
                root.selectedIndex = root.count - 1;
                event.accepted = true;
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                root.activateCurrent();
                event.accepted = true;
                break;
            case Qt.Key_Delete:
            case Qt.Key_W:
                root.closeWindowAt(root.selectedIndex);
                event.accepted = true;
                break;
            }
        }
    }

    // ---- the cards -------------------------------------------------------
    // A transparent holder, not a surface: it only gives the grid its size.
    Item {
        id: panel

        anchors.centerIn: parent
        width: root.count === 0
               ? 340
               : Math.min(root.maxPanelW,
                          root.columnCount * root.plateW + (root.columnCount - 1) * root.gap)
        height: root.count === 0
                ? 130
                : Math.min(root.maxPanelH,
                           root.rowCount * root.plateH + (root.rowCount - 1) * root.gap)

        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Text {
            anchors.centerIn: parent
            visible: root.count === 0
            text: qsTr("No open windows")
            color: Qt.rgba(1, 1, 1, 0.55)
            font.pixelSize: 14
        }

        GridView {
            id: grid

            visible: root.count > 0
            // Laid out on cell pitch, so the viewport carries the trailing gap
            // after the last column and row; shifting back by half of it puts
            // the cards themselves on the centre line.
            x: -root.gap / 2
            y: -root.gap / 2
            width: panel.width + root.gap
            height: panel.height + root.gap

            cellWidth: root.plateW + root.gap
            cellHeight: root.plateH + root.gap

            model: root.windowList
            currentIndex: root.selectedIndex
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            highlightRangeMode: GridView.ApplyRange
            preferredHighlightBegin: 0
            preferredHighlightEnd: height - cellHeight

            delegate: Item {
                id: cell

                required property var modelData
                required property int index

                readonly property var win: cell.modelData
                readonly property bool selected: cell.index === root.selectedIndex

                width: grid.cellWidth
                height: grid.cellHeight

                // Wayland toplevels carry no Hyprland address, so a window is
                // matched by class + title, counting duplicates: without the
                // occurrence count every terminal would capture the same one.
                readonly property var toplevelObj: {
                    if (!cell.win) return null;
                    if (typeof ToplevelManager === "undefined" || !ToplevelManager.toplevels
                        || !ToplevelManager.toplevels.values)
                        return null;

                    const winClass = String(cell.win.class || "").toLowerCase();
                    const winTitle = String(cell.win.title || "").toLowerCase();

                    let myOccurrence = 0;
                    for (let i = 0; i < cell.index; i++) {
                        if (root.windowList[i].class === cell.win.class
                            && root.windowList[i].title === cell.win.title)
                            myOccurrence++;
                    }

                    const vals = ToplevelManager.toplevels.values;
                    let seen = 0;
                    for (let j = 0; j < vals.length; ++j) {
                        const top = vals[j];
                        if (!top) continue;
                        if (String(top.appId || "").toLowerCase() === winClass
                            && (String(top.title || "").toLowerCase() === winTitle || winTitle === "~")) {
                            if (seen === myOccurrence) return top;
                            seen++;
                        }
                    }
                    return null;
                }

                Rectangle {
                    id: plate

                    width: root.plateW
                    height: root.plateH
                    radius: 10

                    // Opaque, because there is no panel underneath to make the
                    // title legible over whatever the wallpaper happens to be.
                    color: cell.selected ? Qt.rgba(0.13, 0.14, 0.14, 0.97)
                                         : (cellHover.containsMouse ? Qt.rgba(0.10, 0.11, 0.11, 0.95)
                                                                    : Qt.rgba(0.07, 0.08, 0.08, 0.93))
                    border.width: cell.selected ? 2 : 1
                    border.color: cell.selected ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.10)

                    Behavior on color { ColorAnimation { duration: 120 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: root.inset
                        spacing: 4

                        // Icon and window title, above the picture.
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.headerH - 4
                            spacing: 7

                            Item {
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16

                                Image {
                                    id: appIconImg
                                    anchors.fill: parent
                                    source: root.resolveAppIcon(cell.win?.class, cell.win?.initialClass)
                                    fillMode: Image.PreserveAspectFit
                                    sourceSize.width: 32
                                    sourceSize.height: 32
                                    visible: status === Image.Ready && source != ""
                                }

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    visible: !appIconImg.visible
                                    text: "desktop_windows"
                                    iconSize: 14
                                    color: AppearanceService.colOnSurfaceVariant
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: cell.win?.title || cell.win?.class || qsTr("Window")
                                color: cell.selected ? "#ffffff" : Qt.rgba(1, 1, 1, 0.72)
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            // Прозрачная, а не чёрная. Захват вписывается по
                            // форме окна, и всё, что осталось вокруг, должно
                            // читаться как поверхность карточки. Чёрный
                            // прямоугольник на тёмно-сером фоне карточки как
                            // раз и выглядел дырой вокруг узкого окна.
                            color: "transparent"
                            clip: true

                            // Превью заполняет плитку целиком, а лишнее
                            // обрезается. Сам ScreencopyView вписывает кадр по
                            // меньшей стороне, поэтому размер считаем сами: берём
                            // тот, при котором обе стороны не меньше плитки, и
                            // даём подложке обрезать выступающее.
                            //
                            // По горизонтали центр, по вертикали верх: у высокого
                            // окна в широкую плитку влезает лишь полоса, и полоса
                            // сверху — заголовок, вкладки, начало текста — узнаётся
                            // куда лучше, чем вырезанная середина.
                            ScreencopyView {
                                id: shot

                                readonly property real srcAspect:
                                    shot.sourceSize.height > 0
                                        ? shot.sourceSize.width / shot.sourceSize.height
                                        : root.monitorAspect
                                readonly property bool plateIsWider:
                                    (parent.height > 0 && shot.srcAspect > 0)
                                        ? (parent.width / parent.height) > shot.srcAspect
                                        : true

                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 0
                                width: shot.plateIsWider ? parent.width
                                                         : parent.height * shot.srcAspect
                                height: shot.plateIsWider ? parent.width / shot.srcAspect
                                                          : parent.height

                                captureSource: (root.stillDrawn && cell.toplevelObj) ? cell.toplevelObj : null
                                live: true
                                paintCursor: false
                            }

                            // Close button, revealed on hover like Windows does.
                            Rectangle {
                                anchors { top: parent.top; right: parent.right; margins: 6 }
                                width: 22
                                height: 22
                                radius: 11
                                visible: cellHover.containsMouse || closeHover.containsMouse
                                color: closeHover.containsMouse ? "#C42B1C" : Qt.rgba(0, 0, 0, 0.62)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.18)

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: "#ffffff"
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    id: closeHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    // Above the tile's own area, so closing a
                                    // window never also switches to it.
                                    onClicked: root.closeWindowAt(cell.index)
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: cellHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        z: -1
                        onEntered: root.selectedIndex = cell.index
                        onClicked: {
                            root.selectedIndex = cell.index;
                            root.activateCurrent();
                        }
                    }
                }
            }
        }
    }
}
