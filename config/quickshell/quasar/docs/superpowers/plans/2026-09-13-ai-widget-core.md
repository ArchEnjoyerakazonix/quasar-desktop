# Виджет AI — План 1: ядро и первый разговор

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Кнопка в баре открывает карточку, в которой можно поговорить с hermes и с antigravity, переключаясь между ними, и ответить на запрос разрешения.

**Architecture:** Три слоя с узкими стыками. Разбор потока — чистый JavaScript без Qt, поэтому проверяется node на записанных образцах. `AiSession` владеет процессом и превращает строки в единый набор сигналов. `AiService` — единственное, что видит интерфейс. Режимы описаны данными.

**Tech Stack:** Quickshell (QML), чистый JS для разбора, node 26 для его тестов, pytest-харнесс шелла для контрактов QML, grim + числовая проверка пикселей для вида.

**Spec:** `docs/superpowers/specs/2026-09-13-ai-widget-design.md`

## Global Constraints

- Полный экран — это **переход в родное приложение режима**, а не вторая наша раскладка. Своего списка сессий, вкладок и дерева файлов не пишем.
- Своего хранилища переписок нет. История живёт у агентов.
- Автоодобрения разрешений по умолчанию нет.
- Транспорты принимают команду запуска **извне**. Прибитых путей в коде транспорта быть не должно — иначе их не проверить без агента.
- Строка, которая не разобралась, записывается и пропускается. Сессия от битой строки не падает.
- Панель — собственное окно layer-shell с `WlrKeyboardFocus.OnDemand`, как `tasks/TasksPanel.qml`: полю ввода нужна клавиатура, а бар фокус не запрашивает намеренно.
- `hermes desktop` вызывается только с `--skip-build`: без него он запускает npm install и упаковку.
- Замерено: первый ответ `agy` занял 26 секунд. Состояние «поднимается» показывается отдельно от «думает».
- Новые QML-файлы регистрируются в `qmldir` своего каталога, иначе их не видно.
- Разбор лежит в файлах `.mjs`, а не `.js`, и это не вкус. `.pragma library` —
  директива QML, а не JavaScript: node такой файл не прочтёт, и тесты на нём не
  запустить. ES-модуль понимают оба — проверено запуском `qml6` и `node` на
  одном и том же файле.

## Структура файлов

| Файл | Обязанность |
|---|---|
| `services/AiStreamJson.mjs` | Строка NDJSON → событие. ES-модуль без Qt. |
| `services/AiAcp.mjs` | Строка JSON-RPC → событие. Чистый JS, без Qt. |
| `services/AiModes.qml` | Список режимов данными и вычисление доступности. |
| `services/AiSession.qml` | Один процесс агента: запуск, отправка, разбор, сигналы. |
| `services/AiService.qml` | Синглтон. Активный режим, переписка, то, что видит QML. |
| `bar/AiMenu.qml` | Кнопка в баре. |
| `ai/AiPanel.qml` | Окно layer-shell. |
| `ai/AiConversation.qml` | Поток сообщений и поле ввода. |
| `ai/AiModeChips.qml` | Переключатель режимов. |
| `ai/AiPermissionCard.qml` | Запрос разрешения внутри переписки. |
| `tests/js/*.test.mjs` | Тесты разбора на node. |
| `tests/fixtures/ai/*.ndjson` | Записанные потоки живых агентов. |

---

### Task 1: Разбор потока stream-json

**Files:**
- Create: `tests/fixtures/ai/agy-hello.ndjson`, `services/AiStreamJson.mjs`, `tests/js/ai-stream-json.test.mjs`, `scripts/run-js-tests.sh`

**Interfaces:**
- Consumes: ничего
- Produces: `parseStreamJsonLine(line)` → объект с полем `kind` одного из: `"init"` (+`conversationId`, `cwd`), `"response"` (+`text`), `"done"` (+`status`, `text`), `"permission"` (+`id`, `title`), `"ignored"`, `"invalid"` (+`raw`)

- [ ] **Step 1: Положить записанный образец**

Поток снят с живого `agy` командой
`agy -p "Reply with exactly: ok" --output-format stream-json`.

`tests/fixtures/ai/agy-hello.ndjson`:

```
{"event": "init", "conversation_id": "78751cab-12cd-467e-b2ec-ecfdd2466269", "init": {"cwd": "/home/example", "tools": ["ask_permission", "ask_question"]}}
{"event": "step_update", "step_update": {"conversation_id": "78751cab-12cd-467e-b2ec-ecfdd2466269", "step_index": 0, "state": "DONE", "step_type": "user_input"}}
{"event": "step_update", "step_update": {"conversation_id": "78751cab-12cd-467e-b2ec-ecfdd2466269", "step_index": 1, "state": "DONE", "step_type": "agent_response", "text_delta": "ok\n"}}
{"event": "result", "result": {"conversation_id": "78751cab-12cd-467e-b2ec-ecfdd2466269", "status": "SUCCESS", "response": "ok\n", "num_turns": 1}}
```

- [ ] **Step 2: Написать падающий тест**

`tests/js/ai-stream-json.test.mjs`:

```js
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { parseStreamJsonLine } from "../../services/AiStreamJson.mjs";

const fixture = readFileSync(
    new URL("../fixtures/ai/agy-hello.ndjson", import.meta.url), "utf8");
const lines = fixture.trim().split("\n");

// 1. init отдаёт id разговора: без него нечем возобновлять сессию.
const init = parseStreamJsonLine(lines[0]);
assert.equal(init.kind, "init");
assert.equal(init.conversationId, "78751cab-12cd-467e-b2ec-ecfdd2466269");
assert.equal(init.cwd, "/home/example");

// 2. Эхо пользовательского ввода не показываем — оно уже на экране.
assert.equal(parseStreamJsonLine(lines[1]).kind, "ignored");

// 3. Кусок ответа приходит в text_delta.
const chunk = parseStreamJsonLine(lines[2]);
assert.equal(chunk.kind, "response");
assert.equal(chunk.text, "ok\n");

// 4. result закрывает ход.
const done = parseStreamJsonLine(lines[3]);
assert.equal(done.kind, "done");
assert.equal(done.status, "SUCCESS");
assert.equal(done.text, "ok\n");

// 5. Битая строка не роняет разбор: её видно и можно записать в лог.
const bad = parseStreamJsonLine("{это не json");
assert.equal(bad.kind, "invalid");
assert.equal(bad.raw, "{это не json");

// 6. Пустая строка — не ошибка: агенты разделяют кадры пустыми строками.
assert.equal(parseStreamJsonLine("   ").kind, "ignored");

// 7. Незнакомое событие не ломает ход, а пропускается.
assert.equal(parseStreamJsonLine('{"event":"telemetry"}').kind, "ignored");

console.log("ai-stream-json: 7 проверок пройдено");
```

