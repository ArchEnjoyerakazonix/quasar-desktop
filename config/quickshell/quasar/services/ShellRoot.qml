pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "."
import "osd" as Osd
import "../notifications" as NotificationsUI
import "../bar" as Bar
import "../quicksettings" as QuickSettings
import "../settings" as SettingsUI
import "../screenshot" as ScreenshotModule
import "../overview" as OverviewModule
import "../lock" as LockscreenModule
import "../dock" as DockModule
import "../tasks" as TasksModule
import "../audio" as AudioModule
import "../bootsplash" as BootModule
import "../leftcenter" as LeftCenterModule
import "../desktop" as DesktopModule
import "../visualizer" as VisualizerModule

/**
 * ShellRoot.qml - Quasar Quickshell Central Service Orchestrator
 *
 * Provides:
 * 1. Unified mount point for Phase 0, 2, 3 & 4 singletons and surfaces with deterministic eager startup.
 * 2. Centralized, strictly-typed IpcHandler endpoints for audio, brightness, screencopy, clipboard, notifications, appearance, quicksettings, network, bluetooth, and mpris.
 * 3. Decoupled signal dispatching (e.g. quickPanelToggleRequested).
 * 4. Hyprland GlobalShortcut dispatchers for hardware keys and window management hotkeys.
 */
