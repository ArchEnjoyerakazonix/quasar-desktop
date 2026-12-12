pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * AiModes.qml — какие агенты есть и какие из них установлены.
 *
 * Список режимов и проверка того, какие из них установлены. Абсолютный путь
 * к команде запоминается здесь же: у Quickshell в PATH нет ~/.local/bin, и
 * Process по имени агента не находит.
 */
Singleton {
    id: root

    /// Список живёт здесь, а не в отдельном .mjs.
    ///
    /// Причина: правка .mjs не вступала в силу до тех пор, пока не менялся
    /// какой-нибудь .qml — проверено подменой названия режима, чип оставался
    /// старым. Утверждать, что Quickshell вообще не перечитывает .mjs, не
    /// возьмусь: перезагрузка срабатывает не на каждое изменение, и я видел
    /// оба исхода. Но список режимов правят чаще всего остального, и правка,
    /// которая молча не действует, обходится здесь дороже, чем удобство
    /// тестов на node. Те проверки перенесены в
    /// tests/tier1_feature/test_ai_modes_feature.py.
    ///
    /// command и args сняты с живых агентов для hermes и antigravity. Для
    /// claude и codex выведены из их справки и живьём не проверялись: codex
    /// на машине не установлен.
    readonly property var all: [
            {
                id: "hermes",
                title: "Hermes",
                icon: "auto_awesome",
                transport: "acp",
                dialect: "acp",
                lifecycle: "persistent",
                command: "hermes-acp",
                args: [],
                // Модель у hermes меняется внутри разговора, командой /model:
                // её список приходит по ACP вместе с сессией. Флага запуска
                // для неё нет, поэтому и настройки здесь нет.
                modelFlag: "",
                effortFlag: "",
                efforts: [],
                // У ACP доводов на каталоги нет: hermes работает там, где его
                // запустили.
                addDirFlag: "",
                // Продолжение и возврат к прошлому разговору у ACP делаются
                // запросами протокола (session/load), а не доводами запуска.
                // Он их объявляет, но это отдельная работа, и делать вид, что
                // у нас есть кнопка, было бы хуже, чем её не иметь.
                continueFlags: [],
                continueBase: [],
                sessionFlag: "",
                // У ACP разрешения — часть протокола, отдельного флага запуска
                // для них нет. Уровень один, чтобы поле было у всех записей и
                // никто не гадал, забыли здесь про разрешения или решили.
                permissions: [{ id: "ask", title: "Ask", args: [] }],
                permissionDefault: "ask",
                // Пусто не по недосмотру: hermes объявляет свои команды сам,
                // отдельным session/update, и смотреть на диск незачем.
                commandPaths: [],
                install: "",
                installHint: "Hermes ships its own installer — see its README",
                signIn: "hermes login",
                resumeFlag: "",
                terminalCommand: "hermes chat",
                appTitle: "Hermes Desktop",
                // Ставится вместе с самим hermes — отдельно докачивать нечего.
                appInstall: "",
                appInstallHint: "The desktop app ships with Hermes itself",
                appTakesCwd: true,
                appCommand: "hermes desktop --skip-build",
                // Каталог у разных приложений передаётся по-разному: у hermes флагом,
                // у antigravity позиционно. Дописывать --cwd всем подряд — сломать
                // вторую команду.
                appCwdFlag: "--cwd"
            },
            {
                id: "antigravity",
                title: "Antigravity",
                icon: "rocket_launch",
                transport: "streamJson",
                dialect: "agy",
                lifecycle: "persistent",
                install: "",
                installHint: "Download Antigravity from antigravity.google, it ships the agy CLI",
                signIn: "agy",
                command: "agy",
                args: ["--input-format", "stream-json", "--output-format", "stream-json"],
                // Снято со справки agy: --model берёт имя из `agy models`,
                // --effort принимает ровно три уровня.
                modelFlag: "--model",
                effortFlag: "--effort",
                efforts: ["low", "medium", "high"],
                addDirFlag: "--add-dir",
                continueFlags: ["--continue"],
                continueBase: [],
                sessionFlag: "--conversation",
                // Спросить agy в потоковом режиме нельзя: интерактивного запроса
                // разрешения он не присылает вовсе — проверено записью потока.
                // Без флага он молча отказывает, инструмент падает с «permission
                // check failed», и агент не делает то, о чём просили. Поэтому
                // уровней всего два, и по умолчанию стоит разрешающий — по
                // прямому решению владельца машины.
                permissions: [
                    { id: "all", title: "Allow everything",
                      args: ["--dangerously-skip-permissions"] },
                    { id: "ask", title: "Deny (agy never asks)", args: [] }
                ],
                permissionDefault: "all",
                resumeFlag: "--conversation",
                // agy своих команд в потоке не объявляет — в init только
                // список инструментов и режим разрешений, это снято с живого
                // агента. Слэш-командами у него служат скиллы, и лежат они на
                // диске: встроенные, плагинные и свои.
                commandPaths: ["~/.gemini/antigravity-cli/builtin/skills",
                               "~/.gemini/config/skills",
                               "~/.gemini/config/plugins/*/skills"],
                terminalCommand: "agy",
                appTitle: "Antigravity IDE",
                appInstall: "",
                appInstallHint: "Download Antigravity from antigravity.google",
                appTakesCwd: true,
                appCommand: "antigravity",
                appCwdFlag: ""
            },
            {
                id: "claude",
                title: "Claude Code",
                icon: "terminal",
                transport: "streamJson",
                dialect: "claude",
                lifecycle: "persistent",
                install: "npm install -g @anthropic-ai/claude-code",
                installHint: "",
                signIn: "claude",
                command: "claude",
                // Пусто не по недосмотру: claude объявляет свои команды сам,
                // в system/init, вместе со скиллами плагинов.
                commandPaths: [],
                // --verbose обязателен: без него claude отказывается отдавать
                // поток в режиме --print. Проверено запуском, не справкой.
                // Автоодобрения здесь нет намеренно. Для agy оно включено по
                // прямому решению владельца машины, потому что иначе он вообще
                // ничего не делает. У claude есть свой разбор разрешений, и
                // раздавать чужим машинам право править диск без спроса —
                // не то умолчание, с которым публикуют настройки.
                args: ["-p", "--verbose",
                       "--input-format", "stream-json", "--output-format", "stream-json"],
                // Снято со справки claude: --model принимает и краткое имя
                // ("opus", "sonnet"), и полное; у --effort пять уровней.
                modelFlag: "--model",
                effortFlag: "--effort",
                efforts: ["low", "medium", "high", "xhigh", "max"],
                addDirFlag: "--add-dir",
                // -c продолжает последний разговор в текущем каталоге,
                // --resume берёт конкретный по его id. Снято со справки.
                continueFlags: ["--continue"],
                continueBase: [],
                sessionFlag: "--resume",
                // claude нас тоже не спрашивает: он отказывает себе сам и
                // сообщает об этом событием permission_denied. Проверено на
                // живом агенте, в том числе с рукопожатием хоста — оно
                // принимается, но can_use_tool всё равно не приходит. Значит
                // выбор делается один раз, флагом при запуске, а не карточкой
                // в разговоре. По умолчанию — самый строгий: раздавать чужим
                // машинам право править диск без спроса не то умолчание, с
                // которым публикуют настройки.
                permissions: [
                    { id: "ask", title: "Read only", args: [] },
                    { id: "edits", title: "Allow file edits",
                      args: ["--permission-mode", "acceptEdits"] },
                    { id: "all", title: "Allow everything",
                      args: ["--dangerously-skip-permissions"] }
                ],
                permissionDefault: "ask",
                resumeFlag: "--resume",
                terminalCommand: "claude",
                appTitle: "Claude Desktop",
                appInstall: "",
                appInstallHint: "Download Claude Desktop from claude.ai/download",
                // Каталог ему не передаётся: claude-desktop его не принимает,
                // а лишний довод — это путь, показанный как запрос.
                appTakesCwd: false,
                appCommand: "claude-desktop",
                appCwdFlag: ""
            },
            {
                id: "codex",
                title: "Codex",
                icon: "code",
                transport: "streamJson",
                dialect: "codex",
                // Одноразовый: exec принимает запрос доводом и завершается в
                // конце хода. Постоянного соединения у него нет — app-server
                // помечен экспериментальным.
                lifecycle: "oneShot",
                install: "npm install -g @openai/codex",
                installHint: "",
                signIn: "codex login",
                command: "codex",
                // --skip-git-repo-check: иначе отказывается работать вне
                // git-каталога. Проверено запуском.
                args: ["exec", "--json", "--skip-git-repo-check"],
                modelFlag: "-m",
                effortFlag: "",
                efforts: [],
                addDirFlag: "--add-dir",
                // У codex продолжение — не флаг, а другая подкоманда, поэтому
                // здесь заменяется всё начало командной строки.
                continueFlags: [],
                continueBase: ["exec", "resume", "--last", "--json",
                               "--skip-git-repo-check"],
                sessionFlag: "",
                // Уровни взяты из справки самого codex: -s принимает ровно
                // эти три значения. Живого хода у него на этой машине не было
                // (не выполнен вход), так что флаги названы верно, но не
                // проверены работой — в отличие от claude и agy.
                permissions: [
                    { id: "ask", title: "Read only", args: ["-s", "read-only"] },
                    { id: "edits", title: "Write inside the folder",
                      args: ["-s", "workspace-write"] },
                    { id: "all", title: "Full access",
                      args: ["-s", "danger-full-access"] }
                ],
                permissionDefault: "ask",
                // У codex exec слэш-команд нет вовсе: поток отдаёт только
                // thread.started и turn.started, проверено запуском. Своими
                // командами служат файлы промптов.
                commandPaths: ["~/.codex/prompts"],
                resumeFlag: "",
                terminalCommand: "codex",
                // Отдельного настольного приложения у codex на Linux нет:
                // его полный интерфейс — это веб и расширение для редактора.
                // Открываем веб, а не делаем вид, что приложение есть.
                appTitle: "Codex on the web",
                appInstall: "",
                appInstallHint: "",
                appTakesCwd: false,
                appCommand: "xdg-open https://chatgpt.com/codex",
                appCwdFlag: ""
            }
        ]

    /// id -> абсолютный путь к команде, либо пустая строка. Заполняется одной
    /// проверкой при запуске.
    ///
    /// Путь, а не «да/нет», потому что у Quickshell в PATH нет ~/.local/bin:
    /// Process не находит агента по имени и молча не запускается. Измерено.
    property var paths: ({})

    function byId(id: string): var {
        for (let i = 0; i < root.all.length; i++) {
            if (root.all[i].id === id)
                return root.all[i];
        }
        return null;
    }

    function available(id: string): bool {
        return String(root.paths[id] || "").length > 0;
    }

    /// Есть ли на машине родное приложение режима.
    function appAvailable(id: string): bool {
        return String(root.paths["app_" + id] || "").length > 0;
    }

    /// Доводы запуска с учётом выбранного уровня разрешений.
    ///
    /// Уровень — это флаг процесса, а не свойство хода: сменить его на лету
    /// нельзя, агента приходится поднимать заново. Поэтому он и собирается
    /// здесь, в одном месте с самими доводами.
    function argsFor(id: string, opts: var): var {
        const mode = root.byId(id);
        if (!mode)
            return [];

        const o = opts || {};

        // Продолжение меняет начало командной строки, а не добавляет к нему:
        // у codex это вообще другая подкоманда. Остальное — разрешения,
        // модель, каталоги — прикладывается одинаково в обоих случаях.
        const base = (o.continuing && (mode.continueBase || []).length > 0)
            ? mode.continueBase.slice()
            : mode.args.slice();
        let out = base;
        if (o.continuing)
            out = out.concat(mode.continueFlags || []);

        const resumeId = String(o.resumeId || "").trim();
        if (resumeId.length > 0 && String(mode.sessionFlag || "").length > 0)
            out = out.concat([mode.sessionFlag, resumeId]);

        const levels = mode.permissions || [];
        for (let i = 0; i < levels.length; i++) {
            if (levels[i].id === String(o.permission || ""))
                out = out.concat(levels[i].args || []);
        }

        // Пусто значит «не наше дело»: у агента своя модель по умолчанию, и
        // навязывать её списком, который мы не обновляем, было бы хуже.
        const model = String(o.model || "").trim();
        if (model.length > 0 && String(mode.modelFlag || "").length > 0)
            out = out.concat([mode.modelFlag, model]);

        const effort = String(o.effort || "").trim();
        if (effort.length > 0 && (mode.efforts || []).indexOf(effort) !== -1)
            out = out.concat([mode.effortFlag, effort]);

        // Потолок трат есть только у claude, и его справка говорит прямо, что
        // он работает лишь с --print — то есть ровно в нашем режиме.
        // Рабочий каталог у claude ограничивает запись отдельно от разрешений:
        // даже с полным доступом он отказывается писать вне его и говорит об
        // этом прямо. Снимается это только доводом, и он повторяемый.
        const dirs = Array.isArray(o.extraDirs) ? o.extraDirs : [];
        const dirFlag = String(mode.addDirFlag || "");
        if (dirFlag.length > 0) {
            for (let d = 0; d < dirs.length; d++) {
                const dir = String(dirs[d]).trim();
                if (dir.length > 0)
                    out = out.concat([dirFlag, dir]);
            }
        }

        const budget = Number(o.budget || 0);
        if (budget > 0 && id === "claude")
            out = out.concat(["--max-budget-usd", String(budget)]);

        return out;
    }

    /// Умеет ли агент продолжить прошлый разговор доводом запуска.
    function canContinue(id: string): bool {
        const mode = root.byId(id);
        if (!mode)
            return false;
        return (mode.continueFlags || []).length > 0
            || (mode.continueBase || []).length > 0;
    }

    /// Умеет ли вернуться к конкретному разговору по его номеру.
    function canResume(id: string): bool {
        const mode = root.byId(id);
        return Boolean(mode) && String(mode.sessionFlag || "").length > 0;
    }

    function effortsFor(id: string): var {
        const mode = root.byId(id);
        return mode ? (mode.efforts || []) : [];
    }

    function supportsModel(id: string): bool {
        const mode = root.byId(id);
        return Boolean(mode) && String(mode.modelFlag || "").length > 0;
    }

    function permissionsFor(id: string): var {
        const mode = root.byId(id);
        return mode ? (mode.permissions || []) : [];
    }

    function pathFor(id: string): string {
        return String(root.paths[id] || "");
    }

    function probeScript(): string {
        let out = "";
        for (let i = 0; i < root.all.length; i++) {
            const m = root.all[i];
            // Ищем не только в PATH: у Quickshell в нём нет ни ~/.local/bin,
            // ни ~/.npm-global/bin, а агенты ставятся именно туда. На чужой
            // машине это тем более важно — иначе установленный агент
            // показывается недоступным.
            // Приложение ищем так же, как саму команду: кнопка «открыть
            // приложение» обязана знать, есть ли что открывать, иначе она
            // молча ничего не делает.
            const app = String(m.appCommand || "").split(" ")[0];
            if (app.length > 0) {
                out += `echo app_${m.id}=$(command -v ${app} 2>/dev/null `
                     + `|| ls "$HOME/.local/bin/${app}" 2>/dev/null `
                     + `|| ls "$HOME/.npm-global/bin/${app}" 2>/dev/null `
                     + `|| ls "/usr/local/bin/${app}" 2>/dev/null); `;
            }
            out += `echo ${m.id}=$(command -v ${m.command} 2>/dev/null `
                 + `|| ls "$HOME/.local/bin/${m.command}" 2>/dev/null `
                 + `|| ls "$HOME/.npm-global/bin/${m.command}" 2>/dev/null `
                 + `|| ls "$HOME/.bun/bin/${m.command}" 2>/dev/null `
                 + `|| ls "/usr/local/bin/${m.command}" 2>/dev/null); `;
        }
        return out;
    }

    /// Недоступный режим показывается погашенным с подсказкой, а не исчезает:
    /// исчезнувший режим выглядит как поломка, погашенный — как «поставь это».
    Process {
        id: probe
        command: ["bash", "-lc", root.probeScript()]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const text = String(line).trim();
                const eq = text.indexOf("=");
                if (eq <= 0)
                    return;
                const next = Object.assign({}, root.paths);
                next[text.slice(0, eq)] = text.slice(eq + 1);
                root.paths = next;
            }
        }
    }

    /// Пере-проверка по кнопке: агента только что поставили в терминале, и
    /// требовать перезапуск шелла ради этого — грубо.
    function probeAgain(): void {
        probe.running = false;
        probe.running = true;
    }

    Component.onCompleted: probe.running = true
}
