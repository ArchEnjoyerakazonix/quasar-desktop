// Ход кодируется по диалекту, а не одинаково для всех.
//
// Одна форма на всех уже стоила молчащего claude: на форме agy он не
// отвечает и не ругается, и панель навсегда застревает на «поднимаю агента».
// Обе формы сняты с живых агентов подачей в stdin.

import { strict as assert } from "node:assert";
import { agyUserMessage } from "../../services/AiAgy.mjs";
import { claudeUserMessage } from "../../services/AiClaude.mjs";

const tests = [];
const test = (name, fn) => tests.push([name, fn]);

test("agy ждёт ключ event и блоки содержимого", () => {
    const m = JSON.parse(agyUserMessage("привет"));
    assert.equal(m.event, "user");
    assert.equal(m.type, undefined, "type у agy лишний");
    assert.deepEqual(m.message.content, [{ type: "text", text: "привет" }]);
});

test("claude ждёт ключ type и роль внутри message", () => {
    const m = JSON.parse(claudeUserMessage("привет"));
    assert.equal(m.type, "user");
    assert.equal(m.event, undefined, "event у claude лишний");
    // Роль обязательна: без неё это не сообщение, а объект неизвестно о чём.
    assert.equal(m.message.role, "user");
    assert.deepEqual(m.message.content, [{ type: "text", text: "привет" }]);
});

test("формы действительно разные", () => {
    assert.notEqual(agyUserMessage("x"), claudeUserMessage("x"));
});

test("строка заканчивается переводом", () => {
    // Агент читает stdin построчно: без перевода ход просто не прочитается.
    for (const f of [agyUserMessage, claudeUserMessage])
        assert.ok(f("x").endsWith("\n"), f.name + " без перевода строки");
});

test("одна строка на ход", () => {
    // Перевод внутри текста не должен разрывать сообщение на две строки.
    for (const f of [agyUserMessage, claudeUserMessage])
        assert.equal(f("две\nстроки").trimEnd().split("\n").length, 1, f.name);
});

let failed = 0;
for (const [name, fn] of tests) {
    try { fn(); console.log("  ok   " + name); }
    catch (e) { failed++; console.log("  FAIL " + name + "\n       " + e.message); }
}
console.log(failed === 0 ? "ai-input: всё зелено" : "ai-input: провалов " + failed);
process.exit(failed === 0 ? 0 : 1);
