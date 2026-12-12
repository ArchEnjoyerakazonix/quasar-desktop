pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "."

/**
 * AiCommands.qml — какие команды понимает каждый агент.
 *
 * Список берётся у самого агента, а не пишется здесь руками: руками он
 * разошёлся бы с агентом на первом же обновлении, а у человека на экране
 * оказались бы команды, которых нет, и не оказалось бы тех, что есть.
 *
 * Источников два, и это не дублирование, а разные агенты:
 *
 *   живой поток — hermes присылает отдельный session/update с
 *     availableCommands, claude кладёт слэш-команды в system/init. Оба
 *     списка приходят сами, как только агент поднялся.
 *
 *   диск — agy и codex своих команд не объявляют вовсе (проверено записью
 *     обоих потоков). У agy слэш-командами служат скиллы, у codex — файлы
 *     промптов; и то и другое лежит каталогами, перечисленными в записи
 *     режима.
 *
 * Поэтому здесь склад, а не разбор: кто бы ни принёс список, он ложится под
 * своим именем источника и не затирает чужой.
 */
Singleton {
    id: root

    /// id режима -> { источник -> [ {name, description, hint} ] }
    property var m_byMode: ({})

    /// Готовый список для режима: оба источника вместе, по алфавиту.
    ///
    /// Одна команда может прийти обоими путями — у claude свои скиллы лежат
    /// и на диске, и в объявлении агента. В списке она должна быть одна, и
    /// именно та запись, у которой есть описание: агент шлёт голые имена, а
    /// на диске рядом с именем лежит текст.
    function forMode(id: string): var {
        const sources = root.m_byMode[id] || {};
        const best = ({});
        for (const source in sources) {
            const list = sources[source];
            for (let i = 0; i < list.length; i++) {
                const c = list[i];
                const had = best[c.name];
                if (!had || (had.description.length === 0 && c.description.length > 0))
                    best[c.name] = c;
            }
        }
        const out = [];
        for (const name in best)
            out.push(best[name]);
        out.sort((a, b) => a.name.localeCompare(b.name));
        return out;
    }

    /// Почему список пуст. Выводится из записи режима, а не пишется под
    /// каждый режим отдельно: у агента, который объявляет команды сам,
    /// пустой список значит «ещё не объявил», у остальных — «на диске нет».
    function emptyReason(id: string): string {
        const mode = AiModes.byId(id);
        const onDisk = mode && (mode.commandPaths || []).length > 0;
        if (onDisk)
            return "no commands found on disk";
        // Проверено на живом claude: system/init со списком приходит только
        // с началом первого хода, до него агент молчит.
        return "this agent lists its commands after its first reply";
    }

    function countFor(id: string): int {
        return root.forMode(id).length;
    }

    /// Что показать на набранное «/что-то». Пустой ввод после косой черты —
    /// это весь список, а не пустота: человек нажал «/», чтобы посмотреть.
    function filtered(id: string, prefix: string): var {
        const needle = String(prefix || "").replace(/^\/+/, "").toLowerCase();
        const all = root.forMode(id);
        if (needle.length === 0)
            return all;
        // Совпадение с начала имени идёт выше совпадения в середине: набирая
        // «co», человек почти наверняка метит в «context», а не в «compact».
        const starts = [];
        const inside = [];
        for (let i = 0; i < all.length; i++) {
            const name = all[i].name.toLowerCase();
            if (name.indexOf(needle) === 0)
                starts.push(all[i]);
            else if (name.indexOf(needle) !== -1)
                inside.push(all[i]);
        }
        return starts.concat(inside);
    }

    /// Положить список от одного источника, не трогая остальные.
    function merge(id: string, list: var, source: string): void {
        if (!Array.isArray(list))
            return;
        const bySource = Object.assign({}, root.m_byMode[id] || {});
        bySource[source] = list;
        const next = Object.assign({}, root.m_byMode);
        next[id] = bySource;
        root.m_byMode = next;
    }

    // ---- диск --------------------------------------------------------------

    function scanArguments(): var {
        const args = [Quickshell.env("HOME")
                      + "/.config/quickshell/quasar/scripts/ai-scan-commands.py"];
        for (let i = 0; i < AiModes.all.length; i++) {
            const m = AiModes.all[i];
            const dirs = m.commandPaths || [];
            for (let k = 0; k < dirs.length; k++)
                args.push(m.id + "=" + dirs[k]);
        }
        return args;
    }

    /// Накопитель на время обхода: класть по строке значило бы перестраивать
    /// список полтораста раз подряд.
    property var m_scanned: ({})

    Process {
        id: scan
        command: ["python3"].concat(root.scanArguments())

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const parts = String(line).split("\t");
                if (parts.length < 2)
                    return;
                const id = parts[0];
                const list = (root.m_scanned[id] || []).slice();
                list.push({
                    name: parts[1],
                    description: parts.length > 2 ? parts[2] : "",
                    hint: ""
                });
                const next = Object.assign({}, root.m_scanned);
                next[id] = list;
                root.m_scanned = next;
            }
        }

        onExited: (code) => {
            if (code !== 0) {
                // Молчим в списке, но не молчим в журнале: пустой список
                // команд и сломанный обход выглядят на экране одинаково.
                console.log("[AiCommands] обход каталогов завершился с кодом", code);
                return;
            }
            for (const id in root.m_scanned)
                root.merge(id, root.m_scanned[id], "disk");
            root.m_scanned = ({});
        }
    }

    /// Повторный обход: скилл могли положить минуту назад, и требовать ради
    /// этого перезапуск шелла — грубо. Зовётся при открытии панели.
    function rescan(): void {
        if (scan.running)
            return;
        root.m_scanned = ({});
        scan.running = true;
    }

    Component.onCompleted: root.rescan()
}
