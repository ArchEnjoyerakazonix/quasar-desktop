pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "."
import "ProcessHelper.js" as ProcessHelper

/**
 * GestureService.qml — жесты с веб-камеры.
 *
 * Разбор кадров ведёт отдельный процесс: разметка кисти — это mediapipe и
 * numpy, не QML. Отсюда им управляют и показывают, что он видит. Разговор —
 * построчным JSON через stdio, как у компаньона.
 *
 * Процесс поднимается только по требованию. Камера — не то, что включают без
 * спроса, и в отличие от микрофона её включение не всегда видно по индикатору.
 */
Singleton {
    id: root

    readonly property string daemon: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share"))
        + "/quasar/quasar-gestures/gestures.py"
    readonly property string python: Quickshell.env("QUASAR_GESTURES_PYTHON") || "python3"

    /// idle | watching | paused
    readonly property string state: root.m_state
    readonly property bool running: proc.running
    readonly property bool watching: root.m_state === "watching"
    readonly property string lastGesture: root.m_gesture
    readonly property string lastAction: root.m_action
    readonly property string lastError: root.m_error

    property string m_state: "idle"
    property string m_gesture: ""
    property string m_action: ""
    property string m_error: ""

    Process {
        id: proc
        stdinEnabled: true
        command: [ProcessHelper.WRAPPER_PATH, root.python, "-u", root.daemon]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => root.handleLine(String(line))
        }

        stderr: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const text = String(line).trim();
                // mediapipe многословен на старте: сыплет своими W0000 и
                // INFO. В журнал оболочки это не нужно, ошибки демон
                // присылает событием error.
                if (text.length > 0 && !/^[WIE]\d{4}|^INFO|WARNING/.test(text))
                    console.log("[gestures:stderr]", text);
            }
        }

        onExited: (code) => {
            root.m_state = "idle";
            root.m_gesture = "";
            if (code !== 0 && code !== 15)
                root.m_error = "жесты завершились с кодом " + code;
        }
    }

    function handleLine(line: string): void {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            console.log("[gestures] неразобранная строка:", line);
            return;
        }
        if (!msg || typeof msg !== "object")
            return;

        switch (String(msg.event || "")) {
        case "ready":
            root.m_error = "";
            break;
        case "state":
            root.m_state = String(msg.value || "idle");
            break;
        case "gesture":
            root.m_gesture = String(msg.name || "");
            root.m_action = String(msg.action || "");
            // Что сделала рука — в журнал: на экране действие уже произошло,
            // но связать его с жестом иначе нечем.
            console.log("[gestures]", msg.name, "->", msg.action);
            break;
        case "error":
            root.m_error = String(msg.text || "");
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
        if (proc.running)
            root.send({ cmd: "stop" });
        stopTimer.restart();
    }

    /// Пауза, а не остановка: камера остаётся открытой, кадры не разбираются.
    /// Нужна, когда руки заняты и махать в кадре будут не нарочно.
    function setPaused(paused: bool): void {
        root.send({ cmd: paused ? "pause" : "resume" });
    }

    function toggle(): void {
        if (proc.running)
            root.stop();
        else
            root.start();
    }

    Timer {
        id: stopTimer
        // Демону дают закрыть камеру самому: вырванная из рук V4L2 иногда
        // остаётся занятой до перезагрузки модуля.
        interval: 1200
        onTriggered: proc.running = false
    }
}