- [ ] **Step 3: Скрипт запуска тестов на node**

`scripts/run-js-tests.sh`:

```bash
#!/usr/bin/env bash
# Разбор потоков — чистый JS без Qt, поэтому проверяется node напрямую,
# а не через QML. Это на два порядка быстрее и не требует ни агента, ни экрана.
set -u
cd "$(dirname "$0")/.."
rc=0
for t in tests/js/*.test.mjs; do
    [ -e "$t" ] || continue
    if node "$t"; then :; else rc=1; echo "ПРОВАЛ: $t" >&2; fi
done
exit $rc
```

- [ ] **Step 4: Убедиться, что тест падает**

Run: `chmod +x scripts/run-js-tests.sh && ./scripts/run-js-tests.sh`
Expected: FAIL — `Cannot find module .../services/AiStreamJson.mjs`

- [ ] **Step 5: Реализация**

`services/AiStreamJson.mjs`:

```js
// Разбор потока построчного JSON, каким его отдают agy, claude code и codex.
//
// Чистые функции без Qt намеренно: так разбор проверяется node на записанных
// потоках, без запуска агента, без экрана и без ожидания в десятки секунд.
//
// Формат снят с живого agy, а не выведен из документации:
//   {"event":"init","conversation_id":…,"init":{"cwd":…,"tools":[…]}}
//   {"event":"step_update","step_update":{"step_type":"agent_response","text_delta":"ok\n"}}
//   {"event":"result","result":{"status":"SUCCESS","response":"ok\n"}}

export function parseStreamJsonLine(line) {
    const raw = String(line === undefined || line === null ? "" : line).trim();
    if (raw.length === 0)
        return { kind: "ignored" };

    let msg;
    try {
        msg = JSON.parse(raw);
    } catch (e) {
        // Не роняем сессию: агент мог напечатать в stdout что-то своё.
        return { kind: "invalid", raw: raw };
    }
    if (!msg || typeof msg !== "object")
        return { kind: "invalid", raw: raw };

    if (msg.event === "init") {
        const init = msg.init || {};
        return {
            kind: "init",
            conversationId: String(msg.conversation_id || ""),
            cwd: String(init.cwd || "")
        };
    }

    if (msg.event === "step_update") {
        const step = msg.step_update || {};
        const type = String(step.step_type || "");

        // Разрешение приходит шагом. Точная форма снимается с живого агента
        // в задаче 9; здесь распознаётся по имени шага.
        if (type.indexOf("permission") !== -1) {
            return {
                kind: "permission",
                id: String(step.step_index === undefined ? "" : step.step_index),
                title: String(step.text_delta || step.title || "")
            };
        }

        // Эхо своего же ввода показывать незачем — оно уже в переписке.
        if (type === "user_input")
            return { kind: "ignored" };

        const delta = step.text_delta;
        if (typeof delta === "string" && delta.length > 0)
            return { kind: "response", text: delta };

        return { kind: "ignored" };
    }

    if (msg.event === "result") {
        const result = msg.result || {};
        return {
            kind: "done",
            status: String(result.status || ""),
            text: String(result.response || "")
        };
    }

    return { kind: "ignored" };
}
```

- [ ] **Step 6: Тест зелёный**

Run: `./scripts/run-js-tests.sh`
Expected: `ai-stream-json: 7 проверок пройдено`

- [ ] **Step 7: Commit**

```bash
git add services/AiStreamJson.mjs tests/js tests/fixtures/ai scripts/run-js-tests.sh
git commit -m "Turn one line of an agent's stream into one event"
```

---

### Task 2: Разбор ACP

**Files:**
- Create: `services/AiAcp.mjs`, `tests/js/ai-acp.test.mjs`, `tests/fixtures/ai/acp-hello.ndjson`

**Interfaces:**
- Consumes: ничего
- Produces: `parseAcpMessage(line)` → те же `kind`, что у `parseStreamJsonLine`, плюс `"session"` (+`sessionId`) и `"thought"` (+`text`); `acpRequest(id, method, params)` → строка для stdin

- [ ] **Step 1: Образец потока ACP**

Формы вычитаны из работающего `services/HermesService.qml`.

`tests/fixtures/ai/acp-hello.ndjson`:

```
{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1}}
{"jsonrpc":"2.0","id":2,"result":{"sessionId":"s-42"}}
{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"agent_thought_chunk","content":{"text":"думаю"}}}}
{"jsonrpc":"2.0","method":"session/update","params":{"update":{"sessionUpdate":"agent_message_chunk","content":{"text":"ok"}}}}
{"jsonrpc":"2.0","id":3,"error":{"code":-32000,"message":"провал"}}
```

- [ ] **Step 2: Написать падающий тест**

`tests/js/ai-acp.test.mjs`:

```js
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { parseAcpMessage, acpRequest } from "../../services/AiAcp.mjs";

const lines = readFileSync(
    new URL("../fixtures/ai/acp-hello.ndjson", import.meta.url), "utf8")
    .trim().split("\n");

// Ответ без sessionId — это подтверждение инициализации.
assert.equal(parseAcpMessage(lines[0]).kind, "ready");

// Ответ с sessionId заводит сессию.
const sess = parseAcpMessage(lines[1]);
assert.equal(sess.kind, "session");
assert.equal(sess.sessionId, "s-42");

// Размышление и ответ — разные события: интерфейс показывает их по-разному.
assert.equal(parseAcpMessage(lines[2]).kind, "thought");
assert.equal(parseAcpMessage(lines[2]).text, "думаю");
assert.equal(parseAcpMessage(lines[3]).kind, "response");
assert.equal(parseAcpMessage(lines[3]).text, "ok");

// Ошибка RPC доходит с текстом, а не молча.
const err = parseAcpMessage(lines[4]);
assert.equal(err.kind, "failed");
assert.equal(err.error, "провал");

// Битая строка не роняет разбор.
assert.equal(parseAcpMessage("не json").kind, "invalid");

// Запрос для stdin — одна строка с переводом в конце, иначе агент его не увидит.
const req = acpRequest(7, "session/prompt", { sessionId: "s-42" });
assert.ok(req.endsWith("\n"));
const parsed = JSON.parse(req);
assert.equal(parsed.jsonrpc, "2.0");
assert.equal(parsed.id, 7);
assert.equal(parsed.method, "session/prompt");
assert.equal(parsed.params.sessionId, "s-42");

console.log("ai-acp: 9 проверок пройдено");
```

