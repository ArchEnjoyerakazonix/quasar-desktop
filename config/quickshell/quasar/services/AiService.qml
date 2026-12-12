pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import "."

/**
 * AiService.qml — единственное, что видит интерфейс.
 *
 * Держит по живому процессу на каждый режим и переписку по каждому из них.
 * Смена режима для QML — смена одного свойства, а не смена компонента.
 *
 * Почему процесс на режим, а не один общий. Замерено на живом agy: подъём
 * 3.3 секунды, первый ход 27 секунд, все следующие — по 4. Двадцать семь
 * секунд это разовый прогрев, и убивать процесс при переключении значило бы
 * платить его заново каждый раз, когда возвращаешься к собеседнику, с которым
 * говорил минуту назад.
 *
 * Своего хранилища истории здесь нет намеренно. История есть у агентов, и
 * второй её экземпляр разошёлся бы с первым на первом же сбое.
 */
Singleton {
    id: root

    readonly property string modeId: root.m_modeId
    readonly property var mode: AiModes.byId(root.m_modeId)
    readonly property var messages: root.m_byMode[root.m_modeId] || []
    readonly property bool starting: root.active ? root.active.starting : false
    readonly property bool generating: root.active ? root.active.generating : false
    readonly property string lastError: root.m_lastError
    readonly property var pendingPermission: root.m_permission
    readonly property bool broken: root.m_broken

    property string m_modeId: "hermes"
    /// id режима -> его переписка. Переключение больше не стирает разговор.
    property var m_byMode: ({})
    /// Режим, чей следующий готовый ответ надо произнести вслух. Пусто —
    /// значит спрашивали с клавиатуры и озвучивать нечего. Компаньон умел
    /// только отправить текст в панель; ответ оставался на экране, и голосом
    /// разговор обрывался на полуслове.
    property string m_speakFor: ""
    property string m_lastError: ""
    property var m_permission: null
    property bool m_broken: false
    property var m_streaming: ({})
    property var m_thinking: ({})

    readonly property var active: root.sessionFor(root.m_modeId)

    function sessionFor(id: string): var {
        for (let i = 0; i < pool.count; i++) {
            const s = pool.objectAt(i);
            if (s && s.mode && s.mode.id === id)
                return s;
        }
        return null;
    }

    Instantiator {
        id: pool
        model: AiModes.all

        delegate: AiSession {
            id: sess
            required property var modelData
            mode: sess.modelData

            onResponse: (text) => root.onChunk(sess.modelData.id, text)
            onThought: (text) => root.onThinking(sess.modelData.id, text)
            onPermission: (id, title) => root.m_permission = ({ id: id, title: title })
            onToolFailed: (tool, message) => root.push(sess.modelData.id, "error", tool + ": " + message)
            permission: root.permissionFor(sess.modelData.id)
            model: String(root.m_models[sess.modelData.id] || "")
            effort: String(root.m_efforts[sess.modelData.id] || "")
            budget: root.maxBudgetUsd
            extraDirs: root.extraDirs
            // Только если выбран: пустой каталог не должен молча означать
            // домашний — он означает, что спрашивать ещё не закончили.
            cwd: {
                const chosen = root.cwdFor(sess.modelData.id);
                return chosen.length > 0 ? chosen : Quickshell.env("HOME");
            }

            onDone: () => root.onTurnDone(sess.modelData.id)
            onPermissionDenied: (tool, message) =>
                root.push(sess.modelData.id, "denied", message)
            onCommandsFound: (commands) =>
                AiCommands.merge(sess.modelData.id, commands, "agent")
            onFailed: (err) => {
                if (sess.modelData.id === root.m_modeId)
                    root.m_lastError = err;
                root.push(sess.modelData.id, "error", err);
            }
            onRunningChanged: {
                if (sess.modelData.id === root.m_modeId)
                    root.m_broken = !sess.running && root.messages.length > 0;
            }
        }
    }

    // ---- настройки ---------------------------------------------------------
    //
    // Читаем и пишем тем же способом, что остальной шелл: FileView на чтение,
    // однострочник на python на запись. Своего хранилища не заводим.
    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quasar/settings.json"
        watchChanges: true
        onFileChanged: settingsFile.reload()
        onLoaded: {
            try {
                const data = JSON.parse(settingsFile.text());
                const saved = String((data.ai && data.ai.mode) || "");
                if (AiModes.byId(saved))
                    root.m_modeId = saved;
                const perms = (data.ai && data.ai.permissions) || {};
                if (perms && typeof perms === "object")
                    root.m_permissions = Object.assign({}, perms);
                const folders = (data.ai && data.ai.recentFolders) || [];
                if (Array.isArray(folders))
                    root.m_recentFolders = folders.slice();

                // Остальные настройки читаем через helper: каждая из них
                // отсутствует в файле ровно до того дня, когда её тронут, и
                // «нет ключа» обязано означать «умолчание», а не «пусто».
                const ai = data.ai || {};
                const models = ai.models || {};
                if (models && typeof models === "object")
                    root.m_models = Object.assign({}, models);
                const efforts = ai.efforts || {};
                if (efforts && typeof efforts === "object")
                    root.m_efforts = Object.assign({}, efforts);
                root.maxBudgetUsd = Math.max(0, Number(ai.maxBudgetUsd) || 0);
                const dirs = ai.extraDirs || [];
                if (Array.isArray(dirs))
                    root.extraDirs = dirs.slice();

                // Убранные агенты хранятся списком id: так добавление нового
                // агента не требует трогать чужие настройки.
                const off = ai.disabledAgents || [];
                if (Array.isArray(off)) {
                    const map = ({});
                    for (let i = 0; i < off.length; i++)
                        map[String(off[i])] = true;
                    root.m_disabled = map;
                    // Убрали тот, что сейчас открыт — переходим к первому
                    // оставшемуся, иначе панель показывала бы пустоту.
                    if (map[root.m_modeId] && root.enabledModes.length > 0)
                        root.m_modeId = root.enabledModes[0].id;
                }
                root.openExpanded = root.readBool(ai.openExpanded, root.openExpanded);
                root.showThoughts = root.readBool(ai.showThoughts, root.showThoughts);
                root.warmOnOpen  = root.readBool(ai.warmOnOpen,  root.warmOnOpen);
                root.sendOnEnter = root.readBool(ai.sendOnEnter, root.sendOnEnter);
                root.reuseLastFolder = root.readBool(ai.reuseLastFolder, root.reuseLastFolder);
                if (Number(ai.panelWidth) > 0)
                    root.panelWidth = Math.max(300, Math.min(900, Math.round(Number(ai.panelWidth))));
                if (String(ai.terminal || "").length > 0)
                    root.terminal = String(ai.terminal);
            } catch (e) {
                // Битый файл настроек — не повод падать: остаёмся на умолчании.
            }
        }
    }

    Process { id: saveProc }

    function persistFolders(list: var): void {
        saveProc.command = ["python3", "-c",
            "import json, os, sys; p = os.path.expanduser('~/.config/quasar/settings.json'); "
            + "os.makedirs(os.path.dirname(p), exist_ok=True); "
            + "d = json.load(open(p)) if os.path.exists(p) else {}; "
            + "d.setdefault('ai', {})['recentFolders'] = json.loads(sys.argv[1]); "
            + "open(p, 'w').write(json.dumps(d, indent=4))",
            JSON.stringify(list)];
        saveProc.running = true;
    }

    function persistPermission(id: string, level: string): void {
        saveProc.command = ["python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); "
            + "os.makedirs(os.path.dirname(p), exist_ok=True); "
            + "d = json.load(open(p)) if os.path.exists(p) else {}; "
            + "d.setdefault('ai', {}).setdefault('permissions', {})['" + id + "'] = '" + level + "'; "
            + "open(p, 'w').write(json.dumps(d, indent=4))"];
        saveProc.running = true;
    }

    function persistMode(id: string): void {
        saveProc.command = ["python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); "
            + "os.makedirs(os.path.dirname(p), exist_ok=True); "
            + "d = json.load(open(p)) if os.path.exists(p) else {}; "
            + "d.setdefault('ai', {})['mode'] = '" + id + "'; "
            + "open(p, 'w').write(json.dumps(d, indent=4))"];
        saveProc.running = true;
    }

    // ---- поведение ---------------------------------------------------------

    function setMode(id: string): void {
        if (id === root.m_modeId)
            return;
        // Процесс прошлого режима не убиваем: он прогрет, и возвращение к нему
        // должно стоить четыре секунды, а не двадцать семь.
        root.m_modeId = id;
        root.persistMode(id);
        root.m_lastError = "";
        root.m_broken = false;
        // Новый собеседник греется сразу, а не при следующем открытии панели.
        // Без этого переключение оставляло список его команд пустым до тех
        // пор, пока панель не закроют и не откроют: команды объявляет сам
        // агент, а он ещё не поднят. Поймано на живом переключении.
        if (GlobalService.aiPanelOpen)
            root.warmUp();
    }

    // ---- настройки поведения ------------------------------------------------
    //
    // Умолчания здесь — те же, что в defaults.json приложения настроек.
    // Разойтись им нельзя: человек увидел бы в окне одно, а в панели другое.

    /// Открывать панель сразу во весь экран.
    property bool openExpanded: false
    /// Показывать размышления агента. Их бывают сотни кусков, и кому-то они
    /// мешают читать ответ.
    property bool showThoughts: true
    /// Поднимать агента при открытии панели, а не при первом запросе. Подъём
    /// занимает секунды, и обычно их лучше потратить, пока человек печатает.
    property bool warmOnOpen: true
    /// Enter отправляет. Выключено — отправляет Ctrl+Enter, а Enter переносит
    /// строку: так удобнее тем, кто пишет запросы в несколько абзацев.
    property bool sendOnEnter: true
    /// Брать для новой переписки последний каталог вместо того, чтобы
    /// спрашивать заново.
    property bool reuseLastFolder: false
    /// Ширина свёрнутой панели.
    property int panelWidth: 392
    /// Чем открывать терминал для установки, входа и «открыть в терминале».
    /// Настройка, а не kitty в коде: эти настройки уезжают на чужие машины.
    property string terminal: "kitty"

    function readBool(value: var, fallback: bool): bool {
        return (value === undefined || value === null) ? fallback : Boolean(value);
    }

    /// id режима -> рабочий каталог его текущей переписки. Пусто значит «ещё
    /// не выбран», и это не то же самое, что домашний каталог по умолчанию:
    /// пока не выбран, агента вообще не поднимаем. Каталог задаётся при
    /// запуске процесса и на лету не меняется — значит он принадлежит
    /// переписке, а не настройкам, и спросить о нём надо до первого слова.
    property var m_cwdByMode: ({})

    readonly property string cwd: root.cwdFor(root.m_modeId)
    readonly property bool needsFolder: root.cwd.length === 0

    /// Взять последний каталог, не спрашивая. Зовётся при открытии панели:
    /// спрашивать каждый раз одно и то же — тоже работа, и кому-то она лишняя.
    function reuseFolderIfAsked(): void {
        // Сначала выбрасываем исчезнувшие: иначе подставится как раз тот, в
        // котором агенту не подняться.
        root.pruneMissingFolders();
        if (!root.reuseLastFolder || !root.needsFolder)
            return;
        const last = (root.m_recentFolders || [])[0];
        if (last)
            root.setCwd(root.m_modeId, String(last));
    }

    function cwdFor(id: string): string {
        return String(root.m_cwdByMode[id] || "");
    }

    /// Недавние каталоги — общие на все режимы: человек работает над проектом,
    /// а не над проектом-в-режиме-claude.
    property var m_recentFolders: []
    readonly property var recentFolders: root.m_recentFolders

    function setCwd(id: string, path: string): void {
        const clean = String(path).trim().replace(/\/+$/, "");
        if (clean.length === 0 || root.cwdFor(id) === clean)
            return;

        const next = Object.assign({}, root.m_cwdByMode);
        next[id] = clean;
        root.m_cwdByMode = next;

        // Каталог живёт у процесса, а переписка — в нём. Меняя каталог, мы
        // начинаем другой разговор, и делать вид, что старый продолжается,
        // было бы враньём: агент его уже не помнит.
        root.commit(id, []);
        root.setStream(id, "");
        root.setThink(id, "");
        root.m_lastError = "";
        root.m_broken = false;

        const s = root.sessionFor(id);
        if (s) {
            s.cwd = clean;
            if (s.running || GlobalService.aiPanelOpen)
                s.restart();
        }

        root.rememberFolder(clean);
    }

    // ---- разговоры ----------------------------------------------------------

    readonly property bool canContinue: AiModes.canContinue(root.m_modeId)
    readonly property bool canResume: AiModes.canResume(root.m_modeId)

    /// Начать с чистого листа. Переписку стираем и агента поднимаем заново:
    /// историю помнит он, а не мы, и оставить её на экране значило бы
    /// показывать разговор, которого для агента больше нет.
    function newConversation(): void {
        const id = root.m_modeId;
        root.commit(id, []);
        root.setStream(id, "");
        root.setThink(id, "");
        root.m_lastError = "";
        root.m_broken = false;
        const s = root.sessionFor(id);
        if (!s)
            return;
        s.continuing = false;
        s.resumeId = "";
        if (s.running)
            s.restart();
    }

    /// Продолжить последний разговор в этом каталоге. Своих сообщений у нас
    /// нет — они у агента, и на экране они не появятся: показывать чужую
    /// историю, которой мы не видели, нечем.
    function continueLast(): void {
        const s = root.sessionFor(root.m_modeId);
        if (!s || !root.canContinue)
            return;
        root.newConversation();
        s.continuing = true;
        s.resumeId = "";
        if (s.running)
            s.restart();
        else
            root.warmUp();
    }

    /// Открыть каталог и сразу сказать, каким разговором в нём заняться:
    /// how — "continue", "resume" или пусто для чистого листа.
    ///
    /// Порознь это два перезапуска подряд: setCwd поднимает агента на новом
    /// месте, а continueLast тут же роняет его и поднимает снова. Намерение
    /// выставляется до переезда, и перезапуск остаётся один.
    function openFolder(path: string, how: string, sessionId: string): void {
        const id = root.m_modeId;
        const s = root.sessionFor(id);
        if (s) {
            s.continuing = (how === "continue") && root.canContinue;
            s.resumeId = (how === "resume" && root.canResume)
                ? String(sessionId) : "";
        }
        root.setCwd(id, path);
    }

    function resumeSession(sessionId: string): void {
        const s = root.sessionFor(root.m_modeId);
        if (!s || !root.canResume || String(sessionId).length === 0)
            return;
        root.newConversation();
        s.continuing = false;
        s.resumeId = String(sessionId);
        if (s.running)
            s.restart();
        else
            root.warmUp();
    }

    /// Вернуться к выбору каталога, не трогая переписку: человек мог нажать,
    /// чтобы посмотреть, где он работает, и передумать.
    function clearCwd(id: string): void {
        const next = Object.assign({}, root.m_cwdByMode);
        delete next[id];
        root.m_cwdByMode = next;
    }

    /// Выбросить из недавних то, чего больше нет на диске.
    ///
    /// Каталог могли удалить, переименовать или просто вписать с опечаткой —
    /// и он оставался первым в списке, а значит тем, который панель берёт
    /// сама при открытии. Агент поднимался в несуществующем месте и висел на
    /// «starting…» без единого слова о том, что не так. Поймано на живом
    /// `/home/projects`, вписанном вместо `/home/example/Projects`.
    function pruneMissingFolders(): void {
        const list = root.m_recentFolders || [];
        if (list.length === 0)
            return;
        pruneProc.command = ["bash", "-c",
            "for d in \"$@\"; do [ -d \"$d\" ] && printf '%s\\n' \"$d\"; done",
            "prune"].concat(list);
        pruneProc.running = true;
    }

    Process {
        id: pruneProc
        stdout: StdioCollector {
            onStreamFinished: {
                const alive = this.text.split("\n").filter(l => l.length > 0);
                const before = root.m_recentFolders || [];
                if (alive.length === before.length)
                    return;                       // ничего не пропало
                root.m_recentFolders = alive;
                root.persistFolders(alive);
                const gone = before.filter(p => alive.indexOf(p) < 0);
                console.log("[AiService] убраны исчезнувшие каталоги:", gone.join(", "));
            }
        }
    }

    function rememberFolder(path: string): void {
        const list = (root.m_recentFolders || []).filter(p => p !== path);
        list.unshift(path);
        // Восемь — столько влезает в список, не превращая его в свалку.
        root.m_recentFolders = list.slice(0, 8);
        root.persistFolders(root.m_recentFolders);
    }

    /// id режима -> выбранный уровень разрешений.
    property var m_permissions: ({})
    /// id режима -> модель и усилие. Пусто значит «не наше дело»: у агента
    /// своя модель по умолчанию, и она меняется чаще, чем наш список.
    property var m_models: ({})
    property var m_efforts: ({})
    /// Потолок трат на один разговор, в долларах. Ноль — без потолка.
    property real maxBudgetUsd: 0
    /// Каталоги сверх рабочего, куда агенту позволено лезть. Отдельно от
    /// разрешений намеренно: у claude это разные вещи, и полный доступ не
    /// снимает запрет писать вне рабочего каталога.
    property var extraDirs: []

    /// Какие агенты вообще показывать. Убранный агент не исчезает из кода и
    /// не теряет своих настроек — он просто не занимает место в панели у
    /// того, кто им не пользуется.
    property var m_disabled: ({})

    function modeEnabled(id: string): bool {
        return !root.m_disabled[id];
    }

    readonly property var enabledModes: {
        const out = [];
        for (let i = 0; i < AiModes.all.length; i++) {
            if (root.modeEnabled(AiModes.all[i].id))
                out.push(AiModes.all[i]);
        }
        return out;
    }

    function permissionFor(id: string): string {
        const saved = String(root.m_permissions[id] || "");
        if (saved.length > 0)
            return saved;
        const mode = AiModes.byId(id);
        return mode ? String(mode.permissionDefault || "") : "";
    }

    readonly property string permission: root.permissionFor(root.m_modeId)
    readonly property var permissionLevels: AiModes.permissionsFor(root.m_modeId)

    /// Уровень — флаг запуска, а не свойство хода: на лету он не меняется.
    /// Поэтому агента поднимаем заново, и говорим об этом вслух, а не молча
    /// теряем прогретый процесс.
    function setPermission(id: string, level: string): void {
        if (root.permissionFor(id) === level)
            return;
        const next = Object.assign({}, root.m_permissions);
        next[id] = level;
        root.m_permissions = next;
        root.persistPermission(id, level);

        const s = root.sessionFor(id);
        if (s && s.running)
            s.restart();
    }

    /// Команды режима: то, что агент объявил сам, плюс найденное на диске.
    readonly property var commands: AiCommands.forMode(root.m_modeId)

    function commandsMatching(prefix: string): var {
        return AiCommands.filtered(root.m_modeId, prefix);
    }

    /// Поднять агента заранее. Зовётся при открытии панели: подъём занимает
    /// секунды, и пусть они уйдут, пока человек печатает, а не после.
    function warmUp(): void {
        if (!root.warmOnOpen)
            return;
        // Без каталога греть нечего: агент, поднятый не там, придётся
        // поднимать заново, а первый ход у него стоит секунд.
        if (root.needsFolder)
            return;
        const s = root.active;
        if (s && !s.running)
            s.start();
    }

    function send(text: string): void {
        const t = String(text).trim();
        if (t.length === 0 || !root.active || root.needsFolder)
            return;
        const id = root.m_modeId;
        root.push(id, "user", t);
        root.push(id, "agent", "");
        root.setStream(id, "");
        root.setThink(id, "");
        root.active.send(t);
    }

    /// Спросить агента так, чтобы ответ вернулся голосом. Тот же send, но с
    /// пометкой, кому потом отдать готовую реплику.
    function askAloud(text: string): void {
        const t = String(text).trim();
        if (t.length === 0 || !root.active || root.needsFolder)
            return;
        root.m_speakFor = root.m_modeId;
        root.send(t);
    }

    function cancel(): void {
        if (root.active)
            root.active.cancel();
    }

    /// Переподключение сохраняет переписку: терять её из-за упавшего процесса
    /// незачем, она уже на экране.
    function reconnect(): void {
        root.m_broken = false;
        root.m_lastError = "";
        if (root.active)
            root.active.start();
    }

    /// Разрешение отвечается тем же путём, что и обычный ввод: у обоих
    /// транспортов это просто строка в stdin.
    function answerPermission(allow: bool): void {
        if (!root.m_permission || !root.active)
            return;
        root.active.send(allow ? "allow" : "deny");
        root.m_permission = null;
    }

    /// Установка и вход идут в терминале намеренно: обе требуют согласия, а
    /// вход — ещё и браузера. Молча в фоне такое не делают.
    function installActive(): void {
        if (!root.mode || String(root.mode.install || "").length === 0)
            return;
        root.runInTerminal("Install " + root.mode.title,
                           root.mode.install + "; echo; echo Готово. Закройте окно.; read -r _");
    }

    function signInActive(): void {
        if (!root.mode || String(root.mode.signIn || "").length === 0)
            return;
        root.runInTerminal("Sign in to " + root.mode.title, root.mode.signIn);
    }

    function runInTerminal(title: string, command: string): void {
        Quickshell.execDetached([root.terminal, "--title", title, "-e",
                                 "bash", "-lc", command]);
    }

    function openTerminal(): void {
        if (!root.mode || root.mode.terminalCommand.length === 0)
            return;
        Quickshell.execDetached([root.terminal, "--title", root.mode.title, "-e",
                                 "bash", "-lc", root.mode.terminalCommand]);
    }

    /// Есть ли родное приложение режима на этой машине.
    readonly property bool appAvailable: Boolean(root.mode)
        && AiModes.appAvailable(root.m_modeId)

    function openApp(): void {
        if (!root.mode || root.mode.appCommand.length === 0)
            return;
        // Каталог передаётся так, как его принимает конкретное приложение:
        // hermes ждёт флаг, antigravity — позиционный путь, а claude-desktop
        // не принимает вовсе, и лишний довод стал бы для него запросом.
        let line = root.mode.appCommand;
        if (root.mode.appTakesCwd) {
            const dir = JSON.stringify(root.active ? root.active.cwd : Quickshell.env("HOME"));
            line += " " + (root.mode.appCwdFlag.length > 0
                           ? (root.mode.appCwdFlag + " " + dir)
                           : dir);
        }
        Quickshell.execDetached(["bash", "-lc", line]);
    }

    /// Приложения нет — говорим, где его взять, а не молчим. Ставить за
    /// человека молча нечего: все четыре ставятся из своих мест, и половина
    /// из них требует согласия с условиями.
    function appHint(): string {
        if (!root.mode)
            return "";
        const hint = String(root.mode.appInstallHint || "");
        return hint.length > 0 ? hint
                               : (root.mode.appTitle + " is not installed");
    }

    function installApp(): void {
        if (!root.mode || String(root.mode.appInstall || "").length === 0)
            return;
        root.runInTerminal("Install " + root.mode.appTitle,
                           root.mode.appInstall + "; echo; echo Готово.; read -r _");
    }

    // ---- переписка ---------------------------------------------------------

    function listFor(id: string): var {
        return (root.m_byMode[id] || []).slice();
    }

    function commit(id: string, list: var): void {
        const next = Object.assign({}, root.m_byMode);
        next[id] = list;
        root.m_byMode = next;
    }

    function push(id: string, role: string, text: string): void {
        const list = root.listFor(id);
        list.push({ role: role, text: text });
        root.commit(id, list);
    }

    function setStream(id: string, v: string): void {
        const next = Object.assign({}, root.m_streaming);
        next[id] = v;
        root.m_streaming = next;
    }

    function setThink(id: string, v: string): void {
        const next = Object.assign({}, root.m_thinking);
        next[id] = v;
        root.m_thinking = next;
    }

    function onChunk(id: string, text: string): void {
        root.setStream(id, String(root.m_streaming[id] || "") + text);
        const list = root.listFor(id);
        for (let i = list.length - 1; i >= 0; i--) {
            if (list[i].role === "agent") {
                list[i] = { role: "agent", text: root.m_streaming[id] };
                break;
            }
        }
        root.commit(id, list);
    }

    /// Размышление копится в один пузырь, а не плодит по пузырю на кусок:
    /// у длинного рассуждения кусков сотни. Пустые куски агент присылает
    /// регулярно — их отбрасываем, иначе получаем пустые пузыри.
    function onThinking(id: string, text: string): void {
        if (!root.showThoughts || String(text).trim().length === 0)
            return;
        root.setThink(id, String(root.m_thinking[id] || "") + text);
        const list = root.listFor(id);
        if (list.length > 0 && list[list.length - 1].role === "thought")
            list[list.length - 1] = { role: "thought", text: root.m_thinking[id] };
        else
            list.push({ role: "thought", text: root.m_thinking[id] });
        root.commit(id, list);
    }

    function onTurnDone(id: string): void {
        const spoken = root.m_streaming[id] || "";
        root.setStream(id, "");
        root.setThink(id, "");
        if (id !== root.m_speakFor)
            return;
        // Пометку снимаем в любом случае: пустой ответ не повод ждать его
        // вечно и озвучивать потом чужую реплику.
        root.m_speakFor = "";
        if (spoken.trim().length > 0)
            CompanionService.say(spoken);
    }
}
