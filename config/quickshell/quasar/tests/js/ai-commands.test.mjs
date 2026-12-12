// Команды агента доезжают до интерфейса. Проверяется на записях с живых
// агентов, а не на выдуманных строках: форма у каждого своя, и выдумать её
// уже однажды стоило дня отладки.

import { strict as assert } from "node:assert";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

import { parseAcpMessage } from "../../services/AiAcp.mjs";
import { parseClaudeLine } from "../../services/AiClaude.mjs";
import { normaliseCommands } from "../../services/AiCommandList.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const fixture = (name) =>
    readFileSync(join(here, "..", "fixtures", "ai", name), "utf8")
        .split("\n").filter((l) => l.trim().length > 0);

const tests = [];
const test = (name, fn) => tests.push([name, fn]);

test("hermes объявляет команды отдельным обновлением", () => {
    const events = fixture("acp-commands.ndjson").map(parseAcpMessage);
    const found = events.filter((e) => e.kind === "commands");
    assert.equal(found.length, 1, "ровно одно обновление со списком команд");

    const names = found[0].commands.map((c) => c.name);
    assert.ok(names.includes("help"), "help в списке");
    assert.ok(names.includes("model"), "model в списке");
    assert.ok(names.includes("compress"), "compress в списке");

    // Описание — то, что показывается рядом с именем: без него список
    // бесполезен, человек не выберет команду по одному имени.
    const help = found[0].commands.find((c) => c.name === "help");
    assert.equal(help.description, "List available commands");

    // Подсказка ввода есть не у всех, и это тоже часть формы.
    const model = found[0].commands.find((c) => c.name === "model");
    assert.equal(model.hint, "model name to switch to");
    assert.equal(help.hint, "");
});

test("claude объявляет команды в init, вместе с id разговора", () => {
    const [line] = fixture("claude-init-commands.jsonl");
    const ev = parseClaudeLine(line);

    assert.equal(ev.kind, "init");
    assert.equal(ev.conversationId, "00000000-0000-0000-0000-000000000000");
    assert.ok(ev.commands.length > 0, "список команд не пуст");

    const names = ev.commands.map((c) => c.name);
    assert.ok(names.includes("debug"));
    assert.ok(names.includes("code-review"));
    // Голые строки описаний не несут — и это честно пустое поле, а не «—».
    assert.equal(ev.commands[0].description, "");
});

test("форма одна, откуда бы список ни пришёл", () => {
    const fromStrings = normaliseCommands(["/help", "model"]);
    const fromObjects = normaliseCommands([
        { name: "help", description: "List available commands" },
        { name: "/model", input: { hint: "model name" } }
    ]);

    // Ведущую косую черту рисует интерфейс: агенты шлют её вразнобой.
    assert.deepEqual(fromStrings.map((c) => c.name), ["help", "model"]);
    assert.deepEqual(fromObjects.map((c) => c.name), ["help", "model"]);
    assert.equal(fromObjects[1].hint, "model name");
});

test("мусор в списке не роняет разбор", () => {
    assert.deepEqual(normaliseCommands(null), []);
    assert.deepEqual(normaliseCommands("help"), []);
    assert.deepEqual(normaliseCommands([null, "", { name: "" }, 42]), []);
});

test("дубли схлопываются", () => {
    // Замерено у claude: одна команда объявлена и плагином, и как встроенная.
    const list = normaliseCommands(["help", "/help", { name: "help" }]);
    assert.equal(list.length, 1);
});

let failed = 0;
for (const [name, fn] of tests) {
    try {
        fn();
        console.log("  ok   " + name);
    } catch (e) {
        failed++;
        console.log("  FAIL " + name + "\n       " + e.message);
    }
}
console.log(failed === 0 ? "ai-commands: всё зелено" : "ai-commands: провалов " + failed);
process.exit(failed === 0 ? 0 : 1);
