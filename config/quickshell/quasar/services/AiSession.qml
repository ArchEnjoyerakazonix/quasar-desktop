pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "."
import "ProcessHelper.js" as ProcessHelper
import "AiAgy.mjs" as Agy
import "AiClaude.mjs" as Claude
import "AiCodex.mjs" as Codex
import "AiAcp.mjs" as Acp

/**
 * AiSession.qml — один живой процесс агента.
 *
 * Владеет процессом и превращает его строки в один набор сигналов, одинаковый
 * для обоих транспортов. Выше этого файла никто не знает ни про JSON-RPC, ни
 * про построчный JSON.
 *
 * Команда приходит извне, из записи режима: это и делает сессию проверяемой
 * подставным скриптом вместо агента.
 */
Item {
    id: root

    property var mode: null
    property string cwd: Quickshell.env("HOME")
    /// Выбранный уровень разрешений. Свойство, а не чтение настроек отсюда:
    /// сессия не знает про настройки и остаётся проверяемой подставным
    /// скриптом вместо агента.
    property string permission: ""
    /// Модель, усилие и потолок трат — свойства по той же причине, что и
    /// уровень разрешений: всё это доводы запуска, а сессия про настройки
    /// ничего не знает и остаётся проверяемой подставным скриптом.
    property string model: ""
    property string effort: ""
    property real budget: 0
    /// Каталоги сверх рабочего, которые агенту позволено трогать.
    property var extraDirs: []

    /// Как поднимать в следующий раз: с чистого листа, продолжая последний
    /// разговор или возвращаясь к названному. Свойством, а не доводом
    /// функции: подъём бывает отложенным — первый запрос приходит раньше,
    /// чем агент встал, и намерение должно дожить до самого запуска.
    property bool continuing: false
    property string resumeId: ""

    readonly property bool starting: root.m_starting
    readonly property bool running: proc.running
    readonly property bool generating: root.m_generating
    readonly property string conversationId: root.m_conversationId

    signal thought(string text)
    signal response(string text)
    signal permission(string id, string title)
    signal toolFailed(string tool, string message)
    /// Агент хотел применить инструмент, и ему не разрешили. Отдельно от
    /// ошибки инструмента: это не поломка, а настройка, и чинится она не
    /// повтором, а уровнем разрешений.
    signal permissionDenied(string tool, string message)
    signal done(string status)
    signal failed(string error)
    /// Агент объявил, что понимает. Отдельным сигналом, а не свойством: у
    /// каждого диалекта список приезжает своим событием, и кто именно его
    /// принёс, выше уже неважно.
    signal commandsFound(var commands)

    property bool m_starting: false
    property bool m_generating: false
    property string m_conversationId: ""
    property string m_sessionId: ""
    property string m_pending: ""
    property int m_rpcId: 0
    // Какой запрос каким номером ушёл. Без этого ответ на инициализацию и
    // ответ о завершении хода неотличимы: оба приходят с id и без sessionId,
    // и мы заводили новую сессию после каждого ответа агента.
    property int m_initId: -1
    property int m_promptId: -1

    Process {
        id: proc
        stdinEnabled: true

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => root.handleLine(String(line))
        }

        stderr: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const t = String(line).trim();
                if (t.length > 0)
                    console.log("[AiSession:" + (root.mode ? root.mode.id : "?") + ":stderr]", t);
            }
        }

        onExited: (code) => {
            root.m_starting = false;
            root.m_generating = false;
            root.m_sessionId = "";
            // 15 — это наш собственный SIGTERM при закрытии, он не ошибка.
            if (code !== 0 && code !== 15 && !root.m_restartWanted)
                root.failed("агент завершился с кодом " + code);

            if (root.m_restartWanted) {
                root.m_restartWanted = false;
                root.start();
            }
        }
    }

    function start(): void {
        if (proc.running || !root.mode || root.oneShot)
            return;
        root.m_starting = true;
        const bin = AiModes.pathFor(root.mode.id);
        if (bin.length === 0) {
            // Молча не запускаться — худшее поведение: панель выглядит
            // зависшей. Говорим прямо, чего не хватает.
            root.m_starting = false;
            root.failed("не найден " + root.mode.command + " — режим недоступен");
            return;
        }

        proc.workingDirectory = root.cwd;
        // Через обёртчик: иначе агент переживёт шелл сиротой. Тот же приём,
        // что у HermesService.
        root.m_launchedArgs = AiModes.argsFor(root.mode.id, root.launchOptions());
        proc.command = [ProcessHelper.WRAPPER_PATH, bin].concat(root.m_launchedArgs);
        proc.running = true;
        // Намерение одноразовое: подняли — дальше это просто текущий разговор,
        // и следующий перезапуск (например, смена уровня разрешений) не должен
        // снова тянуть чужую историю.
        root.continuing = false;
        root.resumeId = "";

        if (root.mode.transport === "acp") {
            root.m_initId = ++root.m_rpcId;
            root.sendRaw(Acp.acpRequest(root.m_initId, "initialize", {
                protocolVersion: 1,
                clientCapabilities: { fs: { read: true, write: true } },
                clientInfo: { name: "quickshell-quasar", version: "1.0.0" }
            }));
        }
    }

    function send(text: string): void {
        if (!root.mode || text.length === 0)
            return;

        // Одноразовый агент не держит соединения: запрос уходит доводом
        // командной строки, процесс живёт ровно один ход. Греть его заранее
        // бессмысленно — он всё равно поднимется заново.
        if (root.oneShot) {
            proc.running = false;
            root.m_generating = true;
            root.m_starting = true;
            const bin = AiModes.pathFor(root.mode.id);
            if (bin.length === 0) {
                root.m_starting = false;
                root.m_generating = false;
                root.failed("не найден " + root.mode.command + " — режим недоступен");
                return;
            }
            proc.workingDirectory = root.cwd;
            proc.command = [ProcessHelper.WRAPPER_PATH, bin]
                .concat(AiModes.argsFor(root.mode.id, root.launchOptions()))
                .concat([text]);
            proc.running = true;
            return;
        }

        if (!proc.running) {
            // Первый запрос приходит раньше, чем агент поднялся: замерено, что
            // подъём занимает секунды. Держим его и отправляем, когда готов.
            root.m_pending = text;
            root.start();
            return;
        }
        root.m_generating = true;
        if (root.mode.transport === "acp") {
            root.m_promptId = ++root.m_rpcId;
            root.sendRaw(Acp.acpRequest(root.m_promptId, "session/prompt", {
                sessionId: root.m_sessionId,
                prompt: [{ type: "text", text: text }]
            }));
        } else {
            root.sendRaw(root.encodeByDialect(text));
        }
    }

    function cancel(): void {
        if (!proc.running)
            return;
        root.m_generating = false;
        if (root.mode && root.mode.transport === "acp")
            root.sendRaw(Acp.acpRequest(++root.m_rpcId, "session/cancel", {
                sessionId: root.m_sessionId
            }));
    }

    function launchOptions(): var {
        return {
            permission: root.permission,
            model: root.model,
            effort: root.effort,
            budget: root.budget,
            extraDirs: root.extraDirs,
            continuing: root.continuing,
            resumeId: root.resumeId
        };
    }

    function stop(): void {
        root.m_restartWanted = false;
        proc.running = false;
    }

    /// Поднять заново с новыми доводами или в другом каталоге.
    ///
    /// Не stop() + start(): остановка только просит процесс закрыться, и
    /// start() следом видит его ещё живым и молча выходит — агент остаётся
    /// работать со старыми доводами. Поймано на смене рабочего каталога:
    /// процесс продолжал сидеть в прежнем месте. Поэтому ждём выхода.
    function restart(): void {
        if (!proc.running) {
            root.start();
            return;
        }
        root.m_restartWanted = true;
        proc.running = false;
    }

    property bool m_restartWanted: false
    /// Доводы, с которыми агент реально поднят. Не для красоты: настройки
    /// меняют не только в панели, но и в окне настроек, а там про перезапуск
    /// никто не знает. Пока этого не было, процесс продолжал работать со
    /// старым уровнем разрешений, а панель показывала новый — и человек
    /// получал отказ там, где ему уже всё разрешили.
    property var m_launchedArgs: []

    /// Поднять заново, если доводы разошлись с теми, что сейчас выбраны.
    /// Сравниваем сами доводы, а не свойства: так лишний перезапуск не
    /// случится от правки, которая на командную строку не влияет.
    function applyOptionsIfChanged(): void {
        if (!proc.running || !root.mode)
            return;
        const want = AiModes.argsFor(root.mode.id, root.launchOptions());
        if (JSON.stringify(want) === JSON.stringify(root.m_launchedArgs))
            return;
        root.restart();
    }

    onPermissionChanged: root.applyOptionsIfChanged()
    onModelChanged: root.applyOptionsIfChanged()
    onEffortChanged: root.applyOptionsIfChanged()
    onBudgetChanged: root.applyOptionsIfChanged()
    onExtraDirsChanged: root.applyOptionsIfChanged()

    function sendRaw(s: string): void {
        proc.write(s);
    }

    function flushPending(): void {
        if (root.m_pending.length === 0)
            return;
        const text = root.m_pending;
        root.m_pending = "";
        root.send(text);
    }

    /// Ход кодируется тоже по диалекту, а не одинаково для всех.
    ///
    /// Одна форма на всех была ошибкой: claude на чужой форме не отвечает и
    /// не ругается — молчит, и панель навсегда застревает на «поднимаю
    /// агента». Проверено подачей обеих форм живому claude: на форме agy не
    /// пришло ни одной строки, на своей — init, ответ и результат.
    function encodeByDialect(text: string): string {
        const d = root.mode ? String(root.mode.dialect || "") : "";
        if (d === "claude") return Claude.claudeUserMessage(text);
        return Agy.agyUserMessage(text);
    }

    /// Каждый агент говорит своим диалектом построчного JSON. Разбор выбирается
    /// по записи режима, а не угадывается: форматы у agy, claude и codex
    /// разные, и все три сняты с живых агентов.
    function parseByDialect(line: string): var {
        const d = root.mode ? String(root.mode.dialect || "") : "";
        if (d === "acp")    return Acp.parseAcpMessage(line);
        if (d === "claude") return Claude.parseClaudeLine(line);
        if (d === "codex")  return Codex.parseCodexLine(line);
        return Agy.parseAgyLine(line);
    }

    /// Boolean(), а не просто root.mode: при пустом режиме выражение вернуло бы
    /// null, а свойство объявлено булевым — и создание сессии падало молча.
    readonly property bool oneShot: Boolean(root.mode)
        && String(root.mode.lifecycle || "") === "oneShot"

    function handleLine(line: string): void {
        const ev = root.parseByDialect(line);

        // Список команд едет то отдельным событием (hermes), то прицепом к
        // init (claude). Смотрим на поле, а не на вид события: так новый
        // диалект подключается одной строкой в своём разборе.
        if (Array.isArray(ev.commands) && ev.commands.length > 0)
            root.commandsFound(ev.commands);

        switch (ev.kind) {
        case "init":
            root.m_conversationId = ev.conversationId;
            root.m_starting = false;
            root.flushPending();
            break;
        case "reply":
            if (ev.id === root.m_initId) {
                // Подтверждение инициализации: заводим сессию.
                // mcpServers обязателен: без него агент отвечает «Invalid params»
                // и сессия не заводится вовсе. Проверено прямым запросом.
                root.sendRaw(Acp.acpRequest(++root.m_rpcId, "session/new", {
                    cwd: root.cwd,
                    mcpServers: []
                }));
            } else if (ev.id === root.m_promptId) {
                // Завершение хода. У ACP отдельного события «готово» нет —
                // им и служит ответ на сам запрос.
                root.m_generating = false;
                root.done("SUCCESS");
            }
            break;
        case "session":
            root.m_sessionId = ev.sessionId;
            root.m_starting = false;
            root.flushPending();
            break;
        case "thought":
            root.thought(ev.text);
            break;
        case "response":
            root.response(ev.text);
            break;
        case "permission":
            root.permission(ev.id, ev.title);
            break;
        case "denied":
            root.permissionDenied(ev.tool, ev.message);
            break;
        case "toolError":
            root.toolFailed(ev.tool, ev.message);
            break;
        case "done":
            root.m_generating = false;
            root.done(ev.status);
            break;
        case "failed":
            root.m_generating = false;
            root.failed(ev.error);
            break;
        case "commands":
            // Уже отдан наверх до разбора вида: здесь делать нечего.
            break;
        case "invalid":
            // Записать и жить дальше: агент мог напечатать своё в stdout.
            console.log("[AiSession] неразобранная строка:", ev.raw);
            break;
        }
    }
}
