import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { parseAcpMessage, acpRequest } from "../../services/AiAcp.mjs";

const lines = readFileSync(
    new URL("../fixtures/ai/acp-hello.ndjson", import.meta.url), "utf8")
    .trim().split("\n");

// Ответ без sessionId неотличим по содержимому: и подтверждение инициализации,
// и завершение запроса выглядят одинаково. Разбор обязан вернуть id, иначе
// вызывающий не поймёт, на что это ответ, и заведёт новую сессию после каждого
// ответа агента — ровно это и случилось на первом живом разговоре.
const reply = parseAcpMessage(lines[0]);
assert.equal(reply.kind, "reply");
assert.equal(reply.id, 1);

// Ответ с sessionId заводит сессию.
const sess = parseAcpMessage(lines[1]);
assert.equal(sess.kind, "session");
assert.equal(sess.sessionId, "s-42");
assert.equal(sess.id, 2);

// Размышление и ответ — разные события: интерфейс показывает их по-разному.
assert.equal(parseAcpMessage(lines[2]).kind, "thought");
assert.equal(parseAcpMessage(lines[2]).text, "думаю");
assert.equal(parseAcpMessage(lines[3]).kind, "response");
assert.equal(parseAcpMessage(lines[3]).text, "ok");

// Ошибка RPC доходит с текстом, а не молча.
const err = parseAcpMessage(lines[4]);
assert.equal(err.kind, "failed");
assert.equal(err.error, "провал");
assert.equal(err.id, 3);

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

console.log("ai-acp: 12 проверок пройдено");
