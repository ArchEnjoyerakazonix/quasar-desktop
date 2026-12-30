pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../services"

Scope {
    id: overviewScope

    function resolveTargetMonitor(): string {
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) {
            const want = String(Hyprland.focusedMonitor.name);
            for (let i = 0; i < Quickshell.screens.length; ++i) {
                if (Quickshell.screens[i] && String(Quickshell.screens[i].name) === want)
                    return want;
            }
        }
        return (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0])
            ? String(Quickshell.screens[0].name)
            : "";
    }

    property string targetMonitorName: ""
    property bool targetReady: false

    function updateTargetMonitor(): void {
        targetReady = false;
        if (focusedMonitorProc.running) focusedMonitorProc.running = false;
        focusedMonitorProc.running = true;
        monitorTimeout.restart();
    }

    Process {
        id: focusedMonitorProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!GlobalService.overviewOpen) return;
                let target = "";
                try {
                    const monitors = JSON.parse(text);
                    const focused = monitors.find(m => m.focused === true);
                    if (focused && focused.name) target = String(focused.name);
                } catch (e) {
                    console.warn("Overview: could not read focused monitor:", e);
                }
                overviewScope.targetMonitorName = target || overviewScope.resolveTargetMonitor();
                overviewScope.targetReady = true;
                monitorTimeout.stop();
            }
        }
    }
    Timer {
        id: monitorTimeout
        interval: 2000
        onTriggered: {
            if (GlobalService.overviewOpen && !overviewScope.targetReady) {
                overviewScope.targetMonitorName = overviewScope.resolveTargetMonitor();
                overviewScope.targetReady = true;
            }
        }
    }

    Connections {
        target: GlobalService
        function onOverviewOpenChanged() {
            if (GlobalService.overviewOpen) {
                overviewScope.updateTargetMonitor();
            } else {
                monitorTimeout.stop();
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (GlobalService.overviewOpen) overviewScope.updateTargetMonitor();
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: panelWindow
            required property var modelData
            screen: panelWindow.modelData
            readonly property HyprlandMonitor monitor: Hyprland.monitorFor(panelWindow.screen)
            // Read off modelData, not off `screen`. The window re-seats its
            // own `screen` as it is shown, so a `visible` binding that asked
            // `screen.name` fed itself -- Qt reported a binding loop on
            // `visible` several times per open, which is a surface being
            // toggled underneath the closing animation.
            readonly property string screenName: panelWindow.modelData?.name ?? ""
            readonly property bool isTargetScreen: {
                if (overviewScope.targetMonitorName === "") return true;
                if (panelWindow.screenName === overviewScope.targetMonitorName) return true;
                let targetFound = false;
                for (let i = 0; i < Quickshell.screens.length; ++i) {
                    if (Quickshell.screens[i] && String(Quickshell.screens[i].name) === overviewScope.targetMonitorName) {
                        targetFound = true;
                        break;
                    }
                }
                return !targetFound && (Quickshell.screens.length > 0 && Quickshell.screens[0] === panelWindow.modelData);
            }
            property bool keepVisible: false
            property bool animationOpen: false
            visible: AppearanceService.ready && panelWindow.keepVisible && panelWindow.isTargetScreen
            onVisibleChanged: {
                if (visible && GlobalService.overviewOpen) openingDelay.restart();
                else if (!visible) { openingDelay.stop(); animationOpen = false; }
            }
            Timer {
                id: openingDelay
                interval: 40
                onTriggered: if (panelWindow.visible && GlobalService.overviewOpen) panelWindow.animationOpen = true
            }

            WlrLayershell.namespace: "quickshell:overview"
            WlrLayershell.layer: WlrLayer.Top
            // OnDemand, и фокус берём сами.
            //
            // Стояло Exclusive — ради Escape и стрелок: при OnDemand слой
            // получает клавиатуру только когда по нему щёлкнут, и обзор,
            // открытый с клавиши, не видел ни одной. Но монопольная
            // клавиатура в Hyprland уводит на слой и указатель: пока обзор
            // открыт, до бара и дока нажатия не доходили вовсе, хотя оба
            // лежат слоем выше и видны. Панель ии, задачи и левый центр живут
            // на OnDemand и с баром не ссорятся — обзору незачем быть строже.
            //
            // Escape при этом не теряется: фокус запрашивается явно, когда
            // обзор открывается (см. keyCatcher ниже).
            WlrLayershell.keyboardFocus: GlobalService.overviewOpen ? WlrKeyboardFocus.OnDemand
                                                                    : WlrKeyboardFocus.None
            color: "transparent"

            Shortcut {
                sequence: "Escape"
                onActivated: GlobalService.closeOverview()
            }

            // Клавиатуру просим сами, как только обзор открылся: при OnDemand
            // компоновщик отдаёт её по запросу клиента, а не по щелчку.
            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: true
                z: -1000

                Keys.onEscapePressed: GlobalService.closeOverview()

                Connections {
                    target: GlobalService
                    function onOverviewOpenChanged(): void {
                        if (GlobalService.overviewOpen)
                            Qt.callLater(keyCatcher.forceActiveFocus);
                    }
                }
            }

            mask: Region {
                item: GlobalService.overviewOpen ? contentWrap : null
            }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Timer {
            id: hideDelay
            // The fade below runs 130 ms. At 140 the window could be torn down
            // with the last frame of it still on screen -- less than one frame
            // of headroom -- and the tail end of the close read as a snap
            // rather than a fade. One frame of slack costs nothing.
            interval: 220
            onTriggered: panelWindow.keepVisible = false
        }

        Connections {
            target: GlobalService
            function onOverviewOpenChanged() {
                if (GlobalService.overviewOpen) {
                    hideDelay.stop();
                    if (overviewScope.targetReady) panelWindow.keepVisible = true;
                    if (panelWindow.visible) openingDelay.restart();
                } else if (panelWindow.keepVisible) {
                    openingDelay.stop();
                    panelWindow.animationOpen = false;
                    hideDelay.restart();
                }
            }
        }

        Connections {
            target: overviewScope
            function onTargetReadyChanged() {
                if (overviewScope.targetReady && GlobalService.overviewOpen)
                    panelWindow.keepVisible = true;
            }
        }

        Item {
            id: contentWrap
            anchors.fill: parent
            // Полосы бара и дока обзору не принадлежат.
            //
            // Здесь стояло `!AppearanceService.barAutohide`. Это сравнение
            // строки с булевым: barAutohide бывает "none", "dodge" или
            // "always", и !"none" равно false — то есть отступ не появлялся
            // никогда и ни при какой настройке. Обзор всегда накрывал бар
            // целиком, а вместе с ним и свою область нажатий: щелчок мимо
            // кнопки уходил не бару, а подложке обзора, и та закрывалась.
            //
            // Считаем не по настройке, а по тому, что на экране сейчас: бар и
            // док сами говорят, видны ли они и сколько занимают. При
            // автоскрытии оба показываются, пока обзор открыт, — значит и
            // место им нужно ровно тогда же.
            readonly property int barReach: GlobalService.barRevealed
                ? Math.round(GlobalService.barWindowThickness) : 0
            readonly property int dockReach: GlobalService.dockRevealed
                ? Math.round(GlobalService.dockReach) : 0

            anchors.topMargin: AppearanceService.barPosition === "top" ? contentWrap.barReach : 0
            // Снизу могут стоять оба сразу. Док в этом случае поднимается над
            // баром, и его высота уже включает этот подъём, поэтому здесь
            // больший из двух, а не сумма.
            anchors.bottomMargin: Math.max(
                AppearanceService.barPosition === "bottom" ? contentWrap.barReach : 0,
                contentWrap.dockReach)
            anchors.leftMargin: AppearanceService.barPosition === "left" ? contentWrap.barReach : 0
            anchors.rightMargin: AppearanceService.barPosition === "right" ? contentWrap.barReach : 0

            opacity: panelWindow.animationOpen ? 1.0 : 0.0
            scale: panelWindow.animationOpen ? 1.0 : 0.97

            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Loader {
                id: overviewLoader
                anchors.fill: parent
                active: true
                sourceComponent: {
                    switch (AppearanceService.overviewLayoutMode) {
                    case "windows": return windowsComponent;
                    case "gnome":   return gnomeComponent;
                    default:        return isoComponent;
                    }
                }
            }
        }

        Component {
            id: windowsComponent
            WindowsOverview {
                screen: panelWindow.modelData
                stillDrawn: panelWindow.visible
                width: overviewLoader.width
                height: overviewLoader.height
                visible: true
            }
        }

        Component {
            id: gnomeComponent
            GnomeOverview {
                screen: panelWindow.modelData
                stillDrawn: panelWindow.visible
                width: overviewLoader.width
                height: overviewLoader.height
                visible: true
            }
        }

        Component {
            id: isoComponent
            QubeIsometricOverview {
                screen: panelWindow.modelData
                stillDrawn: panelWindow.visible
                width: overviewLoader.width
                height: overviewLoader.height
                visible: true
            }
        }

    }
}
}
