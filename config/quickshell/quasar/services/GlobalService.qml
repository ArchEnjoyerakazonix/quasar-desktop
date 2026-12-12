pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

/**
 * GlobalService.qml — Central Decoupled Global Signal & State Router
 */
Singleton {
    id: root

    property bool quickPanelOpen: false

    /// Левый центр — большая шторка слева.
    ///
    /// Отдельно от быстрой панели справа нарочно: та про «щёлкнул и закрыл»,
    /// эта про «открыл и смотришь». Общего у них только то, что обе большие и
    /// одновременно на экране им делать нечего.
    property bool leftCenterOpen: false
    /// Какая вкладка шторки открыта: "home", "ai" или "feed".
    property string leftCenterTab: "home"

    // Screen-space centre of the control-centre button, published by the bar so
    // the panel can grow out of the exact island the user pressed instead of
    // floating somewhere near it. -1 means "not reported yet".
    property real quickPanelAnchorX: -1
    property real quickPanelAnchorWidth: 0
    property real quickPanelAnchorY: -1
    property real quickPanelAnchorHeight: 0

    // ── Bar surface descriptor ──────────────────────────────────────────────
    // Published by the bar so popups can decide what they are allowed to weld
    // themselves to. The bar has three background modes and three autohide
    // modes; a popup that assumed one of them would be wrong in five cases.
    property bool  barSurfaceVisible: false   // hull is drawn AND the bar is on screen
    property bool  barRevealed: false         // bar is on screen at all (islands visible)
    property color barSurfaceColour: "transparent"
    property real  barSurfaceOpacity: 1.0
    property real  barSurfaceRadius: 0
    property real  barSurfaceBorder: 0      // hull outline width, 0 when it has none
    property color barSurfaceBorderColour: "transparent"  // и его цвет: без него «как у бара» не повторить
    property real  barWindowThickness: 0      // bar window height (or width when vertical)
    property real  barSurfaceInset: 0         // gap between the bar window edge and the hull
    // Высота подложки под группой виджетов. Кнопки внутри неё бывают выше
    // самой подложки, поэтому выросшая из бара карточка стыкуется к ней, а
    // не к кнопке.
    property real  barIslandHeight: 0

    // То же про док. Оверлею нужно знать, занята ли полоса у нижнего края, —
    // иначе он накрывает док и забирает нажатия, которые предназначались ему.
    property bool  dockRevealed: false        // док сейчас на экране
    property real  dockReach: 0               // сколько он занимает от своего края
    /// Панель ai живёт вкладкой в левой шторке. Своего окна у неё больше нет,
    /// поэтому «открыта» значит ровно «шторка открыта на вкладке ai» — и
    /// разъехаться эти два состояния не могут.
    readonly property bool aiPanelOpen: root.leftCenterOpen && root.leftCenterTab === "ai"
    /// Развёрнута ли панель ai во весь экран. Состояние живёт здесь, а не в
    /// самой панели: так его видно и бару, и IPC, а значит его можно
    /// переключить и проверить, не нажимая ничего в чужом окне.
    property bool aiPanelExpanded: false
    signal aiPanelToggleRequested()
    signal aiPanelOpenRequested()
    signal aiPanelCloseRequested()

    signal quickPanelToggleRequested()
    signal quickPanelOpenRequested()
    signal quickPanelCloseRequested()
    signal quickPanelSubpageRequested(string subpage)

    signal settingsToggleRequested()
    signal settingsOpenRequested(string tab)
    signal settingsCloseRequested()

    property bool overviewOpen: false
    signal overviewToggleRequested()
    signal overviewOpenRequested()
    signal overviewCloseRequested()

    /// «Не беспокоить» живёт в службе уведомлений — она единственная, кто на
    /// него смотрит. Здесь было своё свойство с тем же именем: плитка в
    /// панели переключала его, уведомления продолжали приходить, и выглядело
    /// это как сломанный тумблер. Так и было.
    readonly property bool dndEnabled: NotificationService.dnd

    function toggleDnd(): void {
        NotificationService.toggleDnd();
    }

    property bool hermesPanelOpen: false
    signal hermesPanelToggleRequested()
    signal hermesPanelOpenRequested()
    signal hermesPanelCloseRequested()

    signal systemInfoToggleRequested()
    signal bindsToggleRequested()

    function toggleSystemInfo(): void {
        root.systemInfoToggleRequested();
    }

    function toggleBinds(): void {
        root.bindsToggleRequested();
    }

    function toggleQuickPanel(): void {

        root.quickPanelToggleRequested();
    }

    function openQuickPanel(): void {
        root.quickPanelOpenRequested();
    }

    function openQuickPanelSubpage(subpage: string): void {
        root.quickPanelSubpageRequested(subpage);
    }

    function toggleLeftCenter(): void {
        root.leftCenterOpen = !root.leftCenterOpen;
    }

    function closeLeftCenter(): void {
        root.leftCenterOpen = false;
    }

    function openLeftCenter(tab: string): void {
        if (tab === "feed" || !tab)
            tab = "home";
        root.leftCenterTab = tab;
        root.leftCenterOpen = true;
    }

    function closeQuickPanel(): void {
        root.quickPanelCloseRequested();
    }

    Timer {
        id: focusSettingsTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (typeof Hyprland !== "undefined") {
                Hyprland.dispatch("hl.dsp.focus({ window = \"class:org.quasar.Settings\" })");
            }
        }
    }

    function openSettingsHub(deeplink) {
        const cmd = [(Quickshell.env("HOME") + "/.local/bin/quasar-control-center")];
        if (typeof deeplink === "string" && deeplink.length > 0 && deeplink !== "undefined") {
            cmd.push(deeplink);
        }
        Quickshell.execDetached(cmd);
        if (typeof Hyprland !== "undefined") {
            Hyprland.dispatch("hl.dsp.focus({ window = \"class:org.quasar.Settings\" })");
        }
        focusSettingsTimer.restart();
    }

    function toggleSettings(): void {
        root.openSettingsHub();
    }

    function openSettings(tab) {
        if (typeof tab === "string" && tab.length > 0 && tab !== "undefined") {
            root.openSettingsHub(tab);
        } else {
            root.openSettingsHub();
        }
    }

    function closeSettings(): void {
        root.settingsCloseRequested();
    }

    function toggleOverview(): void {
        root.overviewOpen = !root.overviewOpen;
        root.overviewToggleRequested();
    }

    function openOverview(): void {
        root.overviewOpen = true;
        root.overviewOpenRequested();
    }

    function closeOverview(): void {
        root.overviewOpen = false;
        root.overviewCloseRequested();
    }

    function toggleHermesPanel(): void {
        root.hermesPanelOpen = false;
    }

    function openHermesPanel(): void {
        root.hermesPanelOpen = false;
    }

    function closeHermesPanel(): void {
        root.hermesPanelOpen = false;
    }
}