ShellRoot {
    id: root

    // Decoupled Signal Routing
    signal quickPanelToggleRequested()

    // Eager initialization of Singletons in strict deterministic order (AppearanceService first)
    Component.onCompleted: {
        AppearanceService.init();
        AudioService.init();
        BrightnessService.init();
        ScreencopyService.init();
        ClipboardService.init();
        NotificationService.init();
        NetworkService.init();
        BluetoothService.init();
        MprisService.init();
        QuasarService.init();
        SystemMonitorService.init();
        LockscreenService.init();
        BatteryService.init();
        TaskService.init();
        LocaleService.init();
        CavaService.init();
    }


    // -------------------------------------------------------------------------
    // Phase 0: Native Desktop Surface on WlrLayer.Bottom
    // -------------------------------------------------------------------------
    DesktopModule.DesktopSurface {}

    // -------------------------------------------------------------------------
    // Standalone Floating Audio Visualizer Surface (Kurve)
    // -------------------------------------------------------------------------
    VisualizerModule.KurveWindow {}

    // -------------------------------------------------------------------------
    // Phase 1: OSD Component
    // -------------------------------------------------------------------------
    Osd.Osd {}

    // -------------------------------------------------------------------------
    // Phase 2: Notifications Overlay Window
    // -------------------------------------------------------------------------
    NotificationsUI.Notifications {}

    // -------------------------------------------------------------------------
    // Interactive Screenshot Module (Ported from ii)
    // -------------------------------------------------------------------------
    ScreenshotModule.Screenshot {}

    // -------------------------------------------------------------------------
    // Phase 3: Status Bar Surface (Quasar Monolithic Bar)
    // -------------------------------------------------------------------------
    Bar.QuasarBar {}



    // -------------------------------------------------------------------------
    // Floating application dock (opt-in, see appearance.dock.enabled)
    // -------------------------------------------------------------------------
    DockModule.Dock {}

    // -------------------------------------------------------------------------
    // Phase 4: Quick Control Center Surface
    // -------------------------------------------------------------------------
    QuickSettings.QuickPanel {}

    // -------------------------------------------------------------------------
    // Task planner surface (opened from the bar's Tasks button)
    // -------------------------------------------------------------------------
    TasksModule.TasksPanel {}
    AudioModule.AudiobookPanel {}
    // Панель ИИ живёт вкладкой в левой шторке (LeftCenter).

    // -------------------------------------------------------------------------
    // Phase 8: Settings Hub Standalone XDG Floating Window
    // -------------------------------------------------------------------------
    SettingsUI.SettingsHub {}

    // -------------------------------------------------------------------------
    // Phase 9: 3D Isometric Workspace Overview Surface
    // -------------------------------------------------------------------------
    OverviewModule.Overview {}

    // -------------------------------------------------------------------------
    // Hermes AI Agent Slide-Out Panel Surface
    // -------------------------------------------------------------------------

    // -------------------------------------------------------------------------
    // Phase 10: Fluid Aesthetic Wayland Session Lock
    // -------------------------------------------------------------------------
    LockscreenModule.Lockscreen {}

    // -------------------------------------------------------------------------
    // Загрузочный занавес: закрывает провал между уходом plymouth и обоями
    // -------------------------------------------------------------------------
    BootModule.BootCurtain { id: bootCurtain }

    // -------------------------------------------------------------------------
    // Левый центр: большая шторка слева
    // -------------------------------------------------------------------------
    LeftCenterModule.LeftCenter {}

    // -------------------------------------------------------------------------
    // Hyprland Global Shortcuts (Global Dispatchers)
    // -------------------------------------------------------------------------
    GlobalShortcut {
        name: "lockSession"
        onPressed: LockscreenService.lock()
    }
    GlobalShortcut {
        name: "sidebarRightToggle"
        onPressed: GlobalService.toggleQuickPanel()
    }
    GlobalShortcut {
        name: "sidebarRightOpen"
        onPressed: GlobalService.openQuickPanel()
    }
    GlobalShortcut {
        name: "sidebarRightClose"
        onPressed: GlobalService.closeQuickPanel()
    }
    GlobalShortcut {
        name: "sidebarLeftToggle"
        onPressed: GlobalService.toggleSettings()
    }
    GlobalShortcut {
        name: "sidebarLeftOpen"
        onPressed: GlobalService.openSettings()
    }
    GlobalShortcut {
        name: "sidebarLeftClose"
        onPressed: GlobalService.closeSettings()
    }
    GlobalShortcut {
        name: "settingsToggle"
        onPressed: GlobalService.toggleSettings()
    }
    GlobalShortcut {
        name: "mediaControlsToggle"
        onPressed: GlobalService.toggleQuickPanel()
    }
    GlobalShortcut {
        name: "toggleLightDark"
        onPressed: AppearanceService.setDarkMode(!AppearanceService.isDark)
    }
    GlobalShortcut {
        name: "overviewWorkspacesToggle"
        onPressed: GlobalService.toggleOverview()
    }
    GlobalShortcut {
        name: "overviewWorkspacesClose"
        onPressed: GlobalService.closeOverview()
    }
    GlobalShortcut {
        name: "overviewWorkspacesOpen"
        onPressed: GlobalService.openOverview()
    }
    GlobalShortcut {
        name: "searchToggle"
        onPressed: GlobalService.toggleOverview()
    }
    property bool overviewArmRelease: false
    property double superPressTimestamp: 0

    GlobalShortcut {
        name: "searchToggleRelease"
        onPressed: {
            overviewArmRelease = true;
            superPressTimestamp = Date.now();
        }
        onReleased: {
            var elapsed = Date.now() - superPressTimestamp;
            if (overviewArmRelease && elapsed < 400) {
                GlobalService.toggleOverview();
            }
            overviewArmRelease = false;
        }
    }

    GlobalShortcut {
        name: "searchToggleReleaseInterrupt"
        onPressed: {
            overviewArmRelease = false;
            GlobalService.closeOverview();
        }
    }

    Connections {
        target: typeof Hyprland !== "undefined" ? Hyprland : null
        function onRawEvent(event) {
            if (overviewArmRelease && event && event.name !== "activelayout") {
                overviewArmRelease = false;
            }
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Overview Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "overview"
        enabled: true

        function toggle(): void {
            GlobalService.toggleOverview();
        }

        function open(): void {
            GlobalService.openOverview();
        }

        function close(): void {
            GlobalService.closeOverview();
        }

        function disarm(): void {
            overviewArmRelease = false;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: MenuBar Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "audiobook"
        enabled: true

        function toggle(): void { AudiobookService.togglePanel(); }
        function open(): void { AudiobookService.panelOpen = true; }
        function close(): void { AudiobookService.panelOpen = false; }
        function play(): void { AudiobookService.play(); }
        function pause(): void { AudiobookService.pause(); }
        function playPause(): void { AudiobookService.togglePlay(); }
        function next(): void { AudiobookService.nextChapter(); }
        function prev(): void { AudiobookService.prevChapter(); }
        function seek(offset: string): void { AudiobookService.seek(offset); }
        function status(): string { return AudiobookService.status; }
    }

    IpcHandler {
        target: "ambient"
        enabled: true

        function toggle(): void {
            const screen = (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor)
                ? (Hyprland.focusedMonitor.name || "") : "eDP-1";
            MenuBarService.toggle("ambient", screen);
        }
        function open(): void {
            const screen = (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor)
                ? (Hyprland.focusedMonitor.name || "") : "eDP-1";
            MenuBarService.open("ambient", screen);
        }
        function close(): void {
            MenuBarService.closeAll();
        }
        function playPause(): void { AmbientService.togglePlay(); }
        function togglePomo(): void { AmbientService.togglePomo(); }
        function resetPomo(): void { AmbientService.resetPomo(); }
        function preset(name: string): void { AmbientService.loadPreset(name); }
        function master(val: real): void { AmbientService.setMaster(val); }
        function volume(sound: string, val: real): void { AmbientService.setVolume(sound, val); }
        function status(): string { return AmbientService.isPlaying ? "playing" : "paused"; }
    }

    IpcHandler {
        target: "companion"
        enabled: true

        /// Голосовой собеседник. Через IPC, а не только кнопкой: на него
        /// вешается горячая клавиша, и проверить его иначе нельзя.
        function toggle(): void { CompanionService.toggle(); }
        function start(): void { CompanionService.start(); }
        function stop(): void { CompanionService.stop(); }
        /// Заткнуть на полуслове, не выключая слух.
        function hush(): void { CompanionService.hush(); }
        function say(text: string): void { CompanionService.say(text); }
        function mute(): void { CompanionService.setMuted(true); }
        function unmute(): void { CompanionService.setMuted(false); }
        /// Режим кнопки и сама кнопка. talkStart и talkEnd висят на bind и
        /// bindr в Hyprland: компоситор про нажатия знает, а перехватывать
        /// клавиатуру на Wayland пришлось бы через evdev.
        function ptt(on: bool): void { CompanionService.setPtt(on); }
        function talkStart(): void { CompanionService.talk(true); }
        function talkEnd(): void { CompanionService.talk(false); }
        /// Голос. Без имени — показать нынешний и что есть в наличии.
        /// Смена поднимает демона заново: голос задаётся при открытии
        /// сессии, на лету он не меняется.
        function voice(name: string): string {
            if (name.length === 0) {
                return "сейчас: " + (CompanionService.voice || "неизвестно")
                     + "\nвсего " + CompanionService.voices.length + ": "
                     + CompanionService.voices.join(", ");
            }
            if (CompanionService.voices.indexOf(name) < 0)
                return "нет такого голоса: " + name;
            CompanionService.setVoice(name);
            return "голос: " + name
                 + (CompanionService.running ? " (поднимаю заново)" : "");
        }

        function status(): string {
            return CompanionService.state
                + (CompanionService.running ? " (работает)" : " (выключен)")
                + (CompanionService.running
                   ? (CompanionService.pushToTalk ? " [кнопка]" : " [слушает всегда]") : "")
                + (CompanionService.lastHeard.length > 0
                   ? "\n  вы: " + CompanionService.lastHeard : "")
                + (CompanionService.lastSaid.length > 0
                   ? "\n  он: " + CompanionService.lastSaid : "")
                + "\n  микрофон: отправлено " + CompanionService.sentChunks
                + ", придержано " + CompanionService.suppressedChunks;
        }
    }

    IpcHandler {
        target: "gestures"
        enabled: true

        /// Жесты с камеры. Через IPC, а не только кнопкой: на них вешается
        /// горячая клавиша, и проверить их иначе нельзя.
        function toggle(): void { GestureService.toggle(); }
        function start(): void { GestureService.start(); }
        function stop(): void { GestureService.stop(); }
        /// Камера остаётся открытой, кадры не разбираются.
        function pause(): void { GestureService.setPaused(true); }
        function resume(): void { GestureService.setPaused(false); }
        function status(): string {
            return GestureService.state
                + (GestureService.running ? " (работает)" : " (выключены)")
                + (GestureService.lastGesture.length > 0
                   ? "\n  последний жест: " + GestureService.lastGesture
                     + " -> " + GestureService.lastAction : "")
                + (GestureService.lastError.length > 0
                   ? "\n  ошибка: " + GestureService.lastError : "");
        }
    }

    IpcHandler {
        target: "bar"
        enabled: true

        /// Форма бара вживую: edge, island или groups. Без имени — показать
        /// нынешнюю. Живёт здесь по той же причине, что и соседи: иначе её
        /// не посмотреть и не примерить, не нажимая в чужом окне.
        ///
        /// Постоянство — за приложением настроек: тут только примерка, и
        /// перезапуск оболочки вернёт сохранённое.
        function shape(name: string): string {
            const known = ["edge", "island", "groups"];
            if (name.length === 0)
                return "сейчас: " + AppearanceService.barShape
                     + "\nможно: " + known.join(", ");
            if (known.indexOf(name) < 0)
                return "нет такой формы: " + name;
            AppearanceService.barShape = name;
            return "форма: " + name + " (примерка, не сохранено)";
        }

        /// Автоскрытие вживую: none, dodge, always. Тоже примерка — чтобы
        /// посмотреть на форму бара, его сперва надо увидеть.
        function autohide(mode: string): string {
            const known = ["none", "dodge", "always"];
            if (mode.length === 0)
                return "сейчас: " + AppearanceService.barAutohide
                     + "\nможно: " + known.join(", ");
            if (known.indexOf(mode) < 0)
                return "нет такого режима: " + mode;
            AppearanceService.barAutohide = mode;
            return "автоскрытие: " + mode + " (примерка, не сохранено)";
        }

        /// Зазор острова от краёв и между группами.
        function gap(value: string): string {
            if (value.length > 0)
                AppearanceService.barIslandGap = Math.max(0, Math.min(40, parseInt(value)));
            return "зазор: " + AppearanceService.barIslandGap;
        }

        /// Скругление острова. 0 — по толщине, то есть круглые торцы.
        function radius(value: string): string {
            if (value.length > 0)
                AppearanceService.barIslandRadius = Math.max(0, Math.min(40, parseInt(value)));
            return "скругление: " + AppearanceService.barIslandRadius
                 + (AppearanceService.barIslandRadius === 0 ? " (по толщине)" : "");
        }
    }

    IpcHandler {
        target: "tasks"
        enabled: true

        function open(): void { TaskService.panelOpen = true; }
        function close(): void { TaskService.panelOpen = false; }
        function toggle(): void { TaskService.panelOpen = !TaskService.panelOpen; }
    }

    IpcHandler {
        target: "ai"
        enabled: true

        function toggle(): void {
            if (GlobalService.aiPanelOpen)
                GlobalService.closeLeftCenter();
            else
                GlobalService.openLeftCenter("ai");
        }
        function open(): void { GlobalService.openLeftCenter("ai"); }
        function close(): void { if (GlobalService.aiPanelOpen) GlobalService.closeLeftCenter(); }
        function setMode(id: string): void { AiService.setMode(id); }

        /// Уровень разрешений. По той же причине, что send и commands: иначе
        /// его нельзя ни выставить, ни проверить, не нажимая в чужом окне.
        function permission(modeId: string, level: string): string {
            const id = modeId.length > 0 ? modeId : AiService.modeId;
            if (level.length > 0)
                AiService.setPermission(id, level);
            return id + ": " + AiService.permissionFor(id);
        }

        /// Рабочий каталог переписки. Та же причина, что у send и permission:
        /// иначе выбор нельзя ни сделать, ни проверить без нажатий в чужом окне.
        function folder(modeId: string, path: string): string {
            const id = modeId.length > 0 ? modeId : AiService.modeId;
            if (path.length > 0)
                AiService.setCwd(id, path);
            const now = AiService.cwdFor(id);
            return id + ": " + (now.length > 0 ? now : "(не выбран)");
        }

        /// Открыть каталог сразу с намерением: how — "continue", "resume"
        /// или пусто. По той же причине, что send и folder: иначе выбор из
        /// списка каталогов не проверить, не нажимая в чужом окне.
        function openFolder(path: string, how: string, sessionId: string): string {
            AiService.openFolder(path, how, sessionId);
            return AiService.modeId + ": " + AiService.cwd
                 + (how.length > 0 ? " (" + how + ")" : " (новый)");
        }

        /// Забыть каталог и вернуться к его выбору. По той же причине, что
        /// openFolder: без этого экран выбора не показать, не нажимая в
        /// чужом окне.
        function forgetFolder(modeId: string): string {
            const id = modeId.length > 0 ? modeId : AiService.modeId;
            AiService.clearCwd(id);
            return id + ": каталог забыт";
        }

        /// Разговор: начать заново, продолжить последний, вернуться к
        /// названному. По той же причине, что send и folder: иначе эти
        /// действия нельзя проверить, не нажимая в чужом окне.
        function conversation(what: string, sessionId: string): string {
            if (what === "new")
                AiService.newConversation();
            else if (what === "continue")
                AiService.continueLast();
            else if (what === "resume")
                AiService.resumeSession(sessionId);
            return AiService.modeId + ": " + what;
        }

        function expand(): void { GlobalService.aiPanelExpanded = true; }
        function collapse(): void { GlobalService.aiPanelExpanded = false; }
        function toggleExpand(): void {
            GlobalService.aiPanelExpanded = !GlobalService.aiPanelExpanded;
        }

        /// Отправка текста командой. Нужна не только для сценариев: без неё
        /// разговор нельзя проверить, не посылая синтетических нажатий в
        /// чужое окно.
        function send(text: string): void { AiService.send(text); }

        /// То же, но ответ вернётся голосом через компаньона. Им пользуется
        /// инструмент ask_agent: без этого он только показывал текст на
        /// экране, и голосовой разговор обрывался на полуслове.
        function askAloud(text: string): void { AiService.askAloud(text); }

        /// Что агент объявил, что понимает. По той же причине, что и send:
        /// иначе список команд нельзя посмотреть, не набрав «/» в чужом окне.
        function commands(modeId: string): string {
            const id = modeId.length > 0 ? modeId : AiService.modeId;
            const list = AiCommands.forMode(id);
            let out = id + ": " + list.length + "\n";
            for (let i = 0; i < list.length; i++)
                out += "  /" + list[i].name
                     + (list[i].hint.length > 0 ? " <" + list[i].hint + ">" : "")
                     + (list[i].description.length > 0
                        ? " — " + list[i].description.slice(0, 70) : "")
                     + "\n";
            return out;
        }
    }

    IpcHandler {
        target: "menuBar"
        enabled: true

        function open(menuId: string, screenName: string): void {
            MenuBarService.open(menuId, screenName);
        }

        function toggle(menuId: string, screenName: string): void {
            MenuBarService.toggle(menuId, screenName);
        }

        function closeAll(): void {
            MenuBarService.closeAll();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Quick Settings Subsystem (Phase 3 & 4)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "quicksettings"
        enabled: true

        function toggle(): void {
            GlobalService.toggleQuickPanel();
        }

        function open(): void {
            GlobalService.openQuickPanel();
        }

        function openSubpage(subpage: string): void {
            GlobalService.openQuickPanelSubpage(subpage);
        }

        function close(): void {
            GlobalService.closeQuickPanel();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Network Subsystem (Phase 4)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "network"
        enabled: true

        function toggleWifi(): void {
            NetworkService.toggleWifi();
        }

        function scan(): void {
            NetworkService.scan();
        }

        function connect(ssid: string, psk: string): void {
            NetworkService.connect(ssid, psk);
        }

        function disconnect(): void {
            NetworkService.disconnect();
        }

        function getActiveSsid(): string {
            return NetworkService.activeSsid;
        }

        function isWifiEnabled(): bool {
            return NetworkService.wifiEnabled;
        }

        function isEthernetConnected(): bool {
            return NetworkService.isEthernetConnected;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Bluetooth Subsystem (Phase 4)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "bluetooth"
        enabled: true

        function togglePower(): void {
            BluetoothService.togglePower();
        }

        function startDiscovery(): void {
            BluetoothService.startDiscovery();
        }

        function stopDiscovery(): void {
            BluetoothService.stopDiscovery();
        }

        function connect(mac: string): void {
            BluetoothService.connect(mac);
        }

        function disconnect(mac: string): void {
            BluetoothService.disconnect(mac);
        }

        function pair(mac: string): void {
            BluetoothService.pair(mac);
        }

        function isEnabled(): bool {
            return BluetoothService.enabled;
        }

        function getDevices(): string {
            return JSON.stringify(BluetoothService.pairedDevices);
        }

        function isDiscovering(): bool {
            return BluetoothService.discovering;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: MPRIS Media Player Subsystem (Phase 4)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "mpris"
        enabled: true

        function playPause(): void {
            MprisService.playPause();
        }

        function getActivePlayer(): string {
            return MprisService.activePlayer;
        }

        function next(): void {
            MprisService.next();
        }

        function previous(): void {
            MprisService.previous();
        }

        function seek(pos: real): void {
            MprisService.seek(pos);
        }

        function getTrackTitle(): string {
            return MprisService.trackTitle;
        }

        function getTrackArtist(): string {
            return MprisService.trackArtist;
        }

        function isPlaying(): bool {
            return MprisService.isPlaying;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Appearance Subsystem (Phase 3)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "appearance"
        enabled: true

        function generatePalette(source: string, mode: string): void {
            AppearanceService.generatePalette(source, mode);
        }

        function triggerFallback(): void {
            // Asked for explicitly, so it overrides the guard that stops a
            // failed regeneration from replacing a working palette.
            AppearanceService.triggerFallback(true);
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Audio Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "audio"
        enabled: true

        function setVolume(val: real): void {
            AudioService.setVolume(val);
        }

        function incrementVolume(step: real): void {
            AudioService.incrementVolume(step);
        }

        function decrementVolume(step: real): void {
            AudioService.decrementVolume(step);
        }

        function toggleMute(): void {
            AudioService.toggleMute();
        }

        function setMicVolume(val: real): void {
            AudioService.setMicVolume(val);
        }

        function toggleMicMute(): void {
            AudioService.toggleMicMute();
        }

        function setDefaultSink(id: string): void {
            AudioService.setDefaultSink(id);
        }

        function setDefaultSource(id: string): void {
            AudioService.setDefaultSource(id);
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Brightness Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "brightness"
        enabled: true

        function setBrightness(val: real): void {
            BrightnessService.setScreenBrightness(val);
        }

        function increment(step: real): void {
            BrightnessService.incrementScreenBrightness(step);
        }

        function decrement(step: real): void {
            BrightnessService.decrementScreenBrightness(step);
        }

        function setKbdBrightness(val: real): void {
            BrightnessService.setKbdBrightness(val);
        }

        function incrementKbdBrightness(): void {
            BrightnessService.incrementKbdBrightness();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Screencopy & Screen Capture Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "screencopy"
        enabled: true

        function captureRegion(geometry: string): void {
            ScreencopyService.captureRegion(geometry, null);
        }

        function captureScreen(screenName: string): void {
            ScreencopyService.captureScreen(screenName, null);
        }

        function cancel(): void {
            ScreencopyService.cancelCapture();
        }

        function getLastCapturePath(): string {
            return ScreencopyService.lastCapturePath;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Clipboard Management Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "clipboard"
        enabled: true

        function copy(text: string): void {
            ClipboardService.copyText(text);
        }

        function copyText(text: string): void {
            ClipboardService.copyText(text);
        }

        function copyImage(path: string): void {
            ClipboardService.copyImage(path);
        }

        function decode(id: string): void {
            ClipboardService.decodeEntry(id, null);
        }

        function clear(): void {
            ClipboardService.clearHistory(null);
        }

        function refresh(): void {
            ClipboardService.queryHistory(50, null);
        }

        function update(): void {
            ClipboardService.requestRefresh();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Cliphist Daemon Watcher Hook
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "cliphistService"
        enabled: true

        function update(): void {
            ClipboardService.requestRefresh();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Notifications Subsystem (Phase 2)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "notifications"
        enabled: true

        function dismiss(id: int): void {
            NotificationService.dismissNotification(id);
        }

        function dismissNotification(id: int): void {
            NotificationService.dismissNotification(id);
        }

        function dismissAll(): void {
            NotificationService.dismissAll();
        }

        function clearHistory(): void {
            NotificationService.clearHistory();
        }

        function pauseTimeout(id: int): void {
            NotificationService.pauseTimeout(id);
        }

        function resumeTimeout(id: int): void {
            NotificationService.resumeTimeout(id);
        }

        function pause(id: int): void {
            NotificationService.pauseTimeout(id);
        }

        function resume(id: int): void {
            NotificationService.resumeTimeout(id);
        }

        function invokeAction(id: int, actionKey: string): void {
            NotificationService.invokeAction(id, actionKey);
        }

        function invoke(id: int, actionKey: string): void {
            NotificationService.invokeAction(id, actionKey);
        }

        function getPopupCount(): int {
            return NotificationService.popupCount;
        }

        function getHistoryCount(): int {
            return NotificationService.historyCount;
        }

        function getUnreadCount(): int {
            return NotificationService.unreadCount;
        }

        function sendTest(summary: string, body: string, urgency: string): int {
            return NotificationService.sendTestNotification("CLI_Test", summary, body, urgency, -1, []);
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Quasar Launcher Theme Sync (Phase 6)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "quasar"
        enabled: true

        function sync(): void {
            QuasarService.syncTheme();
        }

        function getThemePath(): string {
            return QuasarService.themePath;
        }

        function getSyncCount(): int {
            return QuasarService.syncCount;
        }

        function isSyncing(): bool {
            return QuasarService.isSyncing;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Hermes ACP Agent Subsystem (Phase 7)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "hermes"
        enabled: true

        function prompt(text: string): bool {
            return HermesService.prompt(text);
        }

        function cancel(): void {
            HermesService.cancel();
        }

        function newSession(): void {
            HermesService.newSession();
        }

        function shutdown(): void {
            HermesService.shutdown();
        }

        function isConnected(): bool {
            return HermesService.connected;
        }

        function isGenerating(): bool {
            return HermesService.isGenerating;
        }

        function getSessionId(): string {
            return HermesService.sessionId;
        }

        function getResponse(): string {
            return HermesService.currentResponse;
        }

        function getThought(): string {
            return HermesService.currentThought;
        }

        function getLastError(): string {
            return HermesService.lastError;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Settings Hub Subsystem (Phase 8)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "settings"
        enabled: true

        function open(): void {
            GlobalService.openSettings();
        }

        function close(): void {
            GlobalService.closeSettings();
        }

        function toggle(): void {
            GlobalService.toggleSettings();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Hermes Slide-Out Panel (R6)
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "hermespanel"
        enabled: true

        function open(): void {
            GlobalService.openHermesPanel();
        }

        function close(): void {
            GlobalService.closeHermesPanel();
        }

        function toggle(): void {
            GlobalService.toggleHermesPanel();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: System Monitor Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "systeminfo"
        enabled: true

        function toggle(): void {
            GlobalService.toggleSystemInfo();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Keybindings Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "binds"
        enabled: true

        function toggle(): void {
            GlobalService.toggleBinds();
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Меню бара
    //
    // Открыть меню можно было только мышью. Теперь ещё и командой — это и
    // клавише даёт куда повеситься, и даёт посмотреть на меню, не целясь
    // курсором в двадцать восемь точек высоты.
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "menu"
        enabled: true

        function open(which: string): void {
            // Меню заводятся по паре «имя + экран»: с пустым экраном ключ не
            // совпадает ни с одним из них, служба считает меню открытым, а на
            // экране пусто. Берём монитор под курсором.
            const screen = (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor)
                ? (Hyprland.focusedMonitor.name || "") : "";
            MenuBarService.open(which, screen);
        }

        function close(): void {
            MenuBarService.closeAll();
        }

        function status(): string {
            return MenuBarService.activeKey === "" ? "закрыто" : MenuBarService.activeKey;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Левый центр
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "leftcenter"
        enabled: true

        function toggle(): void {
            GlobalService.toggleLeftCenter();
        }

        function close(): void {
            GlobalService.closeLeftCenter();
        }

        /// Открыть на вкладке: home, web или ai.
        function open(tab: string): string {
            if (tab === "feed")
                tab = "web";
            if (["home", "web", "ai"].indexOf(tab) < 0)
                return "нет такой вкладки: " + tab + " (home, web, ai)";
            GlobalService.openLeftCenter(tab);
            return "ok";
        }

        function status(): string {
            return GlobalService.leftCenterOpen
                ? "открыт: " + GlobalService.leftCenterTab : "закрыт";
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Загрузочный занавес
    //
    // Показать его по требованию — единственный способ посмотреть на анимацию
    // не перезагружаясь. Сам он поднимается только при входе.
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "curtain"
        enabled: true

        // Не show: у самого `qs ipc` есть подкоманда show, и вызов
        // `ipc call curtain show` до обработчика не доходит — CLI отвечает
        // раньше списком функций.
        function play(): void {
            bootCurtain.show();
        }

        function hide(): void {
            bootCurtain.dismiss();
        }

        function status(): string {
            if (!bootCurtain.active)
                return "занавес убран";
            return (bootCurtain.leaving ? "занавес растворяется" : "занавес на экране")
                + ", время сценария " + bootCurtain.t.toFixed(1) + " с";
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Lockscreen Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "lock"
        enabled: true

        function lock(): void {
            LockscreenService.lock();
        }

        function toggle(): void {
            // Lock requests must never bypass PAM when already locked.
            LockscreenService.toggle();
        }

        function isLocked(): bool {
            return LockscreenService.locked;
        }
    }

    // -------------------------------------------------------------------------
    // IPC Handler: Kurve Audio Visualizer Subsystem
    // -------------------------------------------------------------------------
    IpcHandler {
        target: "visualizer"
        enabled: true

        function toggle(): void {
            CavaService.toggleVisible();
        }

        function togglePin(): void {
            CavaService.togglePin();
        }

        function nextScreen(): void {
            CavaService.nextScreen();
        }

        function nextMode(): void {
            CavaService.nextMode();
        }

        function setMode(m: int): void {
            CavaService.setMode(m);
        }

        function nextPalette(): void {
            CavaService.nextPalette();
        }

        function setPalette(p: string): void {
            CavaService.setPalette(p);
        }

        function status(): string {
            return JSON.stringify({
                visible: CavaService.widgetVisible,
                pinOnTop: CavaService.pinOnTop,
                targetScreen: CavaService.targetScreen,
                mode: CavaService.mode,
                modeName: CavaService.modeNames[CavaService.mode],
                palette: CavaService.palette,
                hasAudio: CavaService.hasAudio
            });
        }
    }

}

