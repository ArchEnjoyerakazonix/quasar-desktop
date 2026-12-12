pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * DesktopToggles.qml — переключатели рабочего стола, общие для всех панелей.
 *
 * Ночной свет, бодрствование и тема жили внутри быстрой панели справа
 * локальными функциями. Пока панель была одна, это работало; со второй
 * получилось бы две реализации одного тумблера — а они разъезжаются, и потом
 * неделю ищешь, почему ночной свет включается в одном месте и не выключается
 * в другом. Весь сегодняшний день был про такие расхождения.
 *
 * Состояние спрашивается у системы, а не запоминается: hyprsunset и hypridle
 * можно запустить и убить мимо нас, и тумблер обязан это показывать. Но
 * спрашивается по случаю — при подъёме и после каждого переключения, — а не
 * опросом по таймеру: сто запусков pgrep в минуту ради двух флажков не стоят
 * ни одной секунды.
 */
Singleton {
    id: root

    readonly property bool nightLight: root.m_nightLight
    readonly property bool keepAwake: root.m_keepAwake

    property bool m_nightLight: false
    property bool m_keepAwake: false

    function init(): void {
        root.refresh();
    }

    function refresh(): void {
        if (!probe.running)
            probe.running = true;
    }

    function toggleNightLight(): void {
        act.command = root.m_nightLight
            ? ["sh", "-c", "pkill -x hyprsunset"]
            : ["sh", "-c", "setsid -f hyprsunset -t 4000 >/dev/null 2>&1"];
        act.running = true;
    }

    /// Бодрствование гасит демона простоя, а не правит его настройки: вернуть
    /// его потом надо ровно таким, каким он был у человека.
    function toggleKeepAwake(): void {
        act.command = root.m_keepAwake
            ? ["sh", "-c", "setsid -f hypridle >/dev/null 2>&1"]
            : ["sh", "-c", "pkill -x hypridle"];
        act.running = true;
    }

    /// Тема пишется в settings.json, а не в свойство: её читают и оболочка, и
    /// приложение настроек, и договориться им больше негде.
    function toggleTheme(): void {
        const next = AppearanceService.colorScheme === "light" ? "dark" : "light";
        theme.command = [
            "python3", "-c",
            "import json, os; p = os.path.expanduser('~/.config/quasar/settings.json'); "
            + "data = json.load(open(p)) if os.path.exists(p) else {}; "
            + "data.setdefault('appearance', {})['colorScheme'] = '" + next + "'; "
            + "open(p, 'w').write(json.dumps(data, indent=2))"
        ];
        theme.running = true;
    }

    Process {
        id: probe
        command: ["sh", "-c",
                  "pgrep -x hyprsunset >/dev/null && echo sunset; "
                  + "pgrep -x hypridle >/dev/null && echo idle; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = String(this.text);
                root.m_nightLight = seen.indexOf("sunset") >= 0;
                // Бодрствование — это ОТСУТСТВИЕ демона простоя.
                root.m_keepAwake = seen.indexOf("idle") < 0;
            }
        }
    }

    Process {
        id: act
        onExited: root.refresh()
    }

    Process { id: theme }

    Component.onCompleted: root.init()
}
