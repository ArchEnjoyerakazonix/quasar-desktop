import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { parseCodexLine } from "../../services/AiCodex.mjs";

const lines = readFileSync(
    new URL("../fixtures/ai/codex-hello.jsonl", import.meta.url), "utf8")
    .trim().split("\n");
const kinds = lines.map(l => parseCodexLine(l));

// Запись снята с живого codex: exec --json --skip-git-repo-check.
// Без --skip-git-repo-check он отказывается работать вне git-каталога.

// thread.started даёт идентификатор ветки — им возобновляют разговор.
const init = kinds.find(k => k.kind === "init");
assert.ok(init, "нет события init");
assert.ok(init.conversationId.length > 0);

// Ошибки доходят с текстом: в записи агент не авторизован, и молчать об этом
// нельзя — человек должен узнать, что нужен вход, а не смотреть в пустоту.
const failed = kinds.find(k => k.kind === "failed");
assert.ok(failed, "ошибка должна доходить");
assert.ok(failed.error.length > 0);

// Ответ приходит завершённым элементом.
assert.equal(parseCodexLine(JSON.stringify({
    type: "item.completed",
    item: { type: "agent_message", text: "ok" }
})).kind, "response");
assert.equal(parseCodexLine(JSON.stringify({
    type: "item.completed",
    item: { type: "agent_message", text: "ok" }
})).text, "ok");

// Конец хода.
assert.equal(parseCodexLine('{"type":"turn.completed"}').kind, "done");

// Начало хода показывать незачем.
assert.equal(parseCodexLine('{"type":"turn.started"}').kind, "ignored");

// Битая строка не роняет разбор.
assert.equal(parseCodexLine("не json").kind, "invalid");
assert.equal(parseCodexLine("   ").kind, "ignored");

console.log("ai-codex: проверки пройдены");
