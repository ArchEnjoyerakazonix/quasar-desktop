import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { parseAgyLine } from "../../services/AiAgy.mjs";

const fixture = readFileSync(
    new URL("../fixtures/ai/agy-hello.ndjson", import.meta.url), "utf8");
const lines = fixture.trim().split("\n");

// 1. init отдаёт id разговора: без него нечем возобновлять сессию.
const init = parseAgyLine(lines[0]);
assert.equal(init.kind, "init");
assert.equal(init.conversationId, "78751cab-12cd-467e-b2ec-ecfdd2466269");
assert.equal(init.cwd, "/home/example");

// 2. Эхо пользовательского ввода не показываем — оно уже на экране.
assert.equal(parseAgyLine(lines[1]).kind, "ignored");

// 3. Кусок ответа приходит в text_delta.
const chunk = parseAgyLine(lines[2]);
assert.equal(chunk.kind, "response");
assert.equal(chunk.text, "ok\n");

// 4. result закрывает ход.
const done = parseAgyLine(lines[3]);
assert.equal(done.kind, "done");
assert.equal(done.status, "SUCCESS");
assert.equal(done.text, "ok\n");

// 5. Битая строка не роняет разбор: её видно и можно записать в лог.
const bad = parseAgyLine("{это не json");
assert.equal(bad.kind, "invalid");
assert.equal(bad.raw, "{это не json");

// 6. Пустая строка — не ошибка: агенты разделяют кадры пустыми строками.
assert.equal(parseAgyLine("   ").kind, "ignored");

// 7. Незнакомое событие не ломает ход, а пропускается.
assert.equal(parseAgyLine('{"event":"telemetry"}').kind, "ignored");

// 8. Отказ инструмента виден. В потоковом режиме agy не спрашивает
// разрешения, а отказывает сам, и без этой ветки пользователь не видел бы
// НИЧЕГО: агент молча не сделал то, о чём просили. Образец записан с живого
// агента на попытке создать файл.
const denied = parseAgyLine(
    readFileSync(new URL("../fixtures/ai/agy-tool-denied.ndjson", import.meta.url), "utf8")
        .trim().split("\n")[0]);
assert.equal(denied.kind, "toolError");
assert.equal(denied.tool, "write_to_file");
assert.ok(denied.message.length > 0, "у отказа должен быть текст");

console.log("ai-agy: 8 проверок пройдено");
