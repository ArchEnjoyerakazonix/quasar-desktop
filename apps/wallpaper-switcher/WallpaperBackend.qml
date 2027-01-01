import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: backend

    property var allWallpapers: []
    property var wallpapers: []
    property var activeWallpaper: null
    property var auditionWallpaper: null
    property int initialIndex: 0
    property bool isLoading: false
    property bool isLiquidGlass: false
    property bool isDarkScheme: true
    signal targetIndexApplied(int index)

    FileView {
        id: desktopSettingsFile
        path: Quickshell.env("HOME") + "/.config/quasar/settings.json"
        watchChanges: true
        preload: true
        onFileChanged: desktopSettingsFile.reload()
        onTextChanged: backend.reloadDesktopTheme()
        Component.onCompleted: backend.reloadDesktopTheme()
    }

    function reloadDesktopTheme() {
        try {
            const raw = desktopSettingsFile.text();
            if (!raw || raw.trim().length === 0) return;
            const d = JSON.parse(raw);
            const app = d.appearance || {};
            backend.isLiquidGlass = (app.theme === "liquid-glass");
            backend.isDarkScheme = (app.colorScheme !== "light");
        } catch (e) {}
    }

    // Две независимые оси, а не одна.
    //
    // Раньше это была одна строка "all | recent | video", где video — тип
    // файла, а recent — порядок. Спросить "свежие видео" было нельзя: выбор
    // одного сбрасывал другое.
    property string typeFilter: "all"   // "all" | "image" | "video"
    property bool newestFirst: false
    /// Ключ корзины цвета ("red", "mono", ...), не hex.
    property string colorFilter: ""
    property string searchQuery: ""

    readonly property int totalCount: backend.allWallpapers ? backend.allWallpapers.length : 0
    /// Сколько обоев стоит за каждой точкой палитры при текущих прочих
    /// условиях. Считается без учёта самого цветового отбора — иначе, выбрав
    /// синий, вы бы видели ноль у всех остальных точек.
    property var colorCounts: ({})

    function clearFilters() {
        backend.typeFilter = "all";
        backend.newestFirst = false;
        backend.colorFilter = "";
        backend.searchQuery = "";
    }

    readonly property string scannerScript: Quickshell.env("HOME") + "/Projects/wallpaper-hub/qml-switcher/scan.py"
    readonly property string switchwallScript: Quickshell.env("HOME") + "/.config/quickshell/ii/scripts/colors/switchwall.sh"

    Process {
        id: scanProcess
        command: ["python3", backend.scannerScript]
        running: false

        stdout: SplitParser {
            onRead: data => {
                try {
                    const parsed = JSON.parse(data);
                    if (Array.isArray(parsed) && parsed.length > 0) {
                        backend.allWallpapers = parsed;
                        backend.recomputeFiltered();
                    }
                } catch (e) {
                    console.warn("[QuickSwitcher QML] Scan parse error:", e);
                }
                backend.isLoading = false;
            }
        }

        onExited: (code, status) => {
            backend.isLoading = false;
        }
    }

    function recomputeFiltered(preferredIdx) {
        if (!backend.allWallpapers || backend.allWallpapers.length === 0) {
            backend.wallpapers = [];
            backend.initialIndex = 0;
            backend.auditionWallpaper = null;
            return;
        }

        let list = [...backend.allWallpapers];

        // 1. Тип
        if (backend.typeFilter === "video") {
            list = list.filter(item => item.isVideo === true);
        } else if (backend.typeFilter === "image") {
            list = list.filter(item => item.isVideo !== true);
        }

        // 2. Поиск по имени
        if (backend.searchQuery && backend.searchQuery.trim().length > 0) {
            const q = backend.searchQuery.trim().toLowerCase();
            list = list.filter(item => {
                return (item.title && item.title.toLowerCase().includes(q)) ||
                       (item.filename && item.filename.toLowerCase().includes(q));
            });
        }

        // 3. Счётчики по точкам палитры — по тому, что осталось после типа и
        // поиска, но до самого цветового отбора.
        const counts = {};
        for (let i = 0; i < list.length; ++i) {
            const k = list[i].colorKey;
            if (k) counts[k] = (counts[k] || 0) + 1;
        }
        backend.colorCounts = counts;

        // 4. Цвет
        if (backend.colorFilter && backend.colorFilter.length > 0) {
            list = list.filter(item => item.colorKey === backend.colorFilter);
        }

        // 5. Порядок — ось, независимая от всего перечисленного выше.
        if (backend.newestFirst) {
            list.sort((a, b) => (b.mtime || 0) - (a.mtime || 0));
        }

        backend.wallpapers = list;
        if (list.length > 0) {
            let nextIdx = -1;
            // Preserve user's focused wallpaper across stream updates
            if (backend.auditionWallpaper) {
                const targetP = backend.auditionWallpaper.path;
                const targetF = backend.auditionWallpaper.filename;
                nextIdx = list.findIndex(item => item.path === targetP || (targetF && item.filename === targetF));
            }
            // If item was deleted, focus successor at preferredIdx (or clamp to last)
            if (nextIdx < 0 && typeof preferredIdx === "number" && preferredIdx >= 0) {
                nextIdx = Math.min(preferredIdx, list.length - 1);
            }
            if (nextIdx < 0) {
                const currIdx = list.findIndex(item => item.isCurrent);
                nextIdx = currIdx >= 0 ? currIdx : 0;
            }
            backend.initialIndex = nextIdx;
            backend.auditionWallpaper = list[nextIdx];
            backend.targetIndexApplied(nextIdx);
        }
    }

    onTypeFilterChanged: recomputeFiltered()
    onNewestFirstChanged: recomputeFiltered()
    onColorFilterChanged: recomputeFiltered()
    onSearchQueryChanged: recomputeFiltered()

    function shuffle() {
        if (backend.wallpapers.length === 0) return;
        const randIdx = Math.floor(Math.random() * backend.wallpapers.length);
        backend.auditionWallpaper = backend.wallpapers[randIdx];
        return randIdx;
    }

    function refresh() {
        if (scanProcess.running) return;
        backend.isLoading = true;
        scanProcess.running = true;
    }

    function apply(item) {
        if (!item || !item.path) return;
        backend.activeWallpaper = item;

        const path = item.path;
        const isVideo = item.isVideo;

        if (isVideo) {
            // Terminate previous player and launch mpvpaper in sequence to avoid race conditions
            Quickshell.execDetached([
                "sh", "-c",
                "pkill -TERM -x -u \"$(id -u)\" -- mpvpaper 2>/dev/null; sleep 0.05; exec mpvpaper -o 'no-audio loop hwdec=auto scale=bilinear interpolation=no load-scripts=no' '*' \"$1\"",
                "quickswitcher_video",
                path
            ]);
        } else {
            // Terminate mpvpaper before setting swww so video doesn't block the new image
            Quickshell.execDetached([
                "sh", "-c",
                "pkill -TERM -x -u \"$(id -u)\" -- mpvpaper 2>/dev/null; exec swww img --transition-type outer --transition-pos center --transition-duration 0.8 \"$1\"",
                "quickswitcher_static",
                path
            ]);
        }

        // Сказать оболочке, что обои сменились.
        //
        // Без этого переключатель менял картинку молча: quasar следит за
        // wallpaper-daemon/config/current.conf, а сюда его никто не писал —
        // это делает только Electron-переключатель (wallpaperAdapter.js:100).
        // Поэтому цвета подхватывались лишь тогда, когда обои применяли в
        // обход этого окна, и выглядело это как «динамическая адаптация
        // работает через раз».
        //
        // Пишем путь, а не палитру: оболочка сама спросит у демона, что
        // сейчас на экране, и для видео сама вытащит кадр.
        Quickshell.execDetached([
            "sh", "-c",
            "d=\"$HOME/.config/hypr/wallpaper-daemon/config\"; " +
            "mkdir -p \"$d\" && printf '%s\\n' \"$1\" > \"$d/current.conf\"",
            "quickswitcher_notify",
            path
        ]);

        // Auto-recolor UI via Matugen / switchwall.sh
        Quickshell.execDetached(["bash", backend.switchwallScript, path]);
    }

    Timer {
        id: refreshTimer
        interval: 500
        repeat: false
        onTriggered: backend.refresh()
    }

    function renameWallpaper(item, newName) {
        if (!item || !item.path || !newName) return;
        const oldPath = item.path;
        let cleanBase = newName.trim();
        if (!cleanBase) return;

        const ext = item.ext || "";
        let newFilename = cleanBase;
        if (ext && !newFilename.toLowerCase().endsWith(ext.toLowerCase())) {
            newFilename += ext;
        }

        const lastSlash = oldPath.lastIndexOf("/");
        if (lastSlash === -1) return;
        const dir = oldPath.substring(0, lastSlash);
        const newPath = dir + "/" + newFilename;
        if (newPath === oldPath) return;

        // Optimistically update item in local allWallpapers
        if (backend.allWallpapers && Array.isArray(backend.allWallpapers)) {
            const updated = backend.allWallpapers.map(w => {
                if (w.path === oldPath) {
                    const cloned = Object.assign({}, w);
                    cloned.path = newPath;
                    cloned.filename = newFilename;
                    cloned.title = cleanBase.toUpperCase();
                    return cloned;
                }
                return w;
            });
            backend.allWallpapers = updated;
            if (backend.auditionWallpaper && backend.auditionWallpaper.path === oldPath) {
                backend.auditionWallpaper.path = newPath;
                backend.auditionWallpaper.filename = newFilename;
                backend.auditionWallpaper.title = cleanBase.toUpperCase();
            }
            backend.recomputeFiltered();
        }

        // Run rename and clear cache
        Quickshell.execDetached([
            "python3", "-c",
            "import os, sys, pathlib; " +
            "src, dst = sys.argv[1], sys.argv[2]; " +
            "try: os.rename(src, dst)\nexcept Exception as e: print(e); " +
            "c = pathlib.Path.home() / '.cache/quickswitcher-thumbs/index.json'; " +
            "try: c.unlink(missing_ok=True)\nexcept: pass",
            oldPath, newPath
        ]);
        refreshTimer.restart();
    }

    function deleteWallpaper(item) {
        if (!item || !item.path) return;
        let targetPath = String(item.path);
        if (targetPath.startsWith("file://")) {
            targetPath = targetPath.substring(7);
        }
        try { targetPath = decodeURIComponent(targetPath); } catch (e) {}

        const targetFilename = item.filename || "";

        // Track current position in filtered wallpapers before deleting
        let deletedIdx = -1;
        let successorItem = null;
        if (backend.wallpapers && Array.isArray(backend.wallpapers)) {
            deletedIdx = backend.wallpapers.findIndex(w => {
                let wp = String(w.path);
                if (wp.startsWith("file://")) wp = wp.substring(7);
                try { wp = decodeURIComponent(wp); } catch (e) {}
                return wp === targetPath || (targetFilename && w.filename === targetFilename);
            });
            if (deletedIdx >= 0) {
                if (deletedIdx + 1 < backend.wallpapers.length) {
                    successorItem = backend.wallpapers[deletedIdx + 1];
                } else if (deletedIdx - 1 >= 0) {
                    successorItem = backend.wallpapers[deletedIdx - 1];
                }
            }
        }

        // Optimistically remove from allWallpapers immediately
        if (backend.allWallpapers && Array.isArray(backend.allWallpapers)) {
            backend.allWallpapers = backend.allWallpapers.filter(w => {
                let wp = String(w.path);
                if (wp.startsWith("file://")) wp = wp.substring(7);
                try { wp = decodeURIComponent(wp); } catch (e) {}
                return wp !== targetPath && (!targetFilename || w.filename !== targetFilename);
            });
            backend.auditionWallpaper = successorItem;
            backend.recomputeFiltered(deletedIdx);
        }

        // Delete real file, remove thumbnail, update index.json atomically, and notify user
        Quickshell.execDetached([
            "python3", "-c",
            "import os, sys, json, pathlib, urllib.parse, subprocess\n" +
            "p = sys.argv[1]\n" +
            "if p.startswith('file://'): p = p[7:]\n" +
            "p = urllib.parse.unquote(p)\n" +
            "rp = os.path.realpath(p)\n" +
            "deleted = False\n" +
            "for target in set([p, rp]):\n" +
            "    try:\n" +
            "        if os.path.islink(target):\n" +
            "            os.unlink(target)\n" +
            "            deleted = True\n" +
            "        elif os.path.exists(target):\n" +
            "            os.remove(target)\n" +
            "            deleted = True\n" +
            "    except Exception as e:\n" +
            "        print('Error deleting file:', target, e)\n" +
            "thumb_dir = pathlib.Path.home() / '.cache/quickswitcher-thumbs'\n" +
            "fname = os.path.basename(p)\n" +
            "for t in thumb_dir.glob('*'):\n" +
            "    if fname in t.name:\n" +
            "        try: t.unlink(missing_ok=True)\n" +
            "        except Exception: pass\n" +
            "subprocess.run(['notify-send', '-a', 'Wallpaper Hub', 'Wallpaper Deleted', fname], check=False)\n" +
            "idx_path = thumb_dir / 'index.json'\n" +
            "if idx_path.exists():\n" +
            "    try:\n" +
            "        data = json.loads(idx_path.read_text(encoding='utf-8'))\n" +
            "        if isinstance(data, list):\n" +
            "            targets = set([p, rp, 'file://' + p, 'file://' + rp, sys.argv[1]])\n" +
            "            filtered = [it for it in data if it.get('path') not in targets and it.get('filename') != fname]\n" +
            "            tmp = idx_path.with_suffix(f'.tmp.{os.getpid()}.json')\n" +
            "            tmp.write_text(json.dumps(filtered), encoding='utf-8')\n" +
            "            os.replace(tmp, idx_path)\n" +
            "    except Exception as e:\n" +
            "        print('Error updating index.json:', e)\n",
            targetPath
        ]);
        refreshTimer.restart();
    }


    Component.onCompleted: {
        refresh();
    }
}