- [ ] **Step 3: Убедиться, что тест падает**

Run: `./scripts/run-js-tests.sh`
Expected: FAIL — `Cannot find module .../services/AiAcp.mjs`

- [ ] **Step 4: Реализация**

`services/AiAcp.mjs`:

```js
// Разбор JSON-RPC 2.0, каким говорит ACP-агент hermes.
//
// Формы взяты из работающего services/HermesService.qml: ответ на инициализацию,
// ответ с sessionId, уведомления session/update с sessionUpdate вида
// agent_message_chunk и agent_thought_chunk, и ответ с error.

/// Текст в ACP приходит то строкой, то объектом, то вложенным объектом.
/// Разворачиваем до строки, а не гадаем на месте вызова.
function extractText(block) {
    if (block === undefined || block === null)
        return "";
    if (typeof block === "string")
        return block;
    if (typeof block === "object") {
        if (block.text !== undefined && block.text !== null)
            return String(block.text);
        if (block.content !== undefined && block.content !== null)
            return extractText(block.content);
    }
    return "";
}

export function parseAcpMessage(line) {
    const raw = String(line === undefined || line === null ? "" : line).trim();
    if (raw.length === 0)
        return { kind: "ignored" };

    let msg;
    try {
        msg = JSON.parse(raw);
    } catch (e) {
        return { kind: "invalid", raw: raw };
    }
    if (!msg || typeof msg !== "object")
        return { kind: "invalid", raw: raw };

    if (msg.id !== undefined && msg.id !== null) {
        if (msg.error)
            return {
                kind: "failed",
                error: String(msg.error.message || "неизвестная ошибка ACP")
            };
        const result = msg.result || {};
        if (result.sessionId)
            return { kind: "session", sessionId: String(result.sessionId) };
        return { kind: "ready" };
    }

    if (msg.method === "session/update" && msg.params) {
        const update = (msg.params.update !== undefined) ? msg.params.update : msg.params;
        if (!update)
            return { kind: "ignored" };

        const type = String(update.sessionUpdate || update.session_update || update.type || "");
        const text = extractText(update.content) || extractText(update.text);

        if (type.indexOf("thought") !== -1)
            return { kind: "thought", text: text };
        if (type.indexOf("message") !== -1 || type === "text")
            return { kind: "response", text: text };
        if (type.indexOf("permission") !== -1)
            return { kind: "permission", id: String(update.id || ""), title: text };
        return { kind: "ignored" };
    }

    return { kind: "ignored" };
}

/// Одна строка с переводом в конце: агент читает stdin построчно, и без
/// перевода запрос просто не будет прочитан.
export function acpRequest(id, method, params) {
    return JSON.stringify({
        jsonrpc: "2.0",
        id: id,
        method: method,
        params: params || {}
    }) + "\n";
}
```

- [ ] **Step 5: Тест зелёный**

Run: `./scripts/run-js-tests.sh`
Expected: обе строки с «проверок пройдено».

- [ ] **Step 6: Commit**

```bash
git add services/AiAcp.mjs tests/js/ai-acp.test.mjs tests/fixtures/ai/acp-hello.ndjson
git commit -m "Read ACP traffic with the same vocabulary as the other transport"
```

---

### Task 3: Режимы, описанные данными

**Files:**
- Create: `services/AiModes.qml`, `tests/js/ai-modes.test.mjs`, `services/AiModeList.mjs`
- Modify: `services/qmldir`

**Interfaces:**
- Consumes: ничего
- Produces: `AiModes.all` — массив записей `{ id, title, icon, transport, command, args, resumeFlag, terminalCommand, appCommand }`; `AiModes.byId(id)`; `AiModes.available(id)`

- [ ] **Step 1: Написать падающий тест**

Список держим в `.js`, чтобы его можно было проверить без Qt.

`tests/js/ai-modes.test.mjs`:

```js
import assert from "node:assert/strict";
import { MODES, byId } from "../../services/AiModeList.mjs";

// Четыре режима, и у каждого есть всё, без чего его не запустить.
assert.equal(MODES.length, 4);
for (const m of MODES) {
    assert.ok(m.id && m.title && m.icon, `неполная запись: ${JSON.stringify(m)}`);
    assert.ok(["acp", "streamJson"].includes(m.transport), `чужой транспорт у ${m.id}`);
    assert.ok(Array.isArray(m.args), `args обязаны быть массивом у ${m.id}`);
    assert.ok(m.command.length > 0, `пустая команда у ${m.id}`);
    assert.equal(typeof m.appCwdFlag, "string", `appCwdFlag обязан быть строкой у ${m.id}`);
}

// hermes говорит по ACP, остальные — построчным JSON.
assert.equal(byId("hermes").transport, "acp");
assert.equal(byId("antigravity").transport, "streamJson");
assert.equal(byId("claude").transport, "streamJson");
assert.equal(byId("codex").transport, "streamJson");

// Переход в десктоп hermes обязан идти со --skip-build: без него команда
// запускает npm install и упаковку, и это минуты вместо секунды.
assert.ok(byId("hermes").appCommand.includes("--skip-build"));

// Каталог у hermes идёт флагом, у antigravity позиционно. Перепутать значит
// собрать команду, которая не запустится.
assert.equal(byId("hermes").appCwdFlag, "--cwd");
assert.equal(byId("antigravity").appCwdFlag, "");

// У claude и codex своего приложения нет — их полный интерфейс это терминал.
assert.equal(byId("claude").appCommand, "");
assert.equal(byId("codex").appCommand, "");

// Неизвестный режим не роняет вызывающего.
assert.equal(byId("нет такого"), null);

console.log("ai-modes: проверки пройдены");
```

- [ ] **Step 2: Убедиться, что падает**

Run: `./scripts/run-js-tests.sh`
Expected: FAIL — модуля нет.

