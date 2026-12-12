pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * NewsService.qml — ленты для вкладки «Лента» левой шторки.
 *
 * Добычей занимается scripts/news-fetch.py: один процесс на все источники,
 * его можно запустить руками, когда лента молчит. Он же пишет кэш в
 * ~/.cache/quasar/news.json, и при старте оболочки лента берётся оттуда —
 * открыть шторку и увидеть пустоту, пока идёт сеть, было бы хуже, чем увидеть
 * вчерашнее.
 *
 * В фоне ничего не качается: только когда ленту действительно смотрят и
 * данные старше двадцати минут. Реддит без ключа пускает редко, и частые
 * запросы кончаются 429 для всех трёх сабреддитов разом.
 */
Singleton {
    id: root

    /// Порядок вкладок и их подписи. id совпадают с ключами news-fetch.py.
    readonly property var catalog: [
        { id: "arch",      icon: "campaign" },
        { id: "forum",     icon: "forum" },
        { id: "archlinux", icon: "tag" },
        { id: "unixporn",  icon: "palette" },
        { id: "hyprland",  icon: "water_drop" },
        { id: "phoronix",  icon: "memory" },
        { id: "hn",        icon: "local_fire_department" }
    ]

    readonly property var sources: root.m_sources
    readonly property int fetched: root.m_fetched
    readonly property bool loading: fetch.running

    property var m_sources: ({})
    property int m_fetched: 0

    /// Последняя новость Arch, которую человек уже видел. Сравнивается с
    /// самой свежей, чтобы подсветить вкладку, пока новое не прочитано: в
    /// новостях Arch пишут про ручное вмешательство перед обновлением, и
    /// пропустить такое дороже, чем любой пост с реддита.
    property int m_seenArch: 0
    readonly property bool archUnread: {
        const list = root.items("arch");
        return list.length > 0 && list[0].time > root.m_seenArch;
    }

    function items(id: string): var {
        const src = root.m_sources[id];
        return src && src.items ? src.items : [];
    }

    function isStale(id: string): bool {
        const src = root.m_sources[id];
        return Boolean(src && src.stale);
    }

    function markArchSeen(): void {
        const list = root.items("arch");
        if (list.length === 0 || list[0].time <= root.m_seenArch)
            return;
        root.m_seenArch = list[0].time;
        seenFile.setText(String(root.m_seenArch));
    }

    /// Качает, если данные старше двадцати минут. force — по кнопке.
    function refresh(force: bool): void {
        if (fetch.running)
            return;
        const age = Date.now() / 1000 - root.m_fetched;
        if (!force && age < 20 * 60)
            return;
        fetch.running = true;
    }

    function apply(raw: string): void {
        try {
            const data = JSON.parse(raw);
            root.m_sources = data.sources || {};
            root.m_fetched = Number(data.fetched) || 0;
        } catch (e) {
            // Битый ответ не должен стирать то, что уже показано.
        }
    }

    /// «5 мин», «3 ч», «2 д» — с локализацией через LocaleService
    function ago(unix: int): string {
        if (!unix)
            return "";
        const s = Math.max(0, Date.now() / 1000 - unix);
        if (s < 60) return LocaleService.t("feed.now", "now");
        if (s < 3600) return Math.floor(s / 60) + " " + LocaleService.t("feed.min", "m");
        if (s < 86400) return Math.floor(s / 3600) + " " + LocaleService.t("feed.h", "h");
        return Math.floor(s / 86400) + " " + LocaleService.t("feed.d", "d");
    }

    Process {
        id: fetch
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/news-fetch.py"]
        stdout: StdioCollector {
            onStreamFinished: root.apply(this.text)
        }
    }

    FileView {
        id: cache
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + cache.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + cache.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.cache/quasar/news.json"
        onLoaded: {
            if (root.m_fetched === 0)
                root.apply(cache.text());
        }
    }

    FileView {
        id: seenFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + seenFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + seenFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.cache/quasar/news-arch-seen"
        onLoaded: root.m_seenArch = parseInt(String(seenFile.text()).trim(), 10) || 0
    }
}
