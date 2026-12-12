pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

import "ProcessHelper.js" as ProcessHelper

/**
 * NotificationService.qml - Quasar Quickshell Notification Daemon & State Manager
 *
 * Implements:
 * 1. DBus org.freedesktop.Notifications server daemon using Quickshell NotificationServer.
 * 2. Active popups model tracking id, notification object, expire timeout, remaining time, paused state, and timers.
 * 3. Urgency-based timeout policies (Low: 4000ms, Normal: 6000ms, Critical: 0ms/persistent).
 * 4. Per-card hover pause/resume mechanics with a 1500ms safety floor.
 * 5. Programmatic action invocation, manual dismissals, history tracking, and test injection.
 */
Singleton {
    id: root

    // =========================================================================
    // Public Reactive Properties
    // =========================================================================
    readonly property var notifications: m_historyList
    readonly property var popups: m_popupList
    readonly property int unreadCount: m_unreadCount
    readonly property int popupCount: m_popupList.length
    readonly property int historyCount: m_historyList.length
    readonly property bool ready: m_isReady

    // Configurable Timeout Defaults (ms)
    property int defaultTimeoutMs: 6000
    property int lowTimeoutMs: 4000
    property int criticalTimeoutMs: 0
    property int maxVisiblePopups: 6

    // Do Not Disturb & Banner Display State (synced via first-class Quickshell IPC and SettingsStore)
    property bool dnd: false
    property bool bannersEnabled: true

    /// Переключатель «не беспокоить».
    ///
    /// Эти функции жили только внутри IpcHandler ниже, то есть были методами
    /// обработчика, а не службы: NotificationService.setDnd(...) не
    /// существовало вовсе. И плитка в быстрой панели, и кнопка Mute в
    /// карточке уведомлений звали несуществующий метод — и молча ничего не
    /// делали. По шине всё это время работало, отсюда и впечатление, что
    /// «режим есть, а кнопка мёртвая».
    function setDnd(val: bool): void {
        const next = Boolean(val);
        if (root.dnd === next)
            return;
        root.dnd = next;
        root.persistDnd(next);
    }

    function toggleDnd(): void {
        root.setDnd(!root.dnd);
    }

    /// Без записи на диск состояние жило бы до первой же правки settings.json:
    /// файл перечитывается по изменению и затирает dnd тем, что лежит в нём.
    /// То есть даже почини мы только вызов, режим слетал бы сам собой.
    function persistDnd(val: bool): void {
        dndSaveProc.command = ["python3", "-c",
            "import json, os, sys; p = os.path.expanduser('~/.config/quasar/settings.json'); "
            + "os.makedirs(os.path.dirname(p), exist_ok=True); "
            + "d = json.load(open(p)) if os.path.exists(p) else {}; "
            + "d.setdefault('desktop', {}).setdefault('notifications', {})['dnd'] = (sys.argv[1] == '1'); "
            + "open(p, 'w').write(json.dumps(d, indent=4))",
            val ? "1" : "0"];
        dndSaveProc.running = true;
    }

    Process { id: dndSaveProc }

    IpcHandler {
        target: "notifs"

        function setDnd(val: bool): void {
            root.setDnd(val);
        }

        function getDnd(): bool {
            return root.dnd;
        }

        function setBanners(val: bool): void {
            root.bannersEnabled = Boolean(val);
        }

        function getBanners(): bool {
            return root.bannersEnabled;
        }
    }

    Process {
        id: initSettingsReader
        command: ["python3", "-c", "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); d = json.load(open(p)) if os.path.exists(p) else {}; notifs = d.get('desktop', {}).get('notifications', {}); print(json.dumps({'dnd': notifs.get('dnd', False), 'banners': notifs.get('banners', True)}))"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const parsed = JSON.parse(data.trim());
                    root.dnd = Boolean(parsed.dnd);
                    root.bannersEnabled = (parsed.banners !== undefined) ? Boolean(parsed.banners) : true;
                } catch(e) {}
            }
        }
        Component.onCompleted: running = true
    }

    FileView {
        id: settingsFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + settingsFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + settingsFile.path + ": " + FileViewError.toString(error));
        }
        path: (Quickshell.env("HOME") + "/.config/quasar/settings.json")
        watchChanges: true
        preload: true
        // watchChanges only announces that the file moved; it does not re-read
        // it. Without this the shell reads settings once at startup and never
        // again -- which is why nothing the settings app wrote ever arrived.
        onFileChanged: settingsFile.reload()

        onTextChanged: {
            root.updateFromSettings();
        }

        Component.onCompleted: {
            root.updateFromSettings();
        }
    }

    function updateFromSettings(): void {
        try {
            settingsFile.reload();
            const raw = settingsFile.text();
            if (!raw || raw.trim().length === 0) return;
            const parsed = JSON.parse(raw);
            const notifs = (parsed.desktop && parsed.desktop.notifications) ? parsed.desktop.notifications : {};
            if (notifs.dnd !== undefined) root.dnd = Boolean(notifs.dnd);
            root.bannersEnabled = (notifs.banners !== undefined) ? Boolean(notifs.banners) : true;
        } catch(e) {}
    }

    // =========================================================================
    // Public Signals
    // =========================================================================
    signal notificationReceived(var notification)
    signal notificationAdded(var notification)
    signal notificationDismissed(int id)
    signal notificationExpired(int id)
    signal timeoutPaused(int id)
    signal timeoutResumed(int id)
    signal actionInvoked(int id, string actionKey)
    signal historyCleared()

    // =========================================================================
    // Private State Storage
    // =========================================================================
    property var m_popupList: []
    /// id → живой объект уведомления и id → таймер. Держатся вне записей,
    /// чтобы в списки на экране не попадали указатели на объекты, которые
    /// Quickshell удаляет сам.
    property var m_objects: ({})
    property var m_timers: ({})

    function dropTimer(id: int): void {
        const t = root.m_timers[id];
        if (!t)
            return;
        t.stop();
        t.destroy();
        delete root.m_timers[id];
    }
    property var m_historyList: []
    property var m_popupMap: ({})
    property var m_historyMap: ({})
    property int m_unreadCount: 0
    property bool m_isReady: false
    property int m_mockIdCounter: 10000

    // Component for per-notification expiration timers
    Component {
        id: timerComponent
        Timer {
            id: innerTimer
            required property int notifId
            repeat: false
            running: false
            onTriggered: root.handleTimeoutTriggered(notifId)
        }
    }

    // =========================================================================
    // Native Quickshell DBus Server
    // =========================================================================
    NotificationServer {
        id: notifServer
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        bodySupported: true
        imageSupported: true
        persistenceSupported: true
        keepOnReload: false

        onNotification: (notification) => {
            // CRITICAL: Prevent Quickshell C++ auto-destruction
            notification.tracked = true;
            root.processIncomingNotification(notification);
        }
    }

    // =========================================================================
    // Core Lifecycle Methods
    // =========================================================================
    function init(): void {
        if (m_isReady) return;
        console.log("[NotificationService] Initializing Notification Daemon on DBus org.freedesktop.Notifications...");
        m_isReady = true;
    }

    function processIncomingNotification(notif): void {
        if (!notif) return;
        const id = notif.id;

        // Parse Urgency (0: Low, 1: Normal, 2: Critical)
        let urgencyNum = 1;
        if (notif.urgency !== undefined && notif.urgency !== null) {
            if (typeof notif.urgency === "number") {
                urgencyNum = notif.urgency;
            } else if (typeof notif.urgency === "string") {
                const uStr = notif.urgency.toLowerCase();
                if (uStr === "low" || uStr === "0") urgencyNum = 0;
                else if (uStr === "critical" || uStr === "urgent" || uStr === "2") urgencyNum = 2;
                else urgencyNum = 1;
            } else {
                urgencyNum = Number(notif.urgency) || 1;
            }
        } else if (notif.hints && notif.hints.urgency !== undefined) {
            urgencyNum = Number(notif.hints.urgency) || 1;
        }

        const isTransient = Boolean(notif.transient || (notif.hints && notif.hints.transient));
        const isResident = Boolean(notif.resident || (notif.hints && notif.hints.resident));

        // Format actions list
        const formattedActions = [];
        if (notif.actions) {
            for (let i = 0; i < notif.actions.length; ++i) {
                const act = notif.actions[i];
                if (typeof act === "string") {
                    formattedActions.push({
                        identifier: act,
                        text: act,
                        invoke: null
                    });
                } else if (act) {
                    formattedActions.push({
                        identifier: act.identifier || "",
                        text: act.text || act.identifier || "Action",
                        invoke: (typeof act.invoke === "function") ? function() { act.invoke(); } : null
                    });
                }
            }
        }

        // Calculate timeout in milliseconds
        let timeout = root.defaultTimeoutMs;
        const expireTimeout = (notif.expireTimeout !== undefined && notif.expireTimeout !== null) ? Number(notif.expireTimeout) : -1;
        if (expireTimeout > 0) {
            timeout = expireTimeout;
        } else if (expireTimeout === 0 || urgencyNum === 2) {
            timeout = 0; // Persistent (never auto-expires)
        } else if (urgencyNum === 0) {
            timeout = root.lowTimeoutMs; // 4000ms
        } else {
            timeout = root.defaultTimeoutMs; // 6000ms
        }

        // Handle replaces_id or existing ID timer cleanup
        if (m_popupMap[id]) {
            const oldItem = m_popupMap[id];
            if (root.m_timers[id]) {
                root.m_timers[id].stop();
                root.m_timers[id].destroy();
                delete root.m_timers[id];
            }
        }

        // Build normalized item
        const item = {
            id: id,
            appName: notif.appName || "",
            appIcon: notif.appIcon || "",
            summary: notif.summary || "",
            body: notif.body || "",
            image: notif.image || "",
            urgency: urgencyNum,
            expireTimeout: expireTimeout,
            actions: formattedActions,
            isTransient: isTransient,
            isResident: isResident,
            hints: notif.hints || {},
            time: Date.now(),
            isPopup: true,
            totalTimeoutMs: timeout,
            remainingMs: timeout,
            startTime: Date.now(),
            isPaused: false
        };

        // Живой объект уведомления — отдельно от записи. Записи уходят в
        // списки на экране, и Qt превращает их в свои словари вместе со всеми
        // указателями. После expire() или dismiss() Quickshell объект удаляет,
        // а запись в истории оставалась с висячим указателем: при следующей
        // сборке строки списка оболочка падала (segfault в fromQVariantMap,
        // 30.09.2026, сразу после «Notification #1..#5 expired»).
        root.m_objects[id] = notif;
        if (notif.closed && typeof notif.closed.connect === "function")
            notif.closed.connect(function() { delete root.m_objects[id]; });

        // Attach timer if auto-expiring
        if (timeout > 0) {
            const timerInstance = timerComponent.createObject(root, {
                notifId: id,
                interval: timeout
            });
            root.m_timers[id] = timerInstance;
            timerInstance.running = true;
        }

        m_popupMap[id] = item;
        m_historyMap[id] = item;

        // Update popup list (strictly suppress if DND is active or banners disabled)
        const showToast = (!root.dnd && root.bannersEnabled);
        if (showToast) {
            const updatedPopups = m_popupList.filter(p => p.id !== id);
            updatedPopups.unshift(item);
            m_popupList = updatedPopups;
        }

        // Update history list
        if (!isTransient) {
            const updatedHistory = m_historyList.filter(h => h.id !== id);
            updatedHistory.unshift(item);
            m_historyList = updatedHistory;
            m_unreadCount++;
        }

        root.notificationReceived(item);
        root.notificationAdded(item);
    }

    function handleTimeoutTriggered(id: int): void {
        console.log(`[NotificationService] Notification #${id} expired.`);
        const item = m_popupMap[id];
        if (!item) return;

        // Destroy timer
        root.dropTimer(id);

        // Remove from active popups
        removePopup(id);

        // Notify client and cleanup
        const obj = root.m_objects[id];
        delete root.m_objects[id];
        if (obj && typeof obj.expire === "function") {
            obj.expire();
        }

        if (item.isTransient) {
            removeHistory(id);
        }

        root.notificationExpired(id);
    }

    function pauseTimeout(id: int): void {
        const item = m_popupMap[id];
        if (!item || item.totalTimeoutMs === 0 || item.isPaused) return;

        const t = root.m_timers[id];
        if (t && t.running) {
            t.stop();
            const elapsed = Date.now() - item.startTime;
            item.remainingMs = Math.max(0, item.remainingMs - elapsed);
            item.isPaused = true;
            root.timeoutPaused(id);
        }
    }

    function resumeTimeout(id: int): void {
        const item = m_popupMap[id];
        if (!item || item.totalTimeoutMs === 0 || !item.isPaused) return;

        const t = root.m_timers[id];
        if (t) {
            const resumeInterval = Math.max(item.remainingMs, 1500);
            item.remainingMs = resumeInterval;
            t.interval = resumeInterval;
            item.startTime = Date.now();
            item.isPaused = false;
            t.restart();
            root.timeoutResumed(id);
        }
    }

    function dismiss(id: int): void {
        console.log(`[NotificationService] Dismissing notification #${id}`);
        const item = m_popupMap[id] || m_historyMap[id];

        root.dropTimer(id);

        removePopup(id);
        removeHistory(id);

        const obj = root.m_objects[id];
        delete root.m_objects[id];
        if (obj && typeof obj.dismiss === "function") {
            obj.dismiss();
        }

        root.notificationDismissed(id);
    }

    function dismissNotification(id: int): void {
        root.dismiss(id);
    }

    function dismissAll(): void {
        console.log("[NotificationService] Dismissing all notifications");
        const activeIds = m_popupList.map(p => p.id);
        for (let i = 0; i < activeIds.length; ++i) {
            dismiss(activeIds[i]);
        }
    }

    function clearHistory(): void {
        m_historyList = [];
        m_historyMap = ({});
        m_unreadCount = 0;
        root.historyCleared();
    }

    function invokeAction(id: int, actionKey: string): void {
        console.log(`[NotificationService] Invoking action '${actionKey}' on #${id}`);
        const item = m_popupMap[id] || m_historyMap[id];
        if (!item) {
            console.warn(`[NotificationService] Notification #${id} not found for action invocation.`);
            return;
        }

        const obj = root.m_objects[id];
        if (obj && obj.actions) {
            for (let i = 0; i < obj.actions.length; ++i) {
                const act = obj.actions[i];
                if (act.identifier === actionKey && typeof act.invoke === "function") {
                    act.invoke();
                    break;
                }
            }
        } else if (item.actions) {
            for (let i = 0; i < item.actions.length; ++i) {
                const act = item.actions[i];
                if (act.identifier === actionKey && typeof act.invoke === "function") {
                    act.invoke();
                    break;
                }
            }
        }

        root.actionInvoked(id, actionKey);

        if (!item.isResident) {
            dismiss(id);
        }
    }

    function removePopup(id: int): void {
        delete m_popupMap[id];
        m_popupList = m_popupList.filter(p => p.id !== id);
    }

    function removeHistory(id: int): void {
        delete m_historyMap[id];
        m_historyList = m_historyList.filter(h => h.id !== id);
    }

    // =========================================================================
    // Programmatic Test Hooks
    // =========================================================================
    function sendTestNotification(appName: string, summary: string, body: string, urgency: string, timeoutMs: int, actions: var): int {
        m_mockIdCounter++;
        const testId = m_mockIdCounter;

        let uNum = 1;
        if (urgency === "low" || urgency === "0") uNum = 0;
        else if (urgency === "critical" || urgency === "urgent" || urgency === "2") uNum = 2;

        const rawActions = [];
        if (actions && Array.isArray(actions)) {
            for (let i = 0; i < actions.length; ++i) {
                const a = actions[i];
                if (typeof a === "string") {
                    rawActions.push({
                        identifier: a,
                        text: a,
                        invoke: function() { console.log(`[TestNotification] Action '${a}' invoked on #${testId}`); }
                    });
                } else if (a) {
                    rawActions.push({
                        identifier: a.identifier || a.key || `act_${i}`,
                        text: a.text || a.label || "Action",
                        invoke: function() { console.log(`[TestNotification] Action invoked on #${testId}`); }
                    });
                }
            }
        }

        const mockNotif = {
            id: testId,
            appName: appName || "Test Application",
            appIcon: "dialog-information",
            summary: summary || "Test Notification Summary",
            body: body || "Test Notification Body Text",
            image: "",
            urgency: uNum,
            expireTimeout: (timeoutMs !== undefined && timeoutMs !== null) ? timeoutMs : -1,
            actions: rawActions,
            transient: false,
            resident: false,
            hints: { urgency: uNum },
            dismiss: function() { console.log(`[TestNotification] Mock notification #${testId} dismissed.`); },
            expire: function() { console.log(`[TestNotification] Mock notification #${testId} expired.`); }
        };

        processIncomingNotification(mockNotif);
        return testId;
    }

    function notify(appName: string, summary: string, body: string, urgency: string, timeoutMs: int): int {
        return sendTestNotification(appName, summary, body, urgency, timeoutMs, []);
    }
}