- [ ] **Step 3: Реализация списка**

`services/AiModeList.mjs`:

```js
// Режимы описаны данными, а не ветвлениями. Добавить пятого агента — добавить
// запись; ни AiService, ни интерфейс от этого не меняются.
//
// command и args сняты с живых агентов для hermes и antigravity. Для claude и
// codex выведены из их справки и живьём не проверялись: codex на машине не
// установлен. Точные флаги закрепляются во втором плане.

export const MODES = [
    {
        id: "hermes",
        title: "Hermes",
        icon: "auto_awesome",
        transport: "acp",
        command: "hermes-acp",
        args: [],
        resumeFlag: "",
        terminalCommand: "hermes chat",
        appCommand: "hermes desktop --skip-build",
        // Каталог у разных приложений передаётся по-разному: у hermes флагом,
        // у antigravity позиционно. Дописывать --cwd всем подряд — сломать
        // вторую команду.
        appCwdFlag: "--cwd"
    },
    {
        id: "antigravity",
        title: "Antigravity",
        icon: "rocket_launch",
        transport: "streamJson",
        command: "agy",
        args: ["--input-format", "stream-json", "--output-format", "stream-json"],
        resumeFlag: "--conversation",
        terminalCommand: "agy",
        appCommand: "antigravity",
        appCwdFlag: ""
    },
    {
        id: "claude",
        title: "Claude Code",
        icon: "terminal",
        transport: "streamJson",
        command: "claude",
        args: ["-p", "--input-format", "stream-json", "--output-format", "stream-json"],
        resumeFlag: "--resume",
        terminalCommand: "claude",
        appCommand: "",
        appCwdFlag: ""
    },
    {
        id: "codex",
        title: "Codex",
        icon: "code",
        transport: "streamJson",
        command: "codex",
        args: ["exec", "--json"],
        resumeFlag: "",
        terminalCommand: "codex",
        appCommand: "",
        appCwdFlag: ""
    }
];

export function byId(id) {
    for (var i = 0; i < MODES.length; i++) {
        if (MODES[i].id === id)
            return MODES[i];
    }
    return null;
}
```

- [ ] **Step 4: Синглтон поверх списка**

`services/AiModes.qml`:

```qml
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "AiModeList.mjs" as ModeList

/**
 * AiModes.qml — какие агенты есть и какие из них установлены.
 *
 * Сам список лежит в AiModeList.mjs, чтобы его можно было проверить node без
 * запуска шелла. Здесь только то, что требует системы: поиск команды в PATH.
 */
Singleton {
    id: root

    readonly property var all: ModeList.MODES

    /// id -> установлен ли. Заполняется одной проверкой при запуске.
    property var availability: ({})

    function byId(id: string): var {
        return ModeList.byId(id);
    }

    function available(id: string): bool {
        return root.availability[id] === true;
    }

    /// Недоступный режим показывается погашенным с подсказкой, а не исчезает:
    /// исчезнувший режим выглядит как поломка, погашенный — как «поставь это».
    Process {
        id: probe
        command: ["bash", "-lc", root.probeScript()]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const parts = String(line).trim().split("=");
                if (parts.length !== 2)
                    return;
                const next = Object.assign({}, root.availability);
                next[parts[0]] = (parts[1] === "1");
                root.availability = next;
            }
        }
    }

    function probeScript(): string {
        let out = "";
        for (let i = 0; i < root.all.length; i++) {
            const m = root.all[i];
            out += `command -v ${m.command} >/dev/null 2>&1 && echo ${m.id}=1 || echo ${m.id}=0; `;
        }
        return out;
    }

    Component.onCompleted: probe.running = true
}
```

- [ ] **Step 5: Зарегистрировать в qmldir**

В `services/qmldir` добавить:

```
singleton AiModes 1.0 AiModes.qml
```

- [ ] **Step 6: Тест зелёный**

Run: `./scripts/run-js-tests.sh`
Expected: три строки с «проверок пройдено».

- [ ] **Step 7: Commit**

```bash
git add services/AiModeList.mjs services/AiModes.qml services/qmldir tests/js/ai-modes.test.mjs
git commit -m "Describe the agents as data so a fifth one costs a record"
```

---

### Task 4: Сессия — один процесс агента

**Files:**
- Create: `services/AiSession.qml`
- Modify: `services/qmldir`

**Interfaces:**
- Consumes: `AiModes.byId`, `parseStreamJsonLine`, `parseAcpMessage`, `acpRequest`
- Produces: компонент `AiSession` со свойствами `mode`, `cwd`, `starting`, `running`, `generating`, `conversationId`; функциями `start()`, `send(text)`, `cancel()`, `stop()`; сигналами `thought(string)`, `response(string)`, `permission(string id, string title)`, `done(string status)`, `failed(string error)`

- [ ] **Step 1: Реализация**

`services/AiSession.qml`:

