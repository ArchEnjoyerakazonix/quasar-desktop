pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * TaskService.qml — the planner behind the bar's Tasks panel.
 *
 * One task looks like:
 *
 *   { id, title, done, due, priority, notes, created, completed, notified }
 *
 * `due` is a millisecond epoch, 0 when the task has no date. `notified` holds
 * which reminders have already gone out ("soon", "due") so a restart does not
 * fire them again.
 *
 * State lives in ~/.config/quasar/tasks.json, written whole on every
 * change. It is a personal task list, not a database: rewriting a few
 * kilobytes costs nothing and keeps the file readable and hand-editable.
 */
Singleton {
    id: root

    readonly property string filePath: Quickshell.env("HOME") + "/.config/quasar/tasks.json"

    property var tasks: []
    property bool loaded: false

    /// The bar button and the panel talk through this, rather than through
    /// each other: neither has to exist for the other to work.
    property bool panelOpen: false

    /// Centre of the bar's Tasks button, in screen pixels. The panel hangs off
    /// it instead of off the right edge: a menu that opens on the far side of
    /// the screen from the thing you clicked is a menu you have to go looking
    /// for. -1 until the button has been laid out.
    property real anchorX: -1

    function togglePanel(): void { root.panelOpen = !root.panelOpen; }

    /// Bumped whenever the list changes, so views that derive from it refresh.
    property int revision: 0

    // Notifications the user can turn off from the panel itself.
    property bool remindersEnabled: true

    // ---- derived buckets ---------------------------------------------------
    // Recomputed from `tasks` and from `now`, so a task slides from Upcoming to
    // Today to Overdue on its own while the panel is open.
    property double now: Date.now()

    // ---- Notion Objective / Goal Mode --------------------------------------
    property string goalTitle: ""
    property var goalItems: []

    readonly property int goalDoneCount: {
        const list = root.goalItems || [];
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].done) count++;
        }
        return count;
    }

    readonly property int goalTotalCount: (root.goalItems || []).length

    readonly property real goalProgress: root.goalTotalCount > 0
        ? (root.goalDoneCount / root.goalTotalCount)
        : 0

    function setGoal(title: string): void {
        const clean = String(title || "").trim();
        if (clean.length === 0) return;
        root.goalTitle = clean;
        root.revision += 1;
        root.save();
    }

    function clearGoal(): void {
        root.goalTitle = "";
        root.goalItems = [];
        root.revision += 1;
        root.save();
    }

    function addGoalItem(title: string): void {
        const clean = String(title || "").trim();
        if (clean.length === 0) return;
        const list = (root.goalItems || []).slice();
        list.push({
            id: "gi" + Date.now() + "-" + Math.floor(Math.random() * 10000),
            title: clean,
            done: false
        });
        root.goalItems = list;
        root.revision += 1;
        root.save();
    }

    function toggleGoalItem(id: string): void {
        const list = (root.goalItems || []).slice();
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id) {
                list[i] = Object.assign({}, list[i], { done: !list[i].done });
                break;
            }
        }
        root.goalItems = list;
        root.revision += 1;
        root.save();
    }

    function removeGoalItem(id: string): void {
        const list = (root.goalItems || []).filter(item => item.id !== id);
        root.goalItems = list;
        root.revision += 1;
        root.save();
    }

    readonly property double todayEnd: {
        const d = new Date(root.now);
        d.setHours(23, 59, 59, 999);
        return d.getTime();
    }

    readonly property var pending: (root.tasks || []).filter(t => !t.done)
    readonly property var completed: (root.tasks || []).filter(t => t.done)

    readonly property var overdue: root.pending
        .filter(t => t.due > 0 && t.due < root.now)
        .sort((a, b) => a.due - b.due)

    readonly property var today: root.pending
        .filter(t => t.due >= root.now && t.due <= root.todayEnd)
        .sort((a, b) => a.due - b.due)

    readonly property var upcoming: root.pending
        .filter(t => t.due > root.todayEnd)
        .sort((a, b) => a.due - b.due)

    readonly property var someday: root.pending
        .filter(t => !t.due || t.due === 0)
        .sort((a, b) => root.weight(b.priority) - root.weight(a.priority))

    readonly property int openCount: root.pending.length
    readonly property int overdueCount: root.overdue.length

    /// Everything that was due today plus everything finished today -- the
    /// number the ring in the panel header reports.
    readonly property int doneToday: root.completed.filter(t => {
        if (!t.completed) return false;
        const d = new Date(t.completed);
        const n = new Date(root.now);
        return d.toDateString() === n.toDateString();
    }).length

    readonly property real todayProgress: {
        const total = root.doneToday + root.today.length + root.overdue.length;
        return total > 0 ? root.doneToday / total : 0;
    }

    function weight(priority: string): int {
        return priority === "high" ? 2 : (priority === "low" ? 0 : 1);
    }

    // ---- mutations ---------------------------------------------------------
    function create(title: string, due: double, priority: string): void {
        root.addTask(title, due, priority);
    }

    function addTask(title: string, due: double, priority: string): void {
        const clean = String(title || "").trim();
        if (clean.length === 0)
            return;

        const list = (root.tasks || []).slice();
        list.push({
            id: "t" + Date.now() + "-" + Math.floor(Math.random() * 100000),
            title: clean,
            done: false,
            due: due || 0,
            priority: priority || "normal",
            notes: "",
            created: Date.now(),
            completed: 0,
            notified: []
        });
        root.commit(list);
    }

    function findIndex(id: string): int {
        const list = root.tasks || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id)
                return i;
        }
        return -1;
    }

    function update(id: string, changes: var): void {
        const at = root.findIndex(id);
        if (at < 0)
            return;
        const list = root.tasks.slice();
        const copy = Object.assign({}, list[at], changes);
        list[at] = copy;
        root.commit(list);
    }

    function toggleDone(id: string): void {
        const at = root.findIndex(id);
        if (at < 0)
            return;
        const wasDone = root.tasks[at].done === true;
        root.update(id, {
            done: !wasDone,
            completed: wasDone ? 0 : Date.now(),
            // Finishing a task cancels its reminders; reopening it arms them again.
            notified: wasDone ? [] : ["soon", "due"]
        });
    }

    function setDue(id: string, due: double): void {
        // A new time is a new reminder: whatever already fired no longer applies.
        root.update(id, { due: due || 0, notified: [] });
    }

    function setPriority(id: string, priority: string): void {
        root.update(id, { priority: priority });
    }

    function setTitle(id: string, title: string): void {
        const clean = String(title || "").trim();
        if (clean.length > 0)
            root.update(id, { title: clean });
    }

    function removeTask(id: string): void {
        root.commit((root.tasks || []).filter(t => t.id !== id));
    }

    function clearCompleted(): void {
        root.commit((root.tasks || []).filter(t => !t.done));
    }

    // ---- time helpers ------------------------------------------------------
    /// Today at hh:mm, rolled to tomorrow when that moment has already passed.
    function atHour(hour: int, minute: int): double {
        const d = new Date();
        d.setHours(hour, minute || 0, 0, 0);
        if (d.getTime() <= Date.now())
            d.setDate(d.getDate() + 1);
        return d.getTime();
    }

    function inMinutes(minutes: int): double {
        return Date.now() + minutes * 60000;
    }

    function tomorrowAt(hour: int): double {
        const d = new Date();
        d.setDate(d.getDate() + 1);
        d.setHours(hour, 0, 0, 0);
        return d.getTime();
    }

    function nextWeek(): double {
        const d = new Date();
        d.setDate(d.getDate() + 7);
        d.setHours(9, 0, 0, 0);
        return d.getTime();
    }

    /// Reads a typed deadline and returns an epoch, or 0 when it makes no
    /// sense. Deliberately small: the four shapes a person actually types.
    ///
    ///   45          -> 45 minutes from now
    ///   30m  2h  3d -> that far from now
    ///   18:30       -> today at 18:30, tomorrow if that has gone
    ///   tomorrow    -> tomorrow morning
    ///
    /// Anything else returns 0 and the field says so rather than guessing.
    function parseWhen(text: string): double {
        const raw = String(text || "").trim().toLowerCase();
        if (raw.length === 0)
            return 0;

        if (raw === "tomorrow" || raw === "tmr")
            return root.tomorrowAt(9);
        if (raw === "tonight")
            return root.atHour(19, 0);

        // 18:30 / 8.05 -- a clock time.
        const clock = raw.match(/^([0-9]{1,2})[:.]([0-9]{2})$/);
        if (clock) {
            const h = parseInt(clock[1], 10);
            const m = parseInt(clock[2], 10);
            if (h > 23 || m > 59)
                return 0;
            return root.atHour(h, m);
        }

        // 45 / 30m / 2h / 3d / 1w -- a span from now. Cyrillic units are
        // accepted too: the unit letter is the one character you type without
        // looking, and on a ru layout "30m" comes out "30\u043c".
        const span = raw.match(/^([0-9]+)\s*([mhdw\u043c\u0447\u0434\u043d]?)$/);
        if (span) {
            const n = parseInt(span[1], 10);
            if (n <= 0)
                return 0;
            switch (span[2]) {
            case "h": case "\u0447": return root.inMinutes(n * 60);
            case "d": case "\u0434": return root.inMinutes(n * 60 * 24);
            case "w": case "\u043d": return root.inMinutes(n * 60 * 24 * 7);
            default:  return root.inMinutes(n);   // bare number means minutes
            }
        }

        return 0;
    }

    /// "18:40", "Tomorrow 09:00", "Fri 14:00", "12 Oct" -- short enough for a
    /// badge, specific enough to plan by.
    function dueLabel(due: double): string {
        if (!due || due === 0)
            return "";
        const d = new Date(due);
        const n = new Date(root.now);
        const time = Qt.formatDateTime(d, "HH:mm");

        const sameDay = d.toDateString() === n.toDateString();
        if (sameDay)
            return time;

        const t = new Date(n);
        t.setDate(t.getDate() + 1);
        if (d.toDateString() === t.toDateString())
            return qsTr("Tomorrow ") + time;

        const days = Math.round((d.getTime() - n.getTime()) / 86400000);
        if (days > 0 && days < 7)
            return Qt.formatDateTime(d, "ddd HH:mm");

        return Qt.formatDateTime(d, "d MMM");
    }

    /// How late a task is, for the overdue badge.
    function lateLabel(due: double): string {
        const mins = Math.floor((root.now - due) / 60000);
        if (mins < 60)
            return qsTr("%1 min late").arg(Math.max(1, mins));
        const hours = Math.floor(mins / 60);
        if (hours < 24)
            return qsTr("%1 h late").arg(hours);
        return qsTr("%1 d late").arg(Math.floor(hours / 24));
    }

    // ---- reminders ---------------------------------------------------------
    // notify-send rather than a private channel: it goes through the same
    // notification daemon as everything else, so a task reminder looks like
    // every other notification on this desktop and lands in the same history.
    function notify(task: var, kind: string): void {
        const urgency = task.priority === "high" ? "critical" : "normal";
        const summary = kind === "soon" ? qsTr("Task due soon") : qsTr("Task due now");
        const when = root.dueLabel(task.due);
        Quickshell.execDetached([
            "notify-send",
            "-a", "Quasar Tasks",
            "-u", urgency,
            // No -i: "task-due" is not an icon any theme here ships, so it
            // resolved to nothing and the banner fell back to a bell.
            summary,
            when.length > 0 ? (task.title + "  •  " + when) : task.title
        ]);
    }

    Timer {
        // The clock the whole panel reads from. 20 s is fine for minute-grained
        // reminders and costs nothing.
        interval: 20000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now();
            if (!root.remindersEnabled || !root.loaded)
                return;

            let changed = false;
            const list = (root.tasks || []).slice();
            for (let i = 0; i < list.length; i++) {
                const t = list[i];
                if (t.done || !t.due || t.due === 0)
                    continue;
                const fired = t.notified || [];
                const left = t.due - root.now;

                if (left <= 0 && fired.indexOf("due") === -1) {
                    root.notify(t, "due");
                    list[i] = Object.assign({}, t, { notified: fired.concat(["soon", "due"]) });
                    changed = true;
                } else if (left > 0 && left <= 10 * 60000 && fired.indexOf("soon") === -1) {
                    root.notify(t, "soon");
                    list[i] = Object.assign({}, t, { notified: fired.concat(["soon"]) });
                    changed = true;
                }
            }
            if (changed)
                root.commit(list, true);
        }
    }

    // ---- persistence -------------------------------------------------------
    function commit(list: var, quiet: bool): void {
        root.tasks = list;
        root.revision += 1;
        root.save();
    }

    property bool writing: false

    function save(): void {
        root.writing = true;
        tasksFile.setText(JSON.stringify({
            version: 1,
            remindersEnabled: root.remindersEnabled,
            tasks: root.tasks,
            goalTitle: root.goalTitle,
            goalItems: root.goalItems
        }, null, 2));
        writeSettle.restart();
    }

    Timer {
        // setText comes back through onTextChanged; without this the reload
        // would overwrite the list we just wrote with the same data and reset
        // every binding mid-interaction.
        id: writeSettle
        interval: 250
        onTriggered: root.writing = false
    }

    function load(): void {
        const raw = tasksFile.text();
        if (!raw || raw.length === 0) {
            root.loaded = true;
            return;
        }
        try {
            const data = JSON.parse(raw);
            const list = Array.isArray(data) ? data : (data.tasks || []);
            root.tasks = list.map(t => ({
                id: String(t.id || ("t" + Math.random())),
                title: String(t.title || ""),
                done: t.done === true,
                due: Number(t.due || 0),
                priority: String(t.priority || "normal"),
                notes: String(t.notes || ""),
                created: Number(t.created || Date.now()),
                completed: Number(t.completed || 0),
                notified: Array.isArray(t.notified) ? t.notified : []
            }));
            if (data && data.remindersEnabled !== undefined)
                root.remindersEnabled = data.remindersEnabled === true;
            if (data && typeof data.goalTitle === "string")
                root.goalTitle = data.goalTitle;
            if (data && Array.isArray(data.goalItems))
                root.goalItems = data.goalItems;
            root.revision += 1;
        } catch (e) {
            console.warn("[TaskService] tasks.json is not readable JSON:", e);
        }
        root.loaded = true;
    }

    FileView {
        id: tasksFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + tasksFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + tasksFile.path + ": " + FileViewError.toString(error));
        }
        path: root.filePath
        watchChanges: true
        preload: true
        onFileChanged: tasksFile.reload()
        onTextChanged: if (!root.writing) root.load()
        Component.onCompleted: root.load()
    }

    function init(): void {
        root.now = Date.now();
    }
}
