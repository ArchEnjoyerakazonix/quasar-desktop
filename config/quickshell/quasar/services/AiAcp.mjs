// Разбор JSON-RPC 2.0, каким говорит ACP-агент hermes.
//
// Формы взяты из работающего services/HermesService.qml: ответ на инициализацию,
// ответ с sessionId, уведомления session/update с sessionUpdate вида
// agent_message_chunk и agent_thought_chunk, и ответ с error.

import { normaliseCommands } from "./AiCommandList.mjs";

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
                id: msg.id,
                error: String(msg.error.message || "неизвестная ошибка ACP")
            };
        const result = msg.result || {};
        if (result.sessionId)
            return { kind: "session", id: msg.id, sessionId: String(result.sessionId) };
        // Ответ без sessionId сам по себе не говорит, на что он: и подтверждение
        // инициализации, и завершение запроса выглядят одинаково. Кто его ждал —
        // знает только тот, кто отправлял, поэтому отдаём id наверх.
        return { kind: "reply", id: msg.id };
    }

    if (msg.method === "session/update" && msg.params) {
        const update = (msg.params.update !== undefined) ? msg.params.update : msg.params;
        if (!update)
            return { kind: "ignored" };

        // Список команд агента. Приходит отдельным session/update — у hermes
        // это sessionUpdate: "available_commands_update" (снято с живого
        // агента, фикстура acp-commands.ndjson). Узнаём его по наличию поля,
        // а не по имени: имя обновления у разных ACP-агентов своё, поле —
        // общее, оно и есть полезная нагрузка.
        if (Array.isArray(update.availableCommands))
            return { kind: "commands", commands: normaliseCommands(update.availableCommands) };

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
