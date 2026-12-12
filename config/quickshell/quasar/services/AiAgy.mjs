// Разбор потока построчного JSON, каким его отдают agy, claude code и codex.
//
// Чистые функции без Qt намеренно: так разбор проверяется node на записанных
// потоках, без запуска агента, без экрана и без ожидания в десятки секунд.
//
// Файл .mjs, а не .js, и это не вкус: `.pragma library` — директива QML, а не
// JavaScript, и node такой файл не прочтёт. ES-модуль понимают оба.
//
// Формат снят с живого agy, а не выведен из документации:
//   {"event":"init","conversation_id":…,"init":{"cwd":…,"tools":[…]}}
//   {"event":"step_update","step_update":{"step_type":"agent_response","text_delta":"ok\n"}}
//   {"event":"result","result":{"status":"SUCCESS","response":"ok\n"}}

export function parseAgyLine(line) {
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

        // Упавший инструмент. В потоковом режиме agy не спрашивает разрешения,
        // а отказывает сам: инструмент падает с «permission check failed».
        // Без этой ветки пользователь не видел бы ничего — агент просто молча
        // не сделал то, о чём просили. Форма снята с живого агента.
        if (type === "tool" && String(step.state || "") === "ERROR") {
            const info = step.tool_info || {};
            const err = info.error || {};
            return {
                kind: "toolError",
                tool: String(step.tool_name || info.name || "инструмент"),
                message: String(err.message || "инструмент не выполнен")
            };
        }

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

/// Ход для agy. Форма снята с живого агента: он отвергает и {"type":"user"},
/// и строку вместо блоков — нужен ключ event и объект message с содержимым.
export function agyUserMessage(text) {
    return JSON.stringify({
        event: "user",
        message: { content: [{ type: "text", text: String(text) }] }
    }) + "\n";
}
