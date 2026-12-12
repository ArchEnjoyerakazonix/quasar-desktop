// Приведение списка команд агента к одной форме.
//
// Каждый агент объявляет свои команды по-своему: hermes присылает объекты
// {name, description, input:{hint}}, claude — голые строки. Разбирать это
// в двух местах значит разойтись в мелочах, поэтому форма одна на всех:
//   { name, description, hint }
// Имя — без ведущей косой черты: её рисует интерфейс, и агенты присылают
// команды то с ней, то без неё.

function one(entry) {
    if (entry === undefined || entry === null)
        return null;

    if (typeof entry === "string") {
        const name = entry.replace(/^\/+/, "").trim();
        return name.length > 0 ? { name: name, description: "", hint: "" } : null;
    }

    if (typeof entry !== "object")
        return null;

    const name = String(entry.name || "").replace(/^\/+/, "").trim();
    if (name.length === 0)
        return null;

    const input = entry.input || {};
    return {
        name: name,
        description: String(entry.description || ""),
        hint: String(input.hint || entry.hint || "")
    };
}

export function normaliseCommands(list) {
    if (!Array.isArray(list))
        return [];
    const out = [];
    const seen = {};
    for (let i = 0; i < list.length; i++) {
        const c = one(list[i]);
        // Дубли приходят: у claude одна и та же команда объявлена и плагином,
        // и как встроенная. В списке она должна быть одна.
        if (c && !seen[c.name]) {
            seen[c.name] = true;
            out.push(c);
        }
    }
    return out;
}
