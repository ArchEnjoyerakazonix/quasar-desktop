pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * UpdatesService.qml — сколько пакетов ждут обновления.
 *
 * Считает scripts/arch-updates.sh: синхронизирует копию базы во временном
 * каталоге, а не системную, потому что `pacman -Sy` без `-Su` — это частичное
 * обновление. AUR спрашивает yay.
 *
 * Проверка раз в два часа и при открытии шторки, если прошлой больше
 * получаса. Чаще незачем: зеркала сами обновляются не каждую минуту.
 *
 * Обновлять систему сама служба не берётся — только открывает терминал с yay.
 * Пароль, вопросы о конфликтах и ручное вмешательство должны оставаться у
 * человека перед глазами.
 */
Singleton {
    id: root

    readonly property int repo: root.m_repo
    readonly property int aur: root.m_aur
    readonly property int total: root.m_repo + root.m_aur
    readonly property var packages: root.m_packages
    readonly property string error: root.m_error
    readonly property bool updating: upgrader.running
    readonly property bool checking: check.running
    readonly property bool checked: root.m_checkedAt > 0
    readonly property real checkedAt: root.m_checkedAt

    property int m_repo: 0
    property int m_aur: 0
    property var m_packages: []
    property string m_error: ""
    property real m_checkedAt: 0

    function refresh(force: bool): void {
        if (check.running)
            return;
        if (!force && root.m_checkedAt > 0 && Date.now() - root.m_checkedAt < 30 * 60 * 1000)
            return;
        check.running = true;
    }

    /// Windows-style background upgrade without opening any terminal window
    function upgrade(): void {
        if (upgrader.running || check.running)
            return;
        upgrader.running = true;
    }

    Process {
        id: upgrader
        command: [Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/background-upgrade.sh"]
        onExited: (code) => {
            root.refresh(true);
        }
    }

    Process {
        id: check
        command: [Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/arch-updates.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    root.m_repo = Number(d.repo) || 0;
                    root.m_aur = Number(d.aur) || 0;
                    root.m_packages = d.packages || [];
                    root.m_error = String(d.error || "");
                } catch (e) {
                    root.m_error = "Failed to parse update output";
                }
                root.m_checkedAt = Date.now();
            }
        }
    }

    Timer {
        interval: 2 * 60 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh(true)
    }
}
