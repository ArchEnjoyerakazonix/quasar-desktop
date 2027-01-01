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
 * Dock.qml -- a compact floating application dock.
 *
 * Separate from the bar's own strip on purpose: this one is a short island at
 * the bottom of the screen with icons big enough to recognise at a glance, the
 * way a desktop dock is meant to look. The bar keeps its small taskbar for
 * people who want everything on one line; this is switched on independently.
 *
 * The model is AppearanceService.buildTaskbarItems -- the same merge of pinned
 * and running applications the bar uses, so the two can never disagree about
 * what is open or what is pinned.
 *
 * Interaction:
 *   left click   run it, or focus it if it is already running
 *   right click  a menu; pinning and closing are left clicks inside it
 *
 * Visibility follows the same three modes as the bar: always on, smart dodge
 * (out of the way while a window occupies the workspace) and always autohide.
 */
Scope {
    id: dockScope

    Variants {
        model: AppearanceService.surfaceScreens

        delegate: PanelWindow {
            id: dockWindow

            required property var modelData
            screen: dockWindow.modelData

            visible: AppearanceService.ready && AppearanceService.dockEnabled

            WlrLayershell.namespace: "quickshell:dock"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // The dock floats over windows and takes nothing from them, so it
            // must not reserve a strip the way the bar does.
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"

            anchors { bottom: true; left: true; right: true }
            implicitHeight: dockWindow.plateH + dockWindow.liftFromEdge + 8 + 150

            // The reveal strip and the island's footprint are masked together
            // while autohide is on. Masking only one of them made the dock
            // flicker: revealing it swapped the mask to the island, the pointer
            // sitting in the gap below the island was then outside the mask, the
            // dock hid, the strip came back under the pointer, and round it went.
            // One rectangle: the column the island lives in, running from
            // its top edge all the way to the bottom of the screen. Nested
            // regions turned out not to union the way this needed, and masking
            // only the island made the dock flicker -- revealing it moved the
            // mask off the pointer, which hid it again.
            mask: Region { item: hitArea }

            // Оверлей обзора должен оставлять доку его полосу: он лежит ниже
            // дока по слою, но его область нажатий накрывала весь экран, и
            // щелчок рядом с иконкой закрывал обзор вместо того, чтобы
            // достаться доку.
            Binding {
                target: typeof GlobalService !== "undefined" ? GlobalService : null
                property: "dockRevealed"
                value: AppearanceService.dockEnabled && dockWindow.revealed
            }
            Binding {
                target: typeof GlobalService !== "undefined" ? GlobalService : null
                property: "dockReach"
                value: dockWindow.plateH + dockWindow.liftFromEdge
            }

            readonly property int iconSize: Math.max(20, AppearanceService.dockIconSize)
            // Tighter than it was (+16/+10): the island is meant to read as a
            // strip of icons, not as a panel with icons parked in the middle.
            readonly property int slot: dockWindow.iconSize + 10
            readonly property int plateH: dockWindow.slot + 6
            // Clear of the bar when the bar is also at the bottom: the two
            // otherwise sit on the same pixels and the dock's running dots end
            // up behind the bar's own strip.
            readonly property int barClearance: AppearanceService.barPosition === "bottom"
                ? Math.max(24, AppearanceService.barCustomHeight) + 4 : 0
            readonly property int liftFromEdge: 5 + dockWindow.barClearance

            // How far up the pointer has to come before a hidden dock slides
            // out. The mask used to be the island's whole column even while
            // hidden, so the dock appeared while the pointer was still a good
            // 70 px above the edge -- long before you meant to ask for it.
            readonly property int triggerH: 3

            property string activeAddress: ""
            property var clients: []
            // One menu at a time, owned by the dock rather than by each icon:
            // a delegate can be destroyed while its menu is open (the window
            // list rebuilds whenever anything opens, a screenshot tool
            // included) and a per-icon flag then never came back down.
            property int menuIndex: -1
            property real menuCentreX: 0
            readonly property var menuItem: (dockWindow.menuIndex >= 0
                && dockWindow.menuIndex < dockWindow.items.length)
                ? dockWindow.items[dockWindow.menuIndex] : null

            function closeMenu(): void { dockWindow.menuIndex = -1; }

            /// Окна приложения, на котором открыто меню: заголовок, адрес и
            /// рабочий стол каждого.
            ///
            /// Собираем из списка клиентов, а не из записи панели задач: у
            /// записи есть allAddresses, но заголовки в ней только один — тот,
            /// что показан на значке. Имя окна человеку и нужно именно чужое,
            /// не показанное.
            readonly property var menuWindows: {
                const m = dockWindow.menuItem;
                if (!m || !m.isRunning)
                    return [];
                const want = m.allAddresses || [];
                const list = dockWindow.clients || [];
                const out = [];
                for (let i = 0; i < list.length; i++) {
                    const c = list[i];
                    if (want.indexOf(c.address) === -1)
                        continue;
                    out.push({
                        address: String(c.address || ""),
                        title: String(c.title || c.class || ""),
                        workspaceId: c.workspace ? c.workspace.id : 0
                    });
                }
                return out;
            }

            readonly property var items: AppearanceService.buildTaskbarItems(
                dockWindow.clients, dockWindow.activeAddress, true, true)

            // ---- visibility ---------------------------------------------------
            readonly property string autohide: AppearanceService.dockAutohide

            readonly property bool hasWindowsHere: {
                const ws = (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace)
                    ? Hyprland.focusedWorkspace.id : -1;
                const list = dockWindow.clients || [];
                for (let i = 0; i < list.length; i++) {
                    if (list[i].workspace && list[i].workspace.id === ws)
                        return true;
                }
                return false;
            }

            readonly property bool autohideActive: dockWindow.autohide === "always"
                || (dockWindow.autohide === "dodge" && dockWindow.hasWindowsHere)

            property bool userHovered: false
            readonly property bool pointerOver: areaHover.hovered || plateHover.hovered
            readonly property bool revealed: !dockWindow.autohideActive
                || dockWindow.userHovered || dockWindow.menuIndex >= 0
                // The overview shows the dock, whatever the autohide mode says.
                || GlobalService.overviewOpen
                // Панель ai стоит у левого края во всю высоту и накрывает край
                // дока. Пока в ней работают, указатель к доку не подходит, и
                // без этого он уезжал бы ровно тогда, когда он нужен.
                || GlobalService.aiPanelOpen

            onPointerOverChanged: {
                if (dockWindow.pointerOver) {
                    hideDelay.stop();
                    dockWindow.userHovered = true;
                } else if (dockWindow.menuIndex < 0) {
                    hideDelay.restart();
                }
            }

            Timer {
                id: hideDelay
                interval: 350
                onTriggered: if (!dockWindow.pointerOver && dockWindow.menuIndex < 0)
                                 dockWindow.userHovered = false
            }

            // ---- window list ------------------------------------------------
            Process {
                id: clientsProc
                command: ["hyprctl", "clients", "-j"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            let parsed = JSON.parse(text) || [];
                            parsed = parsed.filter(w => w.mapped && !w.hidden
                                                   && w.workspace && w.workspace.id > 0);
                            for (let i = 0; i < parsed.length; i++) {
                                if (parsed[i].focusHistoryID === 0) {
                                    dockWindow.activeAddress = String(parsed[i].address || "");
                                    break;
                                }
                            }
                            dockWindow.clients = parsed;
                        } catch (e) {
                            console.warn("Dock: could not parse hyprctl clients:", e);
                        }
                    }
                }
            }

            function refresh(): void {
                if (!clientsProc.running)
                    clientsProc.running = true;
            }

            Connections {
                target: Hyprland
                function onRawEvent(event) {
                    if (["screencast", "openlayer", "closelayer"].includes(event.name))
                        return;
                    dockWindow.refresh();
                }
            }

            Component.onCompleted: refresh()

            // Where the island sits when it is out. Deliberately not inside the
            // sliding wrapper: it must stay put while the island travels, so the
            // pointer never falls out of the mask mid-animation.
            Item {
                id: hitArea
                x: (parent.width - plate.width) / 2
                width: plate.width
                anchors.bottom: parent.bottom
                // Hidden: a sliver at the very bottom edge, so the dock comes
                // out only when the pointer actually reaches the edge.
                // Revealed: the island's whole column, so the pointer cannot
                // fall out of the mask while the island is sliding up.
                // The region only ever *grows* on reveal -- shrinking it out
                // from under the pointer is what used to make the dock flicker.
                height: dockWindow.menuIndex >= 0
                        ? dockWindow.height
                        : (dockWindow.revealed
                           ? dockWindow.plateH + dockWindow.liftFromEdge + 8
                           : dockWindow.triggerH + dockWindow.barClearance)
                HoverHandler { id: areaHover }
            }


            // ---- the menu ----------------------------------------------------
            // Drawn in the dock's own surface, just above the icon it belongs
            // to. The bar's PopupCard could not be reused: it positions itself
            // against the bar, so from here it flew to the top of the screen and
            // stayed there.
            Rectangle {
                id: menuBox

                readonly property bool shown: dockWindow.menuIndex >= 0 && dockWindow.menuItem !== null
                readonly property int pad: 6

                visible: menuBox.shown
                z: 10
                // Шире, когда в меню есть заголовки окон: в 178 точек имя окна
                // не помещается, а обрезанное имя не даёт выбрать между двумя
                // окнами одного приложения — а ровно за этим меню и открывают.
                width: dockWindow.menuWindows.length > 0 ? 272 : 178
                height: menuCol.implicitHeight + menuBox.pad * 2
                radius: AppearanceService.isLiquidGlass ? 16 : 10

                x: Math.max(hitArea.x,
                            Math.min(dockWindow.menuCentreX - width / 2,
                                     hitArea.x + hitArea.width - width))
                // A little above the island, not overlapping it.
                y: dockWindow.height - dockWindow.plateH - dockWindow.liftFromEdge - height - 8

                color: AppearanceService.isLiquidGlass
                    ? AppearanceService.glassFillDeep
                    : Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.98)
                border.width: 1
                border.color: AppearanceService.isLiquidGlass
                    ? AppearanceService.glassRim
                    : Qt.alpha(AppearanceService.colOutlineVariant, 0.7)

                LiquidGlassOverlay {
                    radius: menuBox.radius
                    sheenOpacity: 0.14
                    showBorder: false
                }

                opacity: menuBox.shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 110 } }

                Column {
                    id: menuCol
                    x: menuBox.pad
                    y: menuBox.pad
                    width: menuBox.width - menuBox.pad * 2
                    spacing: 1

                    Repeater {
                        model: [
                            { key: "pin",   label: (dockWindow.menuItem && dockWindow.menuItem.isPinned)
                                                   ? qsTr("Unpin") : qsTr("Pin to dock") },
                            { key: "new",   label: qsTr("New window") },
                            { key: "close", label: qsTr("Close window") }
                        ]

                        delegate: Rectangle {
                            id: menuRow

                            required property var modelData
                            required property int index

                            readonly property bool usable: menuRow.modelData.key !== "close"
                                || (dockWindow.menuItem && dockWindow.menuItem.isRunning)

                            width: menuCol.width
                            height: menuRow.usable ? 26 : 0
                            visible: menuRow.usable
                            radius: 6
                            color: rowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                                    : "transparent"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 9
                                width: parent.width - 18
                                text: menuRow.modelData.label
                                color: AppearanceService.colOnSurface
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            HoverHandler { id: rowHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const m = dockWindow.menuItem;
                                    const key = menuRow.modelData.key;
                                    dockWindow.closeMenu();
                                    if (!m) return;
                                    if (key === "pin")
                                        AppearanceService.togglePinApp(m.appId || m.clientClass);
                                    else if (key === "new")
                                        AppearanceService.launchApp(m.appId, m.clientClass);
                                    else if (m.address)
                                        Hyprland.dispatch('hl.dsp.window.close({ window = "address:'
                                                          + m.address + '" })');
                                }
                            }
                        }
                    }

                    // Черта отделяет действия над приложением от его окон:
                    // без неё «Close window» и заголовок окна читаются одним
                    // списком, и непонятно, что из этого команда.
                    Item {
                        width: menuCol.width
                        height: dockWindow.menuWindows.length > 0 ? 7 : 0
                        visible: dockWindow.menuWindows.length > 0

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width - 4
                            height: 1
                            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.6)
                        }
                    }

                    Repeater {
                        model: dockWindow.menuWindows

                        delegate: Rectangle {
                            id: winRow

                            required property var modelData

                            readonly property bool isActive:
                                winRow.modelData.address === dockWindow.activeAddress

                            width: menuCol.width
                            height: 26
                            radius: 6
                            color: winHover.hovered
                                ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                : "transparent"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 9
                                width: parent.width - 18
                                text: winRow.modelData.title
                                // Окно, в котором человек сейчас находится,
                                // отмечено: иначе в списке одинаковых имён
                                // непонятно, откуда он пришёл.
                                color: winRow.isActive ? AppearanceService.colPrimary
                                                       : AppearanceService.colOnSurface
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            HoverHandler { id: winHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const w = winRow.modelData;
                                    dockWindow.closeMenu();
                                    // Рабочий стол передаётся вместе с адресом
                                    // по той же причине, что и при клике по
                                    // значку: окно на другом столе одним
                                    // адресом не фокусируется.
                                    AppearanceService.activateWindow(w.address, w.workspaceId);
                                }
                            }
                        }
                    }
                }
            }

            // ---- the island --------------------------------------------------
            Item {
                id: slider

                anchors.fill: parent
                transform: Translate {
                    y: dockWindow.revealed
                       ? 0
                       : dockWindow.plateH + dockWindow.liftFromEdge + 8
                    Behavior on y {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                }

                Rectangle {
                    id: plate

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: dockWindow.liftFromEdge

                    width: row.implicitWidth + 20
                    height: dockWindow.plateH
                    radius: height / 2

                    // "system" follows the palette the rest of the shell uses,
                    // "custom" is whatever colour was picked, "none" leaves the
                    // icons floating with no plate behind them at all.
                    readonly property color plateColour: {
                        if (AppearanceService.dockBackgroundMode === "custom")
                            return AppearanceService.dockBackgroundColor;
                        return AppearanceService.colSurfaceContainer;
                    }
                    readonly property bool plateVisible:
                        AppearanceService.isLiquidGlass || AppearanceService.dockBackgroundMode !== "none"

                    color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassFill
                        : (plate.plateVisible
                           ? Qt.alpha(plate.plateColour, AppearanceService.dockBackgroundOpacity)
                           : "transparent")
                    border.width: plate.plateVisible ? 1 : 0
                    border.color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassRim
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.6)

                    LiquidGlassOverlay {
                        radius: plate.radius
                        sheenOpacity: 0.20
                        showBorder: false
                    }

                    Behavior on width {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }

                    HoverHandler { id: plateHover }

                    RowLayout {
                        id: row
                        anchors.centerIn: parent
                        spacing: 4

                        // ---- application manager ---------------------------------
                        Item {
                            id: managerBtn

                            Layout.preferredWidth: dockWindow.slot
                            Layout.preferredHeight: dockWindow.slot

                            Rectangle {
                                anchors.centerIn: parent
                                width: dockWindow.iconSize + 8
                                height: width
                                radius: 8
                                color: managerHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                                            : "transparent"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                // A 3x3 of squares: the grid every desktop uses
                                // for "all applications".
                                Grid {
                                    anchors.centerIn: parent
                                    columns: 3
                                    spacing: Math.max(2, dockWindow.iconSize * 0.10)

                                    Repeater {
                                        model: 9
                                        Rectangle {
                                            readonly property real u: Math.max(3, dockWindow.iconSize * 0.20)
                                            width: u
                                            height: u
                                            radius: Math.max(1, u * 0.25)
                                            color: AppearanceService.colPrimary
                                            opacity: managerHover.hovered ? 1.0 : 0.85
                                            Behavior on opacity { NumberAnimation { duration: 120 } }
                                        }
                                    }
                                }
                            }

                            HoverHandler { id: managerHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached([
                                    Quickshell.env("HOME") + "/.local/bin/launch_quasar.sh"
                                ])
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: dockWindow.iconSize * 0.7
                            Layout.leftMargin: 2
                            Layout.rightMargin: 2
                            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.7)
                            visible: dockWindow.items.length > 0
                        }

                        // ---- applications ---------------------------------------
                        Repeater {
                            model: dockWindow.items

                            delegate: Item {
                                id: appBtn

                                required property var modelData
                                required property int index

                                readonly property bool isRunning: appBtn.modelData.isRunning === true
                                readonly property bool isPinned: appBtn.modelData.isPinned === true
                                readonly property bool isActive: appBtn.isRunning
                                    && appBtn.modelData.address === dockWindow.activeAddress


                                Layout.preferredWidth: dockWindow.slot
                                Layout.preferredHeight: dockWindow.slot

                                Image {
                                    id: icon

                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -4
                                    width: dockWindow.iconSize
                                    height: dockWindow.iconSize
                                    sourceSize.width: dockWindow.iconSize * 2
                                    sourceSize.height: dockWindow.iconSize * 2
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    source: AppearanceService.taskbarIcon(appBtn.modelData.appId,
                                                                          appBtn.modelData.clientClass)

                                    // Lifting the icon under the pointer is the
                                    // one piece of dock behaviour everybody expects.
                                    scale: appHover.hovered ? 1.18 : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: 140; easing.type: Easing.OutBack }
                                    }
                                }

                                // Fallback when no icon file resolves, so a
                                // running app is never an invisible gap.
                                Rectangle {
                                    anchors.centerIn: icon
                                    width: dockWindow.iconSize
                                    height: dockWindow.iconSize
                                    radius: 8
                                    visible: icon.status !== Image.Ready || icon.source === ""
                                    color: Qt.alpha(AppearanceService.colPrimary, 0.18)

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(appBtn.modelData.name || "?").charAt(0).toUpperCase()
                                        color: AppearanceService.colPrimary
                                        font.pixelSize: dockWindow.iconSize * 0.5
                                        font.weight: Font.DemiBold
                                    }
                                }

                                // Running dot, wider and brighter for the focused one.
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    visible: appBtn.isRunning
                                    height: 3
                                    width: appBtn.isActive ? 12 : 3
                                    radius: 1.5
                                    color: appBtn.isActive ? AppearanceService.colPrimary
                                                           : Qt.alpha(AppearanceService.colOnSurface, 0.55)

                                    Behavior on width {
                                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }

                                HoverHandler { id: appHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                                    onClicked: mouse => {
                                        const m = appBtn.modelData;
                                        if (mouse.button === Qt.RightButton) {
                                            if (dockWindow.menuIndex === appBtn.index) {
                                                dockWindow.closeMenu();
                                            } else {
                                                const c = appBtn.mapToItem(dockWindow.contentItem,
                                                                           appBtn.width / 2, 0);
                                                dockWindow.menuCentreX = c.x;
                                                dockWindow.menuIndex = appBtn.index;
                                            }
                                            return;
                                        }
                                        dockWindow.closeMenu();
                                        if (appBtn.isRunning && m.address) {
                                            // The workspace has to come with the
                                            // address: focusing a window that
                                            // lives on another workspace does
                                            // nothing on its own.
                                            let ws = Number(m.workspaceId) || 0;
                                            if (ws <= 0) {
                                                const list = dockWindow.clients || [];
                                                for (let i = 0; i < list.length; i++) {
                                                    if (list[i].address === m.address) {
                                                        ws = list[i].workspace ? list[i].workspace.id : 0;
                                                        break;
                                                    }
                                                }
                                            }
                                            AppearanceService.activateWindow(m.address, ws);
                                        } else {
                                            AppearanceService.launchApp(m.appId, m.clientClass);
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
}