```qml
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "AiStreamJson.mjs" as StreamJson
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

    readonly property bool starting: root.m_starting
    readonly property bool running: proc.running
    readonly property bool generating: root.m_generating
    readonly property string conversationId: root.m_conversationId

    signal thought(string text)
    signal response(string text)
    signal permission(string id, string title)
    signal done(string status)
    signal failed(string error)

    property bool m_starting: false
    property bool m_generating: false
    property string m_conversationId: ""
    property string m_sessionId: ""
    property string m_pending: ""
    property int m_rpcId: 0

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
            if (code !== 0 && code !== 15)
                root.failed("агент завершился с кодом " + code);
        }
    }

    function start(): void {
        if (proc.running || !root.mode)
            return;
        root.m_starting = true;
        proc.workingDirectory = root.cwd;
        proc.command = [root.mode.command].concat(root.mode.args);
        proc.running = true;

        if (root.mode.transport === "acp")
            root.sendRaw(Acp.acpRequest(++root.m_rpcId, "initialize", { protocolVersion: 1 }));
    }

    function send(text: string): void {
        if (!root.mode || text.length === 0)
            return;
        if (!proc.running) {
            // Первый запрос приходит раньше, чем агент поднялся: замерено, что
            // подъём занимает секунды. Держим его и отправляем, когда готов.
            root.m_pending = text;
            root.start();
            return;
        }
        root.m_generating = true;
        if (root.mode.transport === "acp") {
            root.sendRaw(Acp.acpRequest(++root.m_rpcId, "session/prompt", {
                sessionId: root.m_sessionId,
                prompt: [{ type: "text", text: text }]
            }));
        } else {
            // Форма снята с живого agy: {"type":"user"} он отвергает.
            root.sendRaw(JSON.stringify({
                event: "user",
                message: { content: [{ type: "text", text: text }] }
            }) + "\n");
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

    function stop(): void {
        proc.running = false;
    }

    function sendRaw(s: string): void {
        proc.write(s);
    }

    function handleLine(line: string): void {
        const ev = (root.mode && root.mode.transport === "acp")
            ? Acp.parseAcpMessage(line)
            : StreamJson.parseStreamJsonLine(line);

        switch (ev.kind) {
        case "init":
            root.m_conversationId = ev.conversationId;
            root.m_starting = false;
            root.flushPending();
            break;
        case "ready":
            root.sendRaw(Acp.acpRequest(++root.m_rpcId, "session/new", { cwd: root.cwd }));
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
        case "done":
            root.m_generating = false;
            root.done(ev.status);
            break;
        case "failed":
            root.m_generating = false;
            root.failed(ev.error);
            break;
        case "invalid":
            // Записать и жить дальше: агент мог напечатать своё в stdout.
            console.log("[AiSession] неразобранная строка:", ev.raw);
            break;
        }
    }

    function flushPending(): void {
        if (root.m_pending.length === 0)
            return;
        const text = root.m_pending;
        root.m_pending = "";
        root.send(text);
    }
}
```

- [ ] **Step 2: Зарегистрировать**

В `services/qmldir`:

```
AiSession 1.0 AiSession.qml
```

- [ ] **Step 3: Проверить подставным агентом**

Создать `tests/fixtures/ai/fake-agent.sh`:

```bash
#!/usr/bin/env bash
# Подставной агент: выдаёт записанный поток и ждёт строку на stdin.
# Нужен, чтобы проверить жизненный цикл сессии без настоящего агента и
# без ожидания в десятки секунд.
cat "$(dirname "$0")/agy-hello.ndjson"
read -r _ || true
```

Run:
```bash
chmod +x tests/fixtures/ai/fake-agent.sh
./tests/fixtures/ai/fake-agent.sh < /dev/null | head -4
```
Expected: четыре строки образца — значит подставной агент годен для следующей задачи.

- [ ] **Step 4: Commit**

```bash
git add services/AiSession.qml services/qmldir tests/fixtures/ai/fake-agent.sh
git commit -m "Own one agent process and speak one vocabulary out of it"
```

---

### Task 5: AiService — то, что видит интерфейс

**Files:**
- Create: `services/AiService.qml`
- Modify: `services/qmldir`, `services/ShellRoot.qml`

**Interfaces:**
- Consumes: `AiSession`, `AiModes`
- Produces: синглтон `AiService` со свойствами `modeId`, `mode`, `messages`, `starting`, `generating`, `lastError`, `pendingPermission`; функциями `setMode(id)`, `send(text)`, `cancel()`, `answerPermission(allow)`, `openTerminal()`, `openApp()`

- [ ] **Step 1: Реализация**

`services/AiService.qml`:

```qml
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "."

/**
 * AiService.qml — единственное, что видит интерфейс.
 *
 * Держит активный режим и переписку. Смена режима для QML — смена одного
 * свойства, а не смена компонента: иначе каждый новый агент означал бы правку
 * интерфейса.
 *
 * Своего хранилища истории здесь нет намеренно. История есть у агентов, и
 * второй её экземпляр разошёлся бы с первым на первом же сбое.
 */
Singleton {
    id: root

    readonly property string modeId: root.m_modeId
    readonly property var mode: AiModes.byId(root.m_modeId)
    readonly property var messages: root.m_messages
    readonly property bool starting: session.starting
    readonly property bool generating: session.generating
    readonly property string lastError: root.m_lastError
    readonly property var pendingPermission: root.m_permission
    readonly property bool broken: root.m_broken

    // Выбранный режим переживает перезапуск шелла: спрашивать его заново при
    // каждом входе значит терять выбор, который человек уже сделал.
    property string m_modeId: "hermes"

    // Читаем и пишем тем же способом, что остальной шелл: FileView на чтение,
    // однострочник на python на запись. Синглтона SettingsStore в этом шелле
    // нет — это имя из проекта Control Center, и в плане оно было ошибкой.
    // (полный код FileView и persistMode — в services/AiService.qml)
    property var m_messages: []
    property string m_lastError: ""
    property var m_permission: null
    property bool m_broken: false
    property string m_streaming: ""

    AiSession {
        id: session
        mode: root.mode

        onResponse: (text) => {
            root.m_streaming += text;
            root.replaceLastAgentMessage(root.m_streaming);
        }
        onThought: (text) => root.appendMessage("thought", text)
        onPermission: (id, title) => root.m_permission = { id: id, title: title }
        onDone: () => { root.m_streaming = ""; }
        onFailed: (err) => {
            root.m_lastError = err;
            root.appendMessage("error", err);
        }
        onRunningChanged: {
            // Оборвалась ли связь — вопрос отдельный от «была ли ошибка»:
            // агент мог уйти молча, и кнопка возврата нужна и в этом случае.
            root.m_broken = !session.running && root.m_messages.length > 0;
        }
    }

    function setMode(id: string): void {
        if (id === root.m_modeId)
            return;
        session.stop();
        root.m_modeId = id;
        root.persistMode(id);
        root.m_messages = [];
        root.m_streaming = "";
        root.m_lastError = "";
    }

    function send(text: string): void {
        const t = String(text).trim();
        if (t.length === 0)
            return;
        root.appendMessage("user", t);
        root.appendMessage("agent", "");
        root.m_streaming = "";
        session.send(t);
    }

    function cancel(): void {
        session.cancel();
    }

    /// Переподключение сохраняет переписку: терять её из-за упавшего процесса
    /// незачем, она уже на экране.
    function reconnect(): void {
        root.m_broken = false;
        root.m_lastError = "";
        session.start();
    }

    /// Разрешение отвечается тем же путём, что и обычный ввод: у обоих
    /// транспортов это просто строка в stdin.
    function answerPermission(allow: bool): void {
        if (!root.m_permission)
            return;
        session.send(allow ? "allow" : "deny");
        root.m_permission = null;
    }

    function openTerminal(): void {
        if (!root.mode || root.mode.terminalCommand.length === 0)
            return;
        Quickshell.execDetached(["kitty", "--title", root.mode.title, "-e",
                                 "bash", "-lc", root.mode.terminalCommand]);
    }

    function openApp(): void {
        if (!root.mode || root.mode.appCommand.length === 0)
            return;
        // Каталог передаётся так, как его принимает конкретное приложение:
        // hermes ждёт флаг, antigravity — позиционный путь.
        const dir = JSON.stringify(session.cwd);
        const arg = root.mode.appCwdFlag.length > 0
            ? (root.mode.appCwdFlag + " " + dir)
            : dir;
        Quickshell.execDetached(["bash", "-lc", root.mode.appCommand + " " + arg]);
    }

    function appendMessage(role: string, text: string): void {
        const next = root.m_messages.slice();
        next.push({ role: role, text: text });
        root.m_messages = next;
    }

    function replaceLastAgentMessage(text: string): void {
        const next = root.m_messages.slice();
        for (let i = next.length - 1; i >= 0; i--) {
            if (next[i].role === "agent") {
                next[i] = { role: "agent", text: text };
                break;
            }
        }
        root.m_messages = next;
    }
}
```

