//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

Scope {
    id: root

    property bool isOverlayVisible: true

    function dismiss() {
        root.isOverlayVisible = false;
        Qt.quit();
    }

    // Shared Wallpaper Backend Service
    WallpaperBackend {
        id: backend
    }

    signal stepNextRequested()
    signal stepPrevRequested()
    signal shuffleRequested()

    IpcHandler {
        target: "switcher"
        enabled: true

        function toggle() {
            console.log("[QS-DBG] toggle() ->", !root.isOverlayVisible);
            root.isOverlayVisible = !root.isOverlayVisible;
        }

        function show() {
            root.targetScreen = root.pickTargetScreen();
            root.isOverlayVisible = true;
        }

        function openPicker() {
            root.targetScreen = root.pickTargetScreen();
            root.isOverlayVisible = true;
        }

        function hide() {
            root.isOverlayVisible = false;
        }

        function stepNext() {
            root.stepNextRequested();
        }

        function stepPrev() {
            root.stepPrevRequested();
        }

        function shuffle() {
            root.shuffleRequested();
        }
    }

    /// На каком экране показывать переключатель.
    ///
    /// Раньше Variants раскладывался по всем экранам сразу, и при двух
    /// мониторах карусель обоев возникала на обоих. Нажатия при этом принимала
    /// только копия на первом экране — остальные висели картинкой, которую
    /// нельзя ни закрыть, ни пролистать.
    ///
    /// Выбор обоев — это одно окно, а не по окну на монитор. Показываем его
    /// там, где сейчас человек: на мониторе с фокусом, а если о фокусе ничего
    /// не известно — на первом.
    property var targetScreen: null
    function pickTargetScreen() {
        const envMon = String(Quickshell.env("QUICKSWITCHER_MONITOR") || "").trim();
        if (envMon.length > 0) {
            for (let i = 0; i < Quickshell.screens.length; ++i) {
                if (String(Quickshell.screens[i].name) === envMon)
                    return Quickshell.screens[i];
            }
        }
        if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
            const want = String(Hyprland.focusedMonitor.name);
            for (let i = 0; i < Quickshell.screens.length; ++i) {
                if (String(Quickshell.screens[i].name) === want)
                    return Quickshell.screens[i];
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }
    Component.onCompleted: root.targetScreen = root.pickTargetScreen()
    onIsOverlayVisibleChanged: if (isOverlayVisible) targetScreen = pickTargetScreen()

    Variants {
        model: root.targetScreen ? [root.targetScreen] : []

        delegate: Item {
            id: screenItem
            required property var modelData

            // 1. Desktop Background Layer: live preview BEHIND all open workspace windows
            PanelWindow {
                id: bgWindow
                screen: screenItem.modelData
                color: "transparent"

                WlrLayershell.namespace: "quickswitcher:bg"
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }

                visible: root.isOverlayVisible

                LiveAuditionBackground {
                    id: auditionBg
                    previewSource: backend.auditionWallpaper ? (backend.auditionWallpaper.previewUrl || ("file://" + backend.auditionWallpaper.path)) : ""
                }
            }

            // 2. Switcher Overlay: floats only the capsule and cards, workspace windows stay completely visible!
            PanelWindow {
                id: overlayWindow
                screen: screenItem.modelData
                color: "transparent"

                WlrLayershell.namespace: "quickswitcher:overlay"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.isOverlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }

                visible: root.isOverlayVisible

                // Top Filter Capsule (Positioned directly above wallpaper carousel)
                TopFilterCapsule {
                    id: topCapsule
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: lightbox.top
                    anchors.bottomMargin: 24
                    z: 100
                    typeFilter: backend.typeFilter
                    newestFirst: backend.newestFirst
                    activeColorFilter: backend.colorFilter
                    colorCounts: backend.colorCounts
                    shownCount: backend.wallpapers ? backend.wallpapers.length : 0
                    totalCount: backend.totalCount
                    isLiquidGlass: backend.isLiquidGlass
                    isDarkScheme: backend.isDarkScheme

                    onTypeSelected: (kind) => {
                        backend.typeFilter = kind;
                        lightbox.currentIndex = 0;
                    }

                    onNewestToggled: (on) => {
                        backend.newestFirst = on;
                        lightbox.currentIndex = 0;
                    }

                    onColorSelected: (key) => {
                        backend.colorFilter = key;
                        lightbox.currentIndex = 0;
                    }

                    onResetRequested: {
                        backend.clearFilters();
                        lightbox.currentIndex = 0;
                    }

                    onEscapeRequested: root.dismiss()

                    onSearchChanged: (query) => {
                        backend.searchQuery = query;
                        lightbox.currentIndex = 0;
                    }

                    onShuffleRequested: {
                        const nextIdx = backend.shuffle();
                        if (typeof nextIdx === "number") {
                            lightbox.currentIndex = nextIdx;
                        }
                    }
                }

                // Cinematic Lightbox (Pure floating borderless cards)
                CinematicLightbox {
                    id: lightbox
                    wallpapers: backend.wallpapers
                    currentIndex: backend.initialIndex
                    isLoading: backend.isLoading
                    isLiquidGlass: backend.isLiquidGlass
                    isDarkScheme: backend.isDarkScheme

                    onItemAuditioned: (item, idx) => {
                        backend.auditionWallpaper = item;
                    }

                    onItemActivated: (item) => {
                        backend.apply(item);
                        dismissTimer.restart();
                    }

                    onItemManageRequested: (item, idx) => {
                        manageDialog.openFor(item);
                    }
                }

                ManageWallpaperDialog {
                    id: manageDialog
                    isLiquidGlass: backend.isLiquidGlass
                    isDarkScheme: backend.isDarkScheme
                    onRenameRequested: (item, newName) => {
                        backend.renameWallpaper(item, newName);
                    }
                    onDeleteRequested: (item) => {
                        backend.deleteWallpaper(item);
                    }
                }

                Connections {
                    target: backend
                    function onInitialIndexChanged() {
                        lightbox.currentIndex = backend.initialIndex;
                    }
                    function onTargetIndexApplied(idx) {
                        lightbox.currentIndex = idx;
                    }
                }

                Connections {
                    target: root
                    function onStepNextRequested() { lightbox.stepNext(); }
                    function onStepPrevRequested() { lightbox.stepPrev(); }
                    function onShuffleRequested() {
                        const nextIdx = backend.shuffle();
                        if (typeof nextIdx === "number") {
                            lightbox.currentIndex = nextIdx;
                        }
                    }
                }

                // Dismiss Timer after apply
                Timer {
                    id: dismissTimer
                    interval: 320
                    onTriggered: {
                        root.dismiss();
                    }
                }

                Shortcut {
                    sequence: "Escape"
                    context: Qt.WindowShortcut
                    enabled: root.isOverlayVisible
                    onActivated: {
                        if (manageDialog.visible) manageDialog.close();
                        else root.dismiss();
                    }
                }

                // Keyboard Navigation (Single listener on primary display)
                Item {
                    anchors.fill: parent
                    enabled: true
                    focus: enabled && root.isOverlayVisible && !topCapsule.searchFocused && !manageDialog.visible

                    Keys.onEscapePressed: {
                        console.log("[QS-DBG] Escape -> Qt.quit()");
                        if (manageDialog.visible) {
                            manageDialog.close();
                            return;
                        }
                        root.dismiss();
                    }

                    Keys.onReturnPressed: {
                        if (backend.auditionWallpaper) {
                            backend.apply(backend.auditionWallpaper);
                            dismissTimer.restart();
                        }
                    }

                    Keys.onLeftPressed: lightbox.stepPrev()
                    Keys.onRightPressed: lightbox.stepNext()

                    Keys.onSpacePressed: topCapsule.shuffleRequested()

                    // Tab ходит по типу — по одной оси, а не по смеси типа с
                    // порядком, как было. Порядок переключается отдельно, на N.
                    Keys.onTabPressed: {
                        if (backend.typeFilter === "all") backend.typeFilter = "image";
                        else if (backend.typeFilter === "image") backend.typeFilter = "video";
                        else backend.typeFilter = "all";
                    }

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_H) lightbox.stepPrev();
                        else if (event.key === Qt.Key_L) lightbox.stepNext();
                        else if (event.key === Qt.Key_R) backend.refresh();
                        else if (event.key === Qt.Key_Slash) {
                            topCapsule.focusSearch();
                        } else if (event.key === Qt.Key_F2) {
                            if (backend.auditionWallpaper) {
                                manageDialog.openFor(backend.auditionWallpaper);
                            }
                        } else if (event.key === Qt.Key_Delete) {
                            if (backend.auditionWallpaper) {
                                backend.deleteWallpaper(backend.auditionWallpaper);
                            }
                        } else if (event.key === Qt.Key_N) {
                            backend.newestFirst = !backend.newestFirst;
                        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            const idx = event.key - Qt.Key_1;
                            const key = topCapsule.colorKeys[idx];
                            // Цифра пустой корзины больше не опустошает экран.
                            if (key && topCapsule.countFor(key) > 0) {
                                backend.colorFilter = (backend.colorFilter === key ? "" : key);
                            }
                        } else if (event.key === Qt.Key_0) {
                            backend.clearFilters();
                        }
                    }
                }

            }
        }
    }
}
