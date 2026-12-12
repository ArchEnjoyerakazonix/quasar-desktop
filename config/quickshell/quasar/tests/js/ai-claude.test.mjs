import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { parseClaudeLine } from "../../services/AiClaude.mjs";

const lines = readFileSync(
    new URL("../fixtures/ai/claude-hello.jsonl", import.meta.url), "utf8")
    .trim().split("\n");
const kinds = lines.map(l => parseClaudeLine(l));

// Синтетическая запись по формату claude: -p --verbose --input-format stream-json
// --output-format stream-json. Без --verbose он отказывается работать вовсе.

// Идентификатор сессии приходит в system/init — им возобновляют разговор.
const init = kinds.find(k => k.kind === "init");
assert.ok(init, "нет события init");
// Проверяем контракт, а не конкретное значение: идентификатор новый на каждом
// запуске, и вписывать его в тест значит проверять запись, а не разбор.
assert.match(init.conversationId,
             /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/,
             "идентификатор сессии должен быть UUID");

// Ответ приходит блоками внутри assistant.
const answer = kinds.find(k => k.kind === "response");
assert.ok(answer, "нет ответа");
assert.equal(answer.text, "ok");

// result закрывает ход.
const done = kinds.find(k => k.kind === "done");
assert.ok(done, "нет завершения хода");
assert.equal(done.status, "success");

// Служебное не показываем: хуки и события лимита — не часть разговора.
assert.equal(parseClaudeLine('{"type":"rate_limit_event"}').kind, "ignored");
assert.equal(parseClaudeLine('{"type":"system","subtype":"hook_started"}').kind, "ignored");

// Битая строка не роняет разбор.
assert.equal(parseClaudeLine("не json").kind, "invalid");
assert.equal(parseClaudeLine("  ").kind, "ignored");

console.log("ai-claude: проверки пройдены");