- [ ] **Step 2: Зарегистрировать и поднять**

В `services/qmldir`:

```
singleton AiService 1.0 AiService.qml
```

В `services/ShellRoot.qml`, рядом с прочими панелями, добавить IPC, чтобы виджет можно было открыть командой и снять снимком:

```qml
    IpcHandler {
        target: "ai"
        enabled: true

        function toggle(): void { GlobalService.aiPanelToggleRequested(); }
        function open(): void { GlobalService.aiPanelOpenRequested(); }
        function close(): void { GlobalService.aiPanelCloseRequested(); }
        function setMode(id: string): void { AiService.setMode(id); }
    }
```

В `services/GlobalService.qml` добавить три сигнала:

```qml
    signal aiPanelToggleRequested()
    signal aiPanelOpenRequested()
    signal aiPanelCloseRequested()
```

- [ ] **Step 3: Проверить, что шелл поднялся**

Run:
```bash
sleep 2 && hyprctl layers -j | grep -c "quickshell:statusbar"
```
Expected: `1`. Ноль означает, что конфиг не перезагрузился — остановиться и прочитать ошибку.

- [ ] **Step 4: Commit**

```bash
git add services/AiService.qml services/qmldir services/ShellRoot.qml services/GlobalService.qml
git commit -m "Give the UI one surface no matter which agent is behind it"
```

---

### Task 6: Кнопка в баре

**Files:**
- Create: `bar/AiMenu.qml`
- Modify: `bar/qmldir`, `bar/QuasarBar.qml:723`, `bar/QuasarBar.qml:2176`

**Interfaces:**
- Consumes: `AiService`, `GlobalService.aiPanelToggleRequested`
- Produces: `AiMenu { screenName }`

- [ ] **Step 1: Реализация**

`bar/AiMenu.qml`:

```qml
pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * AiMenu.qml — вход в разговор с агентом.
 *
 * Как TasksMenu, открывает окно, а не PopupCard: полю ввода нужна клавиатура,
 * а бар её намеренно не запрашивает.
 */
BarTextButton {
    id: root

    required property string screenName

    title: "AI"
    icon: "smart_toy"
    widgetKey: "menu_ai"
    active: GlobalService.aiPanelOpen

    onClicked: {
        MenuBarService.closeAll();
        GlobalService.aiPanelToggleRequested();
    }

    // Пока агент отвечает, точка у иконки: разговор идёт, даже когда панель
    // закрыта, и об этом надо сказать, не открывая её.
    Rectangle {
        visible: AiService.generating || AiService.starting
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 2
        width: 6
        height: 6
        radius: 3
        color: AiService.starting ? AppearanceService.colOnSurfaceVariant
                                  : AppearanceService.colPrimary

        SequentialAnimation on opacity {
            running: parent.visible
            loops: Animation.Infinite
            NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutQuad }
            NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutQuad }
        }
    }
}
```

- [ ] **Step 2: Зарегистрировать и поставить справа от Tasks**

В `bar/qmldir`:

```
AiMenu 1.0 AiMenu.qml
```

В `bar/QuasarBar.qml` сразу после обеих строк с `TasksMenu` (723 и 2176) добавить:

```qml
                                AiMenu        { screenName: barWindow.screenName }
```

Второе место — ветка вертикального бара; пропустить её значит получить кнопку,
которая есть только в горизонтальном, и это заметят не сразу.

- [ ] **Step 3: Добавить свойство открытости**

В `services/GlobalService.qml`:

```qml
    property bool aiPanelOpen: false
```

- [ ] **Step 4: Проверить снимком**

Run:
```bash
sleep 2
grim -g "0,0 1920x32" /tmp/bar.png
```
Затем посмотреть на снимок: справа от `Tasks` должна появиться кнопка `AI`.
Бар может быть на автоскрытии — тогда навести на верхний край и снять снова.

- [ ] **Step 5: Commit**

```bash
git add bar/AiMenu.qml bar/qmldir bar/QuasarBar.qml services/GlobalService.qml
git commit -m "Put the agent one click from the bar"
```

---

### Task 7: Панель и первый разговор

**Files:**
- Create: `ai/AiPanel.qml`, `ai/AiConversation.qml`, `ai/qmldir`
- Modify: `services/ShellRoot.qml`

**Interfaces:**
- Consumes: `AiService`
- Produces: окно панели, слой `quickshell:ai`

- [ ] **Step 1: `ai/AiConversation.qml`**

