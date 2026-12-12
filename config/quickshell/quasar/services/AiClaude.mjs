// Разбор потока claude code: -p --verbose --input-format stream-json
// --output-format stream-json.
//
// Формат снят с живого агента, не выведен из документации:
//   {"type":"system","subtype":"init","session_id":"…"}
//   {"type":"assistant","message":{"content":[{"type":"text","text":"ok"}]}}
//   {"type":"result","subtype":"success","result":"ok"}
//
// Он же присылает служебные события хуков и лимитов — их в переписке быть
// не должно.

import { normaliseCommands } from "./AiCommandList.mjs";

export function parseClaudeLine(line) {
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

    const type = String(msg.type || "");

    // Команды claude объявляет разом в init, голыми строками, и больше нигде:
    // снято с живого агента — 69 штук вместе со скиллами плагинов. Отдельного
    // события про них нет, поэтому едут вместе с init.
    if (type === "system" && String(msg.subtype || "") === "init")
        return {
            kind: "init",
            conversationId: String(msg.session_id || ""),
            cwd: String(msg.cwd || ""),
            commands: normaliseCommands(msg.slash_commands)
        };

    if (type === "assistant") {
        const blocks = ((msg.message || {}).content) || [];
        let text = "";
        for (let i = 0; i < blocks.length; i++) {
            const b = blocks[i];
            if (b && b.type === "text" && typeof b.text === "string")
                text += b.text;
        }
        return text.length > 0 ? { kind: "response", text: text } : { kind: "ignored" };
    }

    // Отказ в разрешении. claude не спрашивает нас и не ждёт: он отказывает
    // себе сам и продолжает ход. Проверено дважды на живом агенте — в том
    // числе с рукопожатием хоста, которое он принимает, но can_use_tool всё
    // равно не присылает. Значит единственное, что мы можем, — показать это
    // человеку: иначе он видит только прозу агента «разрешение не выдано» и
    // не понимает, чего именно тот хотел и что с этим делать.
    if (type === "system" && String(msg.subtype || "") === "permission_denied") {
        return {
            kind: "denied",
            tool: String(msg.tool_name || "инструмент"),
            message: String(msg.message || "")
        };
    }

    if (type === "result") {
        return {
            kind: "done",
            status: String(msg.subtype || ""),
            text: String(msg.result || "")
        };
    }

    // Всё прочее — хуки, лимиты, эхо пользовательского ввода — служебное.
    return { kind: "ignored" };
}

/// Ход для claude. Форма снята с живого агента, и она другая, чем у agy:
/// ключ type, а не event, и внутри message обязательна роль. На чужой форме
/// claude не отвечает и не ругается — он просто молчит, и панель навсегда
/// остаётся в состоянии «поднимаю агента». Так и было, пока ход кодировался
/// одинаково для обоих.
export function claudeUserMessage(text) {
    return JSON.stringify({
        type: "user",
        message: { role: "user", content: [{ type: "text", text: String(text) }] }
    }) + "\n";
}
