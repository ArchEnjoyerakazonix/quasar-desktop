pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "."
import "ProcessHelper.js" as ProcessHelper

/**
 * CompanionService.qml — голосовой собеседник, живущий рядом с оболочкой.
 *
 * Сам разговор ведёт отдельный процесс: звук, сокет и перебивание — не то,
 * что делают в QML. Отсюда им только управляют и показывают, в каком он
 * состоянии. Разговор идёт построчным JSON через stdio — тем же способом,
 * каким с оболочкой говорят агенты.
 *
 * Процесс поднимается по требованию, а не при запуске шелла: он слушает
 * микрофон и тратит минуты, и делать это без спроса нельзя.
 */
Singleton {
    id: root

    readonly property string daemon: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share"))
        + "/quasar/gemini-companion/companion.py"

    /// idle | listening | speaking | acting | muted
    readonly property string state: root.m_state
    readonly property bool running: proc.running
    readonly property bool listening: root.m_state === "listening"
        || root.m_state === "speaking" || root.m_state === "acting"
    readonly property string lastHeard: root.m_heard
    readonly property string lastSaid: root.m_said
    readonly property string lastError: root.m_error

    property string m_state: "idle"
    property string m_heard: ""
    property string m_said: ""
    property string m_error: ""
    /// Сколько кусков звука ушло наверх и сколько придержано. Видно в status:
    /// без этих чисел «не слышит» и «не доходит» неразличимы.
    property int m_sent: 0
    property int m_suppressed: 0
    readonly property int sentChunks: root.m_sent
    readonly property int suppressedChunks: root.m_suppressed

    /// Огибающая того, что он сейчас произносит: 64 числа от 0 до 1.
    /// Пока её не было, кнопка в баре только меняла цвет, и «говорит» ничем
    /// не отличалось от «завис».
    property var m_wave: []
    readonly property var waveform: root.m_wave
    /// Громкость текущего мгновения — для тех, кому не нужна вся полоса.
    readonly property real level: {
        const w = root.m_wave;
        if (!w || w.length === 0)
            return 0;
        let peak = 0;
        for (let i = 0; i < w.length; i++)
            if (w[i] > peak) peak = w[i];
        return peak;
    }

    Process {
        id: proc
        stdinEnabled: true
        command: [ProcessHelper.WRAPPER_PATH, "python3", "-u", root.daemon]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => root.handleLine(String(line))
        }

        stderr: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const text = String(line).trim();
                if (text.length > 0)
                    console.log("[companion:stderr]", text);
            }
        }

        onExited: (code) => {
            root.m_state = "idle";
            root.m_wave = [];
            root.m_ptt = false;
            root.m_pendingTalk = false;
            root.m_startedByTalk = false;
            // 15 — наш собственный сигнал при выключении, это не ошибка.
            if (code !== 0 && code !== 15)
                root.m_error = "собеседник завершился с кодом " + code;
        }
    }

    function handleLine(line: string): void {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            // Демон мог напечатать своё в stdout — записать и жить дальше.
            console.log("[companion] неразобранная строка:", line);
            return;
        }
        if (!msg || typeof msg !== "object")
            return;

        switch (String(msg.event || "")) {
        case "ready":
            root.m_error = "";
            root.m_voice = String(msg.voice || "");
            root.m_ptt = false;          // демон поднялся заново, режим сброшен
            if (root.m_startedByTalk) {
                root.m_startedByTalk = false;
                root.m_ptt = true;
                root.send({ cmd: "ptt", on: true });
            }
            if (root.m_pendingTalk) {
                root.m_pendingTalk = false;
                root.talk(true);
            }
            break;
        case "mode":
            root.m_ptt = Boolean(msg.ptt);
            break;
        case "state":
            root.m_state = String(msg.value || "idle");
            break;
        case "heard":
            root.m_heard = String(msg.text || "");
            break;
        case "said":
            root.m_said = String(msg.text || "");
            break;
        case "wave":
            root.m_wave = Array.isArray(msg.samples) ? msg.samples : [];
            break;
        case "mic":
            root.m_sent = Number(msg.sent || 0);
            root.m_suppressed = Number(msg.suppressed || 0);
            break;
        case "did":
            // Что он сделал руками, а не сказал: видно в журнале, потому что
            // на экране это уже произошло само.
            console.log("[companion] сделал:", msg.tool, "->", msg.result);
            break;
        case "error":
            root.m_error = String(msg.message || "");
            break;
        case "bye":
            root.m_state = "idle";
            break;
        }
    }

    function send(command: var): void {
        if (proc.running)
            proc.write(JSON.stringify(command) + "\n");
    }

    function start(): void {
        if (proc.running)
            return;
        root.m_error = "";
        root.m_state = "starting";
        proc.running = true;
    }

    function stop(): void {
        // Гасим и своего, и любого чужого.
        //
        // Демона можно запустить из терминала — и тогда кнопка до него не
        // достаёт: она знает только про своего ребёнка. У человека при этом
        // микрофон слушает, а выключить его нечем; я сам себя на этом и
        // поймал. Микрофон, который не выключается кнопкой «выключить», —
        // не мелочь, поэтому здесь метём всех.
        if (proc.running) {
            // Сначала по-хорошему: демону надо закрыть сокет и погасить
            // воспроизведение, иначе последняя фраза доиграет в пустоту.
            root.send({ cmd: "stop" });
        }
        stopTimer.restart();
    }

    /// Смести беспризорных: тех, кого запустили мимо оболочки.
    ///
    /// Не pkill по подстроке. Она ловит всех, у кого имя файла просто
    /// встретилось в командной строке, — терминал, редактор, чужой скрипт.
    /// Проверено больно: такой pkill убил оболочку, в которой я его и
    /// запустил. Здесь смотрим на устройство процесса: питон, а имя файла —
    /// его довод, а не кусок текста.
    readonly property string sweepScript:
        "import os, pathlib, signal\n"
        + "for d in pathlib.Path('/proc').iterdir():\n"
        + "    if not d.name.isdigit(): continue\n"
        + "    try: parts = [p.decode('utf-8','replace') for p in (d/'cmdline').read_bytes().split(b'\\0') if p]\n"
        + "    except OSError: continue\n"
        + "    if not parts: continue\n"
        + "    if 'python' in os.path.basename(parts[0]) and any(a.endswith('companion.py') for a in parts[1:]):\n"
        + "        try: os.kill(int(d.name), signal.SIGTERM)\n"
        + "        except ProcessLookupError: pass\n"

    Process {
        id: sweep
        command: ["python3", "-c", root.sweepScript]
    }

    Timer {
        id: stopTimer
        interval: 1500
        onTriggered: {
            proc.running = false;
            sweep.running = false;
            sweep.running = true;
        }
    }

    function toggle(): void {
        // Если работает чужой — гасим его, а не поднимаем второго поверх:
        // два слушателя на один микрофон отвечают хором.
        if (proc.running || root.m_strayRunning)
            root.stop();
        else
            root.start();
    }

    /// Работает ли демон, запущенный мимо нас. Проверяется по требованию, а
    /// не опросом каждую секунду: лишний процесс раз в секунду ради этого —
    /// плохая плата.
    property bool m_strayRunning: false

    Process {
        id: strayCheck
        command: ["python3", "-c",
            "import os, pathlib\n"
            + "n = 0\n"
            + "for d in pathlib.Path('/proc').iterdir():\n"
            + "    if not d.name.isdigit(): continue\n"
            + "    try: parts = [p.decode('utf-8','replace') for p in (d/'cmdline').read_bytes().split(b'\\0') if p]\n"
            + "    except OSError: continue\n"
            + "    if parts and 'python' in os.path.basename(parts[0]) and any(a.endswith('companion.py') for a in parts[1:]): n += 1\n"
            + "print(n)\n"]
        stdout: StdioCollector {
            onStreamFinished: root.m_strayRunning = Number(text.trim()) > 0
        }
    }

    function refreshStray(): void {
        strayCheck.running = false;
        strayCheck.running = true;
    }

    /// Сказать ему текстом. Нужно и само по себе — когда говорить нельзя, —
    /// и чтобы проверить его, не произнося ни слова.
    function say(text: string): void {
        if (String(text).trim().length > 0)
            root.send({ cmd: "say", text: String(text) });
    }

    /// Заткнуть на полуслове, не выключая слух.
    function hush(): void {
        root.send({ cmd: "hush" });
    }

    function setMuted(muted: bool): void {
        root.send({ cmd: muted ? "mute" : "unmute" });
    }

    /// Какой голос у него сейчас. Приходит от демона при готовности: он
    /// решает сам, потому что неизвестное имя сервер отвергает, и знать об
    /// этом надо тому, кто соединяется.
    property string m_voice: ""
    readonly property string voice: root.m_voice
    readonly property var voices: [
        "Achernar", "Achird", "Algenib", "Algieba", "Alnilam", "Aoede", "Autonoe",
        "Callirrhoe", "Charon", "Despina", "Enceladus", "Erinome", "Fenrir",
        "Gacrux", "Iapetus", "Kore", "Laomedeia", "Leda", "Orus", "Puck",
        "Pulcherrima", "Rasalgethi", "Sadachbia", "Sadaltager", "Schedar",
        "Sulafat", "Umbriel", "Vindemiatrix", "Zephyr", "Zubenelgenubi"
    ]

    /// Сменить голос. Голос задаётся при открытии сессии, поэтому если он
    /// сейчас говорит — поднимаем заново, иначе смена не наступит вовсе, а
    /// человек будет думать, что нажал впустую.
    function setVoice(name: string): void {
        const wanted = String(name).trim();
        if (root.voices.indexOf(wanted) < 0)
            return;
        voiceWrite.command = ["bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "voice", root.voiceFile, wanted];
        voiceWrite.running = true;
    }

    readonly property string voiceFile: Quickshell.env("HOME")
        + "/.config/quasar-companion/voice"

    Process {
        id: voiceWrite
        onExited: (code) => {
            if (code !== 0) {
                root.m_error = "не вышло записать голос";
                return;
            }
            if (proc.running) {
                root.m_wasRunning = true;
                root.stop();
                revive.restart();
            }
        }
    }

    property bool m_wasRunning: false

    Timer {
        id: revive
        // Ждём, пока прежний закроет звук и сокет: два демона на один
        // микрофон отвечают хором, это уже проверено.
        interval: 1800
        onTriggered: {
            if (root.m_wasRunning) {
                root.m_wasRunning = false;
                root.start();
            }
        }
    }

    /// Режим кнопки: слушать только пока она зажата. Иначе перебить его
    /// голосом нечем — на время его реплики микрофон закрыт от своего эха.
    function setPtt(on: bool): void {
        root.send({ cmd: "ptt", on: on });
    }

    /// Кнопка зажата или отпущена. Вешается на bind и bindr в Hyprland, а не
    /// на перехват клавиатуры: на Wayland глобальный слушатель требует
    /// доступа к evdev, а компоситор про нажатия и так знает.
    ///
    /// Зажатие при выключенном собеседнике поднимает его. Иначе клавиша
    /// молчит: команда уходит в процесс, которого нет, и снаружи это ничем
    /// не отличается от сломанного бинда — на этом я и попался.
    function talk(held: bool): void {
        if (held && !proc.running) {
            root.m_pendingTalk = true;
            root.m_startedByTalk = true;
            root.start();
            return;
        }
        // Отпустили, пока он ещё поднимался, — отложенное зажатие отменяем.
        //
        // Без этого получался залипший микрофон: отпускание уходило в трубу
        // раньше, чем демон успевал прочитать хоть что-то, а потом по
        // готовности доигрывалось зажатие — и снимать его было уже нечем.
        // Замерено на живом: отправлено 1050 кусков, придержано 0, и ответа
        // нет вовсе, потому что конца реплики сервер так и не видит.
        if (!held && root.m_pendingTalk) {
            // Отменяем только само зажатие. Режим кнопки при этом остаётся:
            // взялись за эту клавишу — значит говорить собираетесь ею, и
            // поднимать собеседника с открытым микрофоном ни к чему.
            root.m_pendingTalk = false;
            return;
        }
        // Первое же зажатие переводит в режим кнопки. Демон стартует в режиме
        // постоянного слуха, и без этого talk ему ничего не говорит: он
        // смотрит на кнопку, только когда режим включён.
        if (held && !root.m_ptt) {
            root.m_ptt = true;
            root.send({ cmd: "ptt", on: true });
        }
        root.send({ cmd: "talk", held: held });
    }

    /// Зажали, пока он поднимался. Доигрываем, как только он готов.
    property bool m_pendingTalk: false
    /// Подняли его именно этой клавишей — значит режим кнопки, даже если
    /// зажатие успели отпустить до готовности.
    property bool m_startedByTalk: false
    /// В режиме кнопки он или слушает всё время.
    property bool m_ptt: false
    readonly property bool pushToTalk: root.m_ptt
}