```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/// Переписка и поле ввода. Общий кусок: карточка — это рамка вокруг него.
ColumnLayout {
    id: root

    spacing: 8

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 6
        model: AiService.messages
        onCountChanged: list.positionViewAtEnd()

        delegate: Rectangle {
            required property var modelData
            width: list.width
            implicitHeight: body.implicitHeight + 14
            radius: 8
            color: modelData.role === "user"
                ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                : (modelData.role === "error"
                    ? Qt.alpha(AppearanceService.colError, 0.18)
                    : Qt.alpha(AppearanceService.colOnSurface, 0.06))

            Text {
                id: body
                anchors.fill: parent
                anchors.margins: 7
                text: modelData.text
                wrapMode: Text.Wrap
                color: AppearanceService.colOnSurface
                font.family: AppearanceService.fontFamily
                font.pixelSize: 13
                // Размышление тише ответа: это подсобный текст, а не результат.
                opacity: modelData.role === "thought" ? 0.6 : 1.0
            }
        }
    }

    // Связь оборвалась: переписка остаётся, возврат одной кнопкой.
    Rectangle {
        visible: AiService.broken
        Layout.fillWidth: true
        implicitHeight: 30
        radius: 8
        color: Qt.alpha(AppearanceService.colError, 0.14)

        Text {
            anchors.centerIn: parent
            text: "агент отключился — нажмите, чтобы продолжить"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 12
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: AiService.reconnect()
        }
    }

    // Подъём агента показывается отдельно от «думает»: замерено, что первый
    // ответ может идти десятки секунд, и молчащая панель выглядит зависшей.
    Text {
        visible: AiService.starting
        Layout.fillWidth: true
        text: "поднимаю " + (AiService.mode ? AiService.mode.title : "агента") + "…"
        color: AppearanceService.colOnSurfaceVariant
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: input.implicitHeight + 16
        radius: 10
        color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

        TextArea {
            id: input
            anchors.fill: parent
            anchors.margins: 8
            wrapMode: TextArea.Wrap
            placeholderText: "Спросить…"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 13
            background: null

            Keys.onPressed: (event) => {
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        && !(event.modifiers & Qt.ShiftModifier)) {
                    AiService.send(input.text);
                    input.text = "";
                    event.accepted = true;
                }
            }
        }
    }
}
```

Добавить в начало файла `import QtQuick.Controls.Basic` — `TextArea` живёт там.

- [ ] **Step 2: `ai/AiPanel.qml`**

```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"

/**
 * AiPanel.qml — окно разговора.
 *
 * Своим окном layer-shell, а не PopupCard, по той же причине, что панель
 * задач: полю ввода нужна клавиатура, а бар её не запрашивает.
 */
Scope {
    id: root

    readonly property bool isOpen: GlobalService.aiPanelOpen
    readonly property int barFace: Math.max(24, AppearanceService.barCustomHeight)

    Connections {
        target: GlobalService
        function onAiPanelToggleRequested() { GlobalService.aiPanelOpen = !GlobalService.aiPanelOpen; }
        function onAiPanelOpenRequested() { GlobalService.aiPanelOpen = true; }
        function onAiPanelCloseRequested() { GlobalService.aiPanelOpen = false; }
    }

    PanelWindow {
        id: win
        visible: AppearanceService.ready && root.isOpen
        color: "transparent"

        WlrLayershell.namespace: "quickshell:ai"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand
                                                 : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region { item: card }

        MouseArea {
            anchors.fill: parent
            onClicked: GlobalService.aiPanelOpen = false
        }

        Rectangle {
            id: card
            width: 460
            height: Math.min(parent.height - root.barFace - 28, 640)
            x: parent.width - width - 14
            y: root.barFace + 8
            radius: 14
            color: Qt.alpha(AppearanceService.colSurfaceContainer, 0.97)
            border.width: 1
            border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.8)

            opacity: root.isOpen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            MouseArea { anchors.fill: parent }

            AiConversation {
                anchors.fill: parent
                anchors.margins: 12
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.isOpen
        onActivated: GlobalService.aiPanelOpen = false
    }
}
```

- [ ] **Step 3: `ai/qmldir`**

```
module ai
AiPanel 1.0 AiPanel.qml
AiConversation 1.0 AiConversation.qml
```

- [ ] **Step 4: Поднять панель в ShellRoot**

В `services/ShellRoot.qml`, рядом с `TasksModule.TasksPanel {}`:

```qml
    AiModule.AiPanel {}
```

и импорт наверху файла:

```qml
import "../ai" as AiModule
```

- [ ] **Step 5: Проверить фактом**

Run:
```bash
sleep 2
qs -c quasar ipc call ai open
for i in $(seq 1 30); do hyprctl layers -j | grep -q "quickshell:ai" && break; sleep 0.1; done
hyprctl layers -j | grep -c "quickshell:ai"
grim -g "1440,30 480x660" /tmp/ai.png
qs -c quasar ipc call ai close
```
Expected: `1`, и на снимке карточка с полем ввода.
Если слоя нет — **остановиться и доложить**: панель не поднимается, дальше идти незачем.

- [ ] **Step 6: Разговор с живым hermes**

Run: открыть панель, набрать «скажи ok» и нажать Enter.
Expected: сначала «поднимаю Hermes…», затем ответ. Замерено, что подъём занимает секунды — это не зависание.

- [ ] **Step 7: Commit**

```bash
git add ai/ services/ShellRoot.qml
git commit -m "Hold a conversation in a card hung from the bar"
```

---

### Task 8: Переключение режимов

**Files:**
- Create: `ai/AiModeChips.qml`
- Modify: `ai/AiPanel.qml`, `ai/qmldir`

**Interfaces:**
- Consumes: `AiModes.all`, `AiModes.available`, `AiService.setMode`
- Produces: `AiModeChips { }`

- [ ] **Step 1: Реализация**

`ai/AiModeChips.qml`:

```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/// Ряд чипов с агентами. Недоступные погашены, а не спрятаны: исчезнувший
/// режим читается как поломка, погашенный — как «поставь это».
RowLayout {
    id: root
    spacing: 6

    Repeater {
        model: AiModes.all

        delegate: Rectangle {
            required property var modelData
            readonly property bool isCurrent: modelData.id === AiService.modeId
            readonly property bool isAvailable: AiModes.available(modelData.id)

            implicitWidth: label.implicitWidth + 18
            implicitHeight: 26
            radius: 13
            color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                             : Qt.alpha(AppearanceService.colOnSurface, 0.08)
            opacity: isAvailable ? 1.0 : 0.4

            Text {
                id: label
                anchors.centerIn: parent
                text: modelData.title
                color: AppearanceService.colOnSurface
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: parent.isAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (parent.isAvailable)
                        AiService.setMode(parent.modelData.id);
                }
            }
        }
    }

    Item { Layout.fillWidth: true }

    // Переход в родное приложение режима. Кнопки нет, когда переходить некуда.
    Rectangle {
        visible: AiService.mode && AiService.mode.appCommand.length > 0
        implicitWidth: 26
        implicitHeight: 26
        radius: 6
        color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

        Text {
            anchors.centerIn: parent
            text: "⤢"
            color: AppearanceService.colOnSurface
            font.pixelSize: 14
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: AiService.openApp()
        }
    }
}
```

