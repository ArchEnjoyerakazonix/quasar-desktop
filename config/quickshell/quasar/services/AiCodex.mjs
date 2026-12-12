// Разбор потока codex: exec --json.
//
// Формат снят с живого агента:
//   {"type":"thread.started","thread_id":"…"}
//   {"type":"turn.started"}
//   {"type":"item.completed","item":{"type":"agent_message","text":"…"}}
//   {"type":"turn.completed"}
//   {"type":"error","message":"…"}
//
// Codex одноразовый: exec принимает запрос доводом и завершается в конце хода.
// Постоянного соединения у него нет — app-server помечен экспериментальным.

export function parseCodexLine(line) {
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

    if (type === "thread.started")
        return { kind: "init", conversationId: String(msg.thread_id || ""), cwd: "" };

    if (type === "item.completed") {
        const item = msg.item || {};
        const text = String(item.text || "");
        if (text.length > 0)
            return { kind: "response", text: text };
        return { kind: "ignored" };
    }

    if (type === "turn.completed")
        return { kind: "done", status: "success", text: "" };

    if (type === "turn.failed")
        return { kind: "failed", error: String((msg.error || {}).message || "ход не завершён") };

    // Ошибки доходят с текстом. В записи агент не авторизован, и молчать об
    // этом нельзя: человек должен узнать, что нужен вход.
    if (type === "error")
        return { kind: "failed", error: String(msg.message || "ошибка codex") };

    return { kind: "ignored" };
}