- [ ] **Step 2: Вставить в панель**

В `ai/AiPanel.qml` заменить содержимое карточки на колонку:

```qml
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                AiModeChips { Layout.fillWidth: true }

                AiConversation {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }
```

и добавить `AiModeChips 1.0 AiModeChips.qml` в `ai/qmldir`.

- [ ] **Step 3: Проверить фактом**

Run:
```bash
sleep 2
qs -c quasar ipc call ai setMode antigravity
qs -c quasar ipc call ai open
sleep 1
grim -g "1440,30 480x660" /tmp/ai-modes.png
qs -c quasar ipc call ai close
```
Expected: на снимке чип `Antigravity` выделен; `Claude Code` и `Codex` погашены, если не установлены.

- [ ] **Step 4: Разговор с antigravity**

Run: выбрать чип Antigravity, спросить «скажи ok».
Expected: ответ приходит. Первый ответ может идти около полуминуты — это подъём агента, и панель обязана сказать об этом словами.

- [ ] **Step 5: Commit**

```bash
git add ai/AiModeChips.qml ai/AiPanel.qml ai/qmldir
git commit -m "Switch agents without the panel knowing which one it talks to"
```

---

### Task 9: Разрешения

**Files:**
- Create: `ai/AiPermissionCard.qml`, `tests/fixtures/ai/agy-permission.ndjson`
- Modify: `ai/AiConversation.qml`, `ai/qmldir`, `services/AiStreamJson.mjs`, `tests/js/ai-stream-json.test.mjs`

**Interfaces:**
- Consumes: `AiService.pendingPermission`, `AiService.answerPermission`
- Produces: `AiPermissionCard { }`

- [ ] **Step 1: Снять настоящий запрос разрешения**

Точная форма события не записана — в задаче 1 разбор узнаёт его по имени шага,
и это догадка, которую надо заменить фактом.

Run:
```bash
cd /tmp && mkdir -p ai-probe && cd ai-probe
agy -p "Create a file named probe.txt with the text hi" \
    --output-format stream-json > /tmp/agy-perm.ndjson 2>&1
python3 -c "
import json
for l in open('/tmp/agy-perm.ndjson'):
    l=l.strip()
    if not l: continue
    try: d=json.loads(l)
    except Exception: continue
    s=d.get('step_update') or {}
    if 'perm' in json.dumps(d).lower():
        print(json.dumps(d, ensure_ascii=False)[:400])
"
```
Expected: одна или несколько строк с запросом разрешения. Скопировать их в
`tests/fixtures/ai/agy-permission.ndjson`.

Если запроса нет — значит агент настроен на автоодобрение. Тогда **остановиться
и доложить**: карточку разрешений писать не на чем, и надо решать, снимать ли
автоодобрение в его настройках.

- [ ] **Step 2: Дописать тест разбора под записанную форму**

В `tests/js/ai-stream-json.test.mjs` добавить, подставив поля из записи:

```js
const perm = parseStreamJsonLine(
    readFileSync(new URL("../fixtures/ai/agy-permission.ndjson", import.meta.url), "utf8")
        .trim().split("\n")[0]);
assert.equal(perm.kind, "permission");
assert.ok(perm.title.length > 0, "у запроса должен быть текст, иначе не понять, что разрешаем");
```

- [ ] **Step 3: Поправить разбор под факт**

В `services/AiStreamJson.mjs` заменить распознавание по имени шага на то, что
показала запись. Догадка из задачи 1 держалась ровно до этого места.

- [ ] **Step 4: Карточка**

`ai/AiPermissionCard.qml`:

```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/// Запрос разрешения прямо в переписке. Ход агента стоит, пока не ответят:
/// молча одобрять за пользователя то, что правит его диск, нельзя.
Rectangle {
    id: root

    visible: AiService.pendingPermission !== null
    implicitHeight: col.implicitHeight + 20
    radius: 10
    color: Qt.alpha(AppearanceService.colError, 0.12)
    border.width: 1
    border.color: Qt.alpha(AppearanceService.colError, 0.45)

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: AiService.pendingPermission ? AiService.pendingPermission.title : ""
            wrapMode: Text.Wrap
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 13
        }

        RowLayout {
            spacing: 8

            Repeater {
                model: [
                    { label: "Разрешить", allow: true },
                    { label: "Отклонить", allow: false }
                ]

                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: t.implicitWidth + 20
                    implicitHeight: 26
                    radius: 6
                    color: modelData.allow ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                           : Qt.alpha(AppearanceService.colOnSurface, 0.10)

                    Text {
                        id: t
                        anchors.centerIn: parent
                        text: modelData.label
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AiService.answerPermission(parent.modelData.allow)
                    }
                }
            }
        }
    }
}
```

- [ ] **Step 5: Вставить в переписку**

В `ai/AiConversation.qml`, между списком и полем ввода:

```qml
    AiPermissionCard { Layout.fillWidth: true }
```

и `AiPermissionCard 1.0 AiPermissionCard.qml` в `ai/qmldir`.

- [ ] **Step 6: Тесты зелёные**

Run: `./scripts/run-js-tests.sh`
Expected: все три набора проходят.

- [ ] **Step 7: Проверить живьём**

Run: открыть панель, попросить агента создать файл в `/tmp`.
Expected: появляется карточка с текстом запроса; «Отклонить» — файл не создан; повторить с «Разрешить» — файл есть.

- [ ] **Step 8: Commit**

```bash
git add ai/AiPermissionCard.qml ai/AiConversation.qml ai/qmldir services/AiStreamJson.mjs tests/
git commit -m "Ask before the agent touches the disk"
```

---

## Что остаётся за планом

- `claude` и `codex`: их команды выведены из справки, но живьём не проверялись, а codex не установлен. Второй план начинается с той же записи потока, какой снят `agy`.
- Переход в терминал (`openTerminal`) написан в `AiService`, но кнопки для него в этом плане нет — она во втором, вместе с переходами claude и codex, у которых терминал и есть полный интерфейс.
- Выбор рабочего каталога сессии. Пока это `$HOME`; выбор каталога — второй план.
