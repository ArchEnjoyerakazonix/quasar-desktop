pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"
import "../widgets"

/**
 * WebDrawerCard.qml — Компактная панель управления веб-отсеком и Zen Browser.
 * Полностью соответствует концепт-макету:
 * - Поисковая строка
 * - Quick Links (чистые кубики с векторными SVG-иконками)
 * - Recent & Open Tabs (интерактивный список вкладок с кнопками закрытия)
 * - Network & Speed (монитор пинга и неоновая волна сети)
 */
Item {
    id: root

    component WebActionButton: Button {
        id: btn
        Layout.fillWidth: true
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium

        contentItem: Text {
            text: btn.text
            color: btn.enabled ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant
            font: btn.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            implicitHeight: 34
            radius: 10
            color: Qt.alpha(AppearanceService.colOnSurface, btn.hovered || btn.down ? 0.13 : 0.07)
            border.width: btn.visualFocus ? 1 : 0
            border.color: AppearanceService.colPrimary
        }
    }

    property bool active: false
    property int currentWidth: 700

    onActiveChanged: {
        root.editMode = false;
        if (root.active) {
            if (!tabsProc.running) tabsProc.running = true;
            if (!dlProc.running) dlProc.running = true;
        } else {
            cmdProc.command = [(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-drawer.sh"), "hide"];
            cmdProc.running = true;
        }
    }

    property string activeEngine: "google"

    function performSearch(targetUrl: string): void {
        let url = targetUrl.trim();
        if (url.length === 0) return;
        if (url.startsWith("http://") || url.startsWith("https://") || url.startsWith("about:")) {
            root.openUrl(url);
            return;
        }
        if (url.indexOf(".") > 0 && url.indexOf(" ") < 0) {
            root.openUrl("https://" + url);
            return;
        }

        let fullUrl = "";
        if (root.activeEngine === "duckduckgo") {
            fullUrl = "https://duckduckgo.com/?q=" + encodeURIComponent(url);
        } else if (root.activeEngine === "perplexity") {
            fullUrl = "https://www.perplexity.ai/search?q=" + encodeURIComponent(url);
        } else if (root.activeEngine === "youtube") {
            fullUrl = "https://www.youtube.com/results?search_query=" + encodeURIComponent(url);
        } else {
            fullUrl = "https://www.google.com/search?q=" + encodeURIComponent(url);
        }
        root.openUrl(fullUrl);
    }

    function openUrl(targetUrl: string): void {
        let url = targetUrl.trim();
        if (url.length === 0)
            return;
        if (!url.startsWith("http://") && !url.startsWith("https://") && !url.startsWith("about:")) {
            if (url.indexOf(".") > 0 && url.indexOf(" ") < 0) {
                url = "https://" + url;
            } else {
                url = "https://www.google.com/search?q=" + encodeURIComponent(url);
            }
        }
        cmdProc.command = [(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-drawer.sh"), "open", url, String(root.currentWidth)];
        cmdProc.running = true;
    }

    function openZen(): void {
        Quickshell.execDetached([(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-drawer.sh"), "open", "", String(root.currentWidth)]);
    }

    function closeZen(): void {
        Quickshell.execDetached([(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-drawer.sh"), "close"]);
    }

    function activateTab(tabData: var): void {
        const url = tabData && tabData.url ? tabData.url : "";
        const title = tabData && tabData.title ? tabData.title : "";
        Quickshell.execDetached([
            (Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-drawer.sh"),
            "focus",
            url,
            title,
            String(root.currentWidth)
        ]);
    }

    property bool tabsCollapsed: false
    property bool downloadsCollapsed: false

    // ── Закладки (хранятся в ~/.config/quasar/bookmarks.json) ─────────────
    property var bookmarks: []
    property bool bookmarksLoaded: false
    property bool writingBookmarks: false
    property bool editMode: false

    function getCleanIcon(url: string, label: string): string {
        const u = (url || "").toLowerCase();
        const l = (label || "").toLowerCase();
        const base = "file://" + Quickshell.env("HOME") + "/.config/quickshell/quasar/assets/web_icons/";
        if (u.indexOf("google.com") >= 0 && u.indexOf("translate") < 0 && u.indexOf("notebook") < 0) return base + "google.svg";
        if (u.indexOf("youtube.com") >= 0 || l.indexOf("youtube") >= 0) return base + "youtube.svg";
        if (u.indexOf("github.com") >= 0 || l.indexOf("github") >= 0) return base + "github.svg";
        if (u.indexOf("reddit.com") >= 0 || l.indexOf("reddit") >= 0) return base + "reddit.svg";
        if (u.indexOf("deepseek") >= 0 || l.indexOf("deepseek") >= 0) return base + "deepseek.svg";
        if (u.indexOf("chatgpt") >= 0 || u.indexOf("openai") >= 0 || l.indexOf("chatgpt") >= 0) return base + "chatgpt.svg";
        if (u.indexOf("translate.google") >= 0 || l.indexOf("translate") >= 0) return base + "translate.svg";
        if (u.indexOf("archlinux.org") >= 0 || l.indexOf("arch") >= 0) return base + "arch.svg";
        if (u.indexOf("lichess.org") >= 0 || l.indexOf("lichess") >= 0) return base + "lichess.svg";
        if (u.indexOf("steamrip") >= 0 || u.indexOf("steampowered") >= 0 || l.indexOf("steam") >= 0) return base + "steam.svg";
        if (u.indexOf("roblox") >= 0 || l.indexOf("roblox") >= 0) return base + "roblox.svg";
        if (u.indexOf("mangadex") >= 0 || l.indexOf("mangadex") >= 0) return base + "mangadex.svg";
        if (u.indexOf("isa.i18.crp.sh") >= 0 || l.indexOf("isa") >= 0 || l.indexOf("ctf") >= 0) return base + "ctf.svg";
        if (u.indexOf("fandom.com") >= 0 || l.indexOf("bleach") >= 0 || l.indexOf("fandom") >= 0) return base + "fandom.svg";
        if (u.indexOf("notebook") >= 0 || l.indexOf("notebook") >= 0) return base + "notebook.svg";
        if (u.indexOf("tumo") >= 0 || l.indexOf("tumo") >= 0) return base + "tumo.svg";
        if (u.indexOf("antigravity") >= 0 || l.indexOf("antigravity") >= 0) return base + "antigravity.svg";
        if (u.indexOf("brave") >= 0 || l.indexOf("brave") >= 0) return base + "brave.svg";
        if (u.indexOf("duckduckgo") >= 0 || l.indexOf("duckduckgo") >= 0) return base + "duckduckgo.svg";
        if (u.indexOf("perplexity") >= 0 || l.indexOf("perplexity") >= 0) return base + "perplexity.svg";
        return "";
    }

    function detectIcon(url: string, name: string): string {
        const u = (url || "").toLowerCase();
        const n = (name || "").toLowerCase();
        if (u.indexOf("lichess") >= 0 || n.indexOf("lichess") >= 0) return "sports_esports";
        if (u.indexOf("steam") >= 0 || n.indexOf("steam") >= 0) return "sports_esports";
        if (u.indexOf("roblox") >= 0 || n.indexOf("roblox") >= 0) return "smart_toy";
        if (u.indexOf("mangadex") >= 0 || n.indexOf("manga") >= 0) return "menu_book";
        if (u.indexOf("isa") >= 0 || n.indexOf("ctf") >= 0) return "security";
        if (u.indexOf("bleach") >= 0 || n.indexOf("fandom") >= 0) return "auto_stories";
        if (u.indexOf("notebook") >= 0 || n.indexOf("notebook") >= 0) return "edit_note";
        if (u.indexOf("tumo") >= 0 || n.indexOf("tumo") >= 0) return "science";
        if (u.indexOf("antigravity") >= 0 || n.indexOf("antigravity") >= 0) return "smart_toy";
        if (u.indexOf("google") >= 0 || n.indexOf("google") >= 0) return "search";
        if (u.indexOf("youtube") >= 0 || n.indexOf("youtube") >= 0) return "smart_display";
        if (u.indexOf("github") >= 0 || n.indexOf("github") >= 0 || u.indexOf("gitlab") >= 0) return "code";
        if (u.indexOf("reddit") >= 0 || n.indexOf("reddit") >= 0) return "forum";
        if (u.indexOf("deepseek") >= 0 || n.indexOf("deepseek") >= 0) return "neurology";
        if (u.indexOf("chatgpt") >= 0 || u.indexOf("claude") >= 0 || u.indexOf("openai") >= 0 || n.indexOf("gpt") >= 0) return "chat";
        if (u.indexOf("translate") >= 0 || n.indexOf("translate") >= 0 || n.indexOf("перевод") >= 0) return "translate";
        if (u.indexOf("wiki") >= 0 || n.indexOf("wiki") >= 0) return "menu_book";
        return "bookmark";
    }

    function loadBookmarks(): void {
        try {
            const raw = bookmarksFile ? bookmarksFile.text() : "";
            if (raw && raw.length > 0) {
                const data = JSON.parse(raw);
                if (Array.isArray(data)) {
                    root.bookmarks = data;
                    root.bookmarksLoaded = true;
                    return;
                }
            }
        } catch (e) {
        }
        if (!root.bookmarksLoaded) {
            root.bookmarks = [
                { label: "Google",   icon: "search",        url: "https://google.com" },
                { label: "YouTube",  icon: "smart_display", url: "https://youtube.com" },
                { label: "GitHub",   icon: "code",          url: "https://github.com" },
                { label: "Reddit",   icon: "forum",         url: "https://reddit.com" },
                { label: "DeepSeek", icon: "neurology",     url: "https://chat.deepseek.com" },
                { label: "ChatGPT",  icon: "chat",          url: "https://chatgpt.com" },
                { label: "Translate",icon: "translate",     url: "https://translate.google.com" },
                { label: "Arch Wiki",icon: "menu_book",     url: "https://wiki.archlinux.org" }
            ];
            root.bookmarksLoaded = true;
        }
    }

    Process { id: bmSaveProc }

    function saveBookmarks(): void {
        root.writingBookmarks = true;
        if (bmSaveProc.running) {
            bmSaveProc.running = false;
        }
        bmSaveProc.command = [
            "python3", "-c",
            "import json, os, sys; "
            + "p = os.path.expanduser('~/.config/quasar/bookmarks.json'); "
            + "os.makedirs(os.path.dirname(p), exist_ok=True); "
            + "data = json.loads(sys.argv[1]); "
            + "with open(p, 'w', encoding='utf-8') as f: json.dump(data, f, indent=2, ensure_ascii=False); ",
            JSON.stringify(root.bookmarks)
        ];
        bmSaveProc.running = true;
        writeSettleTimer.restart();
    }

    Timer {
        id: writeSettleTimer
        interval: 300
        onTriggered: root.writingBookmarks = false
    }

    FileView {
        id: bookmarksFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + bookmarksFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + bookmarksFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/quasar/bookmarks.json"
        watchChanges: true
        preload: true
        onFileChanged: bookmarksFile.reload()
        onTextChanged: if (!root.writingBookmarks) root.loadBookmarks()
        Component.onCompleted: root.loadBookmarks()
    }

    function addBookmark(name: string, url: string): void {
        let n = (name || "").trim();
        let u = (url || "").trim();
        if (u.length === 0) return;
        if (!u.startsWith("http://") && !u.startsWith("https://") && !u.startsWith("about:")) {
            u = "https://" + u;
        }
        if (n.length === 0) {
            try {
                n = u.replace(/^https?:\/\//, "").replace(/^www\./, "").split("/")[0].split(".")[0];
                n = n.charAt(0).toUpperCase() + n.slice(1);
            } catch (e) {
                n = "Link";
            }
        }
        const ico = root.detectIcon(u, n);
        const list = root.bookmarks.slice();
        list.push({ label: n, icon: ico, url: u });
        root.bookmarks = list;
        root.saveBookmarks();
    }

    function removeBookmark(index: int): void {
        if (index >= 0 && index < root.bookmarks.length) {
            const list = root.bookmarks.slice();
            list.splice(index, 1);
            root.bookmarks = list;
            root.saveBookmarks();
        }
    }

    // ── Недавние загрузки (Recent Downloads) ───────────────────────────────
    property var recentDownloads: []
    property string dlFilterText: ""
    readonly property var filteredDownloads: {
        const query = (root.dlFilterText || "").toLowerCase().trim();
        if (!query) return root.recentDownloads;
        return root.recentDownloads.filter(d => {
            const name = (d.name || "").toLowerCase();
            const cat = (d.category || "").toLowerCase();
            return name.indexOf(query) >= 0 || cat.indexOf(query) >= 0;
        });
    }

    Process {
        id: dlProc
        command: [(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/downloads-list.py")]
    }

    FileView {
        id: recentDlFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + recentDlFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + recentDlFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/quasar/recent_downloads.json"
        watchChanges: true
        preload: true
        onFileChanged: recentDlFile.reload()
        onTextChanged: {
            try {
                const list = JSON.parse(recentDlFile.text());
                if (Array.isArray(list)) root.recentDownloads = list;
            } catch (e) {}
        }
        Component.onCompleted: {
            try {
                const list = JSON.parse(recentDlFile.text());
                if (Array.isArray(list)) root.recentDownloads = list;
            } catch (e) {}
            dlProc.running = true;
        }
    }

    // ── Живые открытые вкладки Zen Browser ────────────────────────────────
    property var openTabs: []

    Process {
        id: tabsProc
        command: [(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-tabs.py")]
    }

    FileView {
        id: openTabsFile
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + openTabsFile.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + openTabsFile.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/quasar/open_tabs.json"
        watchChanges: true
        preload: true
        onFileChanged: openTabsFile.reload()
        onTextChanged: {
            try {
                const list = JSON.parse(openTabsFile.text());
                if (Array.isArray(list)) root.openTabs = list;
            } catch (e) {}
        }
        Component.onCompleted: {
            try {
                const list = JSON.parse(openTabsFile.text());
                if (Array.isArray(list)) root.openTabs = list;
            } catch (e) {}
            tabsProc.running = true;
        }
    }

    Timer {
        interval: 6000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tabsProc.running) tabsProc.running = true;
        }
    }

    property string tabFilterText: ""
    readonly property var filteredTabs: {
        const query = (root.tabFilterText || "").toLowerCase().trim();
        if (!query) return root.openTabs;
        return root.openTabs.filter(t => {
            const title = (t.title || "").toLowerCase();
            const url = (t.url || "").toLowerCase();
            return title.indexOf(query) >= 0 || url.indexOf(query) >= 0;
        });
    }

    function closeTab(targetTab: var, fallbackIndex: int): void {
        if (targetTab && targetTab.url) {
            const list = root.openTabs.slice();
            const idx = list.findIndex(t => t.url === targetTab.url);
            if (idx >= 0) {
                list.splice(idx, 1);
                root.openTabs = list;
                return;
            }
        }
        if (fallbackIndex >= 0 && fallbackIndex < root.openTabs.length) {
            const list = root.openTabs.slice();
            list.splice(fallbackIndex, 1);
            root.openTabs = list;
        }
    }

    Process { id: cmdProc }
    Process { id: resizeProc }

    Flickable {
        anchors.fill: parent
        anchors.bottomMargin: 8
        clip: true
        contentWidth: width
        contentHeight: mainCol.implicitHeight + 20
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 14

            // ── Поисковая строка ──────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 44
                radius: 12
                color: AppearanceService.colSurfaceContainerHigh
                border.width: 1
                border.color: urlInput.activeFocus ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 8

                    MaterialSymbol {
                        text: "search"
                        iconSize: 17
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    TextInput {
                        id: urlInput
                        Layout.fillWidth: true
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 13
                        color: AppearanceService.colOnSurface
                        clip: true
                        selectByMouse: true

                        Text {
                            anchors.fill: parent
                            visible: !urlInput.text && !urlInput.activeFocus
                            text: root.activeEngine === "duckduckgo" ? "DuckDuckGo search or URL..."
                                : root.activeEngine === "perplexity" ? "Perplexity AI search..."
                                : root.activeEngine === "youtube" ? "YouTube search..."
                                : "Google search or URL..."
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 13
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        onAccepted: {
                            root.performSearch(urlInput.text);
                            urlInput.text = "";
                        }
                    }

                    Rectangle {
                        visible: urlInput.text.length > 0
                        implicitWidth: 26; implicitHeight: 26; radius: 6
                        color: goHover.hovered ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colPrimary, 0.8)

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "arrow_forward"
                            iconSize: 14
                            color: AppearanceService.colOnPrimary
                        }

                        HoverHandler { id: goHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                root.performSearch(urlInput.text);
                                urlInput.text = "";
                            }
                        }
                    }
                }
            }

            // ── Секция: Search Engines ────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: "Search Engines"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurface
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "google",     name: "Google",     icon: "file://" + Quickshell.env("HOME") + "/.config/quickshell/quasar/assets/web_icons/google.svg" },
                            { id: "duckduckgo", name: "DuckDuckGo", icon: "file://" + Quickshell.env("HOME") + "/.config/quickshell/quasar/assets/web_icons/duckduckgo.svg" },
                            { id: "perplexity", name: "Perplexity", icon: "file://" + Quickshell.env("HOME") + "/.config/quickshell/quasar/assets/web_icons/perplexity.svg" },
                            { id: "youtube",    name: "YouTube",    icon: "file://" + Quickshell.env("HOME") + "/.config/quickshell/quasar/assets/web_icons/youtube.svg" }
                        ]

                        delegate: Rectangle {
                            id: iconBtn
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: 10
                            color: root.activeEngine === iconBtn.modelData.id
                                 ? Qt.alpha(AppearanceService.colPrimary, 0.20)
                                 : (btnHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                            border.width: 1
                            border.color: root.activeEngine === iconBtn.modelData.id
                                        ? AppearanceService.colPrimary
                                        : Qt.rgba(1, 1, 1, 0.05)

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            Image {
                                anchors.centerIn: parent
                                width: 18; height: 18
                                source: iconBtn.modelData.icon
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            // Светящаяся микро-точка снизу для активного поисковика
                            Rectangle {
                                visible: root.activeEngine === iconBtn.modelData.id
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 3
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 12; height: 2; radius: 1
                                color: AppearanceService.colPrimary
                            }

                            MouseArea {
                                id: btnHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeEngine = iconBtn.modelData.id;
                                    if (urlInput.text.trim().length > 0) {
                                        root.performSearch(urlInput.text);
                                        urlInput.text = "";
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Секция: Quick Links ───────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: "Quick Links"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurface
                    }

                    // Незаметная кнопка редактирования
                    Rectangle {
                        implicitWidth: 24; implicitHeight: 24; radius: 6
                        color: root.editMode ? AppearanceService.colPrimary : (editHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent")

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: root.editMode ? "check" : "edit"
                            iconSize: 13
                            color: root.editMode ? AppearanceService.colOnPrimary : Qt.rgba(1, 1, 1, 0.4)
                        }

                        MouseArea {
                            id: editHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.editMode = !root.editMode;
                                if (root.editMode) {
                                    newBmNameInput.text = "";
                                    newBmUrlInput.text = "";
                                    newBmNameInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // Форма добавления (только в режиме редактирования)
                Rectangle {
                    visible: root.editMode
                    Layout.fillWidth: true
                    implicitHeight: addFormCol.implicitHeight + 12
                    radius: 10
                    color: Qt.rgba(0, 0, 0, 0.3)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    ColumnLayout {
                        id: addFormCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.preferredWidth: 80
                                implicitHeight: 28; radius: 6
                                color: Qt.rgba(1, 1, 1, 0.06)
                                TextInput {
                                    id: newBmNameInput
                                    anchors.fill: parent; anchors.margins: 6
                                    font.pixelSize: 11; color: AppearanceService.colOnSurface
                                    Text { anchors.fill: parent; visible: !newBmNameInput.text; text: "Name"; font.pixelSize: 11; color: AppearanceService.colOnSurfaceVariant }
                                    onAccepted: newBmUrlInput.forceActiveFocus()
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 28; radius: 6
                                color: Qt.rgba(1, 1, 1, 0.06)
                                TextInput {
                                    id: newBmUrlInput
                                    anchors.fill: parent; anchors.margins: 6
                                    font.pixelSize: 11; color: AppearanceService.colOnSurface
                                    Text { anchors.fill: parent; visible: !newBmUrlInput.text; text: "URL"; font.pixelSize: 11; color: AppearanceService.colOnSurfaceVariant }
                                    onAccepted: {
                                        root.addBookmark(newBmNameInput.text, newBmUrlInput.text);
                                        newBmNameInput.text = ""; newBmUrlInput.text = "";
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: 28; implicitHeight: 28; radius: 6
                                color: AppearanceService.colPrimary
                                MaterialSymbol { anchors.centerIn: parent; text: "add"; iconSize: 15; color: AppearanceService.colOnPrimary }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.addBookmark(newBmNameInput.text, newBmUrlInput.text);
                                        newBmNameInput.text = ""; newBmUrlInput.text = "";
                                    }
                                }
                            }
                        }
                    }
                }

                // Сетка 4х2 аккуратных кубиков
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: root.bookmarks

                        delegate: Rectangle {
                            id: bmCube
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 74
                            radius: 12
                            color: bmTileHover.containsMouse && !root.editMode ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.04)
                            border.width: 1
                            border.color: root.editMode ? Qt.alpha(AppearanceService.colError, 0.5) : Qt.rgba(1, 1, 1, 0.05)

                            MouseArea {
                                id: bmTileHover
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: root.editMode ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (root.editMode) return;
                                    if (mouse.button === Qt.RightButton) {
                                        root.removeBookmark(bmCube.index);
                                    } else {
                                        root.openUrl(bmCube.modelData.url);
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.topMargin: 8
                                anchors.bottomMargin: 8
                                spacing: 4

                                // Векторная чистая иконка
                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: 32; implicitHeight: 32

                                    Image {
                                        id: cleanIco
                                        anchors.centerIn: parent
                                        width: 28; height: 28
                                        sourceSize.width: 56; sourceSize.height: 56
                                        source: root.getCleanIcon(bmCube.modelData.url, bmCube.modelData.label)
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                        visible: status === Image.Ready
                                    }

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        visible: !cleanIco.visible
                                        text: bmCube.modelData.icon || "bookmark"
                                        iconSize: 22
                                        color: AppearanceService.colPrimary
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: bmCube.modelData.label
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: AppearanceService.colOnSurface
                                    elide: Text.ElideRight
                                }
                            }

                            // Кнопка удаления (только в режиме редактирования)
                            Rectangle {
                                visible: root.editMode
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 4
                                implicitWidth: 16; implicitHeight: 16; radius: 8
                                color: AppearanceService.colError

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "close"
                                    iconSize: 10
                                    color: "#ffffff"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        mouse.accepted = true;
                                        root.removeBookmark(bmCube.index);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Кнопки управления Zen Browser (Open / Close)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                WebActionButton {
                    text: LocaleService.t("sidebar.open_zen", "Open")
                    onClicked: root.openZen()
                }

                WebActionButton {
                    text: LocaleService.t("sidebar.close_zen", "Close")
                    onClicked: root.closeZen()
                }
            }

            // ── Секция: Open Tabs ────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 24

                        RowLayout {
                            anchors.fill: parent
                            spacing: 6

                            MaterialSymbol {
                                text: root.tabsCollapsed ? "chevron_right" : "expand_more"
                                iconSize: 16
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            Text {
                                text: "Open Tabs"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.tabsCollapsed = !root.tabsCollapsed
                        }
                    }

                    Rectangle {
                        implicitWidth: 20; implicitHeight: 20; radius: 5
                        color: refTabsHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "refresh"
                            iconSize: 13
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        MouseArea {
                            id: refTabsHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!tabsProc.running) tabsProc.running = true
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: !root.tabsCollapsed

                // Строка быстрого фильтра по открытым вкладкам
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 8
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: tabFilterInput.activeFocus ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.06)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        MaterialSymbol {
                            text: "filter_list"
                            iconSize: 14
                            color: tabFilterInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        }

                        TextInput {
                            id: tabFilterInput
                            Layout.fillWidth: true
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                            clip: true
                            focus: false
                            activeFocusOnTab: false
                            onTextChanged: root.tabFilterText = text

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 2
                                visible: tabFilterInput.text.length === 0
                                text: "Filter " + (root.openTabs.length > 0 ? (root.openTabs.length + " tabs...") : "tabs...")
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }

                        Rectangle {
                            visible: tabFilterInput.text.length > 0
                            implicitWidth: 16; implicitHeight: 16; radius: 8
                            color: clearFilterHover.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            MouseArea {
                                id: clearFilterHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    tabFilterInput.text = "";
                                    root.tabFilterText = "";
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 166
                    radius: 14
                    color: AppearanceService.colSurfaceContainerHigh
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    clip: true

                    Text {
                        visible: root.filteredTabs.length === 0
                        anchors.centerIn: parent
                        text: root.openTabs.length === 0 ? "No open Zen Browser tabs" : "No tabs match filter"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 11
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    ListView {
                        id: tabsListView
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4
                        clip: true
                        model: root.filteredTabs
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: tabRow
                            required property var modelData
                            required property int index
                            width: tabsListView.width - (tabsScrollBar.visible ? 8 : 0)
                            implicitHeight: 34
                            radius: 8
                            color: tabHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                            MouseArea {
                                id: tabHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activateTab(tabRow.modelData)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                Item {
                                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                    width: 16; height: 16

                                    Image {
                                        id: tabImg
                                        anchors.fill: parent
                                        source: tabRow.modelData.icon || ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        visible: !!tabRow.modelData.icon && status === Image.Ready
                                    }

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        visible: !tabImg.visible
                                        text: tabRow.modelData.symbol || "language"
                                        iconSize: 15
                                        color: AppearanceService.colPrimary
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: tabRow.modelData.title
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    color: tabHover.containsMouse ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    implicitWidth: 18; implicitHeight: 18; radius: 4
                                    color: closeTabMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "close"
                                        iconSize: 12
                                        color: AppearanceService.colOnSurfaceVariant
                                    }

                                    MouseArea {
                                        id: closeTabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true;
                                            root.closeTab(tabRow.modelData, tabRow.index);
                                        }
                                    }
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            id: tabsScrollBar
                            policy: tabsListView.contentHeight > tabsListView.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                            width: 5
                            contentItem: Rectangle {
                                implicitWidth: 4
                                radius: 2
                                color: tabsScrollBar.hovered || tabsScrollBar.pressed ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.25)
                            }
                        }
                    }
                }
            }

            // ── Секция: Recent Downloads ──────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 24

                        RowLayout {
                            anchors.fill: parent
                            spacing: 6

                            MaterialSymbol {
                                text: root.downloadsCollapsed ? "chevron_right" : "expand_more"
                                iconSize: 16
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            Text {
                                text: "Recent Downloads"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.downloadsCollapsed = !root.downloadsCollapsed
                        }
                    }

                    // Кнопка открыть каталог ~/Downloads
                    Rectangle {
                        implicitWidth: 20; implicitHeight: 20; radius: 5
                        color: openDlFolderHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "folder_open"
                            iconSize: 13
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        MouseArea {
                            id: openDlFolderHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                cmdProc.command = ["xdg-open", Quickshell.env("HOME") + "/Downloads"];
                                cmdProc.running = true;
                            }
                        }
                    }

                    // Кнопка обновить список загрузок
                    Rectangle {
                        implicitWidth: 20; implicitHeight: 20; radius: 5
                        color: refDlHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "refresh"
                            iconSize: 13
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        MouseArea {
                            id: refDlHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!dlProc.running) dlProc.running = true
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: !root.downloadsCollapsed

                    // Строка быстрого фильтра по недавним загрузкам
                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 8
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: dlFilterInput.activeFocus ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.06)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        MaterialSymbol {
                            text: "filter_list"
                            iconSize: 14
                            color: dlFilterInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        }

                        TextInput {
                            id: dlFilterInput
                            Layout.fillWidth: true
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                            clip: true
                            focus: false
                            activeFocusOnTab: false
                            onTextChanged: root.dlFilterText = text

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 2
                                visible: dlFilterInput.text.length === 0
                                text: "Filter " + (root.recentDownloads.length > 0 ? (root.recentDownloads.length + " downloads...") : "downloads...")
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }

                        Rectangle {
                            visible: dlFilterInput.text.length > 0
                            implicitWidth: 16; implicitHeight: 16; radius: 8
                            color: clearDlFilterHover.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            MouseArea {
                                id: clearDlFilterHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dlFilterInput.text = "";
                                    root.dlFilterText = "";
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 166
                    radius: 14
                    color: AppearanceService.colSurfaceContainerHigh
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    clip: true

                    Text {
                        visible: root.filteredDownloads.length === 0
                        anchors.centerIn: parent
                        text: root.recentDownloads.length === 0 ? "No recent downloads" : "No downloads match filter"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 11
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    ListView {
                        id: dlListView
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4
                        clip: true
                        model: root.filteredDownloads
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: dlRow
                            required property var modelData
                            required property int index
                            width: dlListView.width - (dlScrollBar.visible ? 8 : 0)
                            implicitHeight: 34
                            radius: 8
                            color: dlRowHover.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"

                            MouseArea {
                                id: dlRowHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    cmdProc.command = ["xdg-open", dlRow.modelData.path];
                                    cmdProc.running = true;
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                // Цветная микро-иконка категории
                                Rectangle {
                                    implicitWidth: 24; implicitHeight: 24; radius: 6
                                    color: Qt.alpha(dlRow.modelData.color || AppearanceService.colPrimary, 0.15)

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: dlRow.modelData.icon || "draft"
                                        iconSize: 14
                                        color: dlRow.modelData.color || AppearanceService.colPrimary
                                    }
                                }

                                // Имя файла
                                Text {
                                    Layout.fillWidth: true
                                    text: dlRow.modelData.name
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: dlRowHover.containsMouse ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                    elide: Text.ElideMiddle
                                }

                                // Размер и время
                                Text {
                                    text: dlRow.modelData.size + " • " + dlRow.modelData.time
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 10
                                    color: AppearanceService.colOnSurfaceVariant
                                }

                                // Кнопка показать файл в папке
                                Rectangle {
                                    implicitWidth: 22; implicitHeight: 22; radius: 5
                                    color: folderBtnHover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "folder"
                                        iconSize: 12
                                        color: AppearanceService.colOnSurfaceVariant
                                    }

                                    MouseArea {
                                        id: folderBtnHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true;
                                            cmdProc.command = ["dolphin", "--select", dlRow.modelData.path];
                                            cmdProc.running = true;
                                        }
                                    }
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            id: dlScrollBar
                            policy: dlListView.contentHeight > dlListView.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                            width: 5
                            contentItem: Rectangle {
                                implicitWidth: 4
                                radius: 2
                                color: dlScrollBar.hovered || dlScrollBar.pressed ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.25)
                            }
                        }
                    }
                }
            }
        }

        // ── Секция: Network Speed ─────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: "Network Speed"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurface
                    }
                }

                // Единая карточка телеметрии сети
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 62
                    radius: 14
                    color: AppearanceService.colSurfaceContainerHigh
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        // Левая метрика: Скорость загрузки (Download)
                        ColumnLayout {
                            Layout.preferredWidth: 74
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            RowLayout {
                                spacing: 4
                                MaterialSymbol {
                                    text: "arrow_downward"
                                    iconSize: 13
                                    color: "#00E5FF"
                                }
                                Text {
                                    text: NetworkService.rxRateText
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    color: AppearanceService.colOnSurface
                                }
                            }

                            Text {
                                text: "Download"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }

                        // Центральная часть: Высокотехнологичный телеметрический кибер-график
                        Item {
                            id: trafficContainer
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            property int graphMode: 0 // 0: Neon Equalizer Bars, 1: Fluid Glowing Wave, 2: Cyber Matrix Steps
                            property real pulsePhase: 0

                            NumberAnimation on pulsePhase {
                                running: root.active
                                loops: Animation.Infinite
                                from: 0.0
                                to: 1.0
                                duration: 1800
                            }

                            onPulsePhaseChanged: {
                                if (root.active) trafficCanvas.requestPaint();
                            }

                            Canvas {
                                id: trafficCanvas
                                anchors.fill: parent

                                Connections {
                                    target: NetworkService
                                    function onRxRateChanged() { if (root.active) trafficCanvas.requestPaint(); }
                                    function onTxRateChanged() { if (root.active) trafficCanvas.requestPaint(); }
                                    function onRxHistoryChanged() { if (root.active) trafficCanvas.requestPaint(); }
                                    function onTxHistoryChanged() { if (root.active) trafficCanvas.requestPaint(); }
                                }

                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.reset();

                                    var w = width;
                                    var h = height;
                                    if (w <= 0 || h <= 0) return;

                                    var bottomY = h - 6;
                                    var chartH = h - 14;
                                    var maxSamples = NetworkService.historyLength || 40;
                                    var padX = 4;
                                    var chartW = w - padX * 2;
                                    var rx = NetworkService.rxHistory || [];
                                    var tx = NetworkService.txHistory || [];
                                    var len = Math.max(rx.length, tx.length);

                                    // Cyber Grid
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.04)";
                                    ctx.lineWidth = 1;
                                    ctx.beginPath();
                                    ctx.moveTo(padX, h * 0.33);
                                    ctx.lineTo(w - padX, h * 0.33);
                                    ctx.moveTo(padX, h * 0.66);
                                    ctx.lineTo(w - padX, h * 0.66);
                                    ctx.stroke();

                                    // Вычисляем масштаб
                                    var maxV = 0.001;
                                    for (var k = 0; k < len; k++) {
                                        if (rx[k] && rx[k] > maxV) maxV = rx[k];
                                        if (tx[k] && tx[k] > maxV) maxV = tx[k];
                                    }
                                    var scaleMul = maxV > 0.4 ? 1.0 : (maxV > 0.04 ? (0.65 / maxV) : 10.0);

                                    if (trafficContainer.graphMode === 0) {
                                        // ── СТИЛЬ 0: КИБЕР-НЕОНОВЫЕ СТОЛБИКИ (EQUALIZER CAPSULES) ──
                                        var count = Math.min(32, Math.max(12, Math.floor(chartW / 6)));
                                        var barW = Math.max(2.5, (chartW - (count - 1) * 2.5) / count);
                                        var gap = 2.5;

                                        for (var b = 0; b < count; b++) {
                                            var sampleIdx = len - count + b;
                                            var valRx = (sampleIdx >= 0 && sampleIdx < rx.length) ? (rx[sampleIdx] || 0) : 0;
                                            var valTx = (sampleIdx >= 0 && sampleIdx < tx.length) ? (tx[sampleIdx] || 0) : 0;

                                            var bx = padX + b * (barW + gap);
                                            var hRx = Math.min(chartH, Math.max(0, valRx * scaleMul * chartH));
                                            var hTx = Math.min(chartH, Math.max(0, valTx * scaleMul * chartH));

                                            // Мягкое кибер-дыхание в покое (idle wave)
                                            var idleRipple = Math.sin(b * 0.35 - trafficContainer.pulsePhase * Math.PI * 2) * 1.5;

                                            // 1. Download столбик (Неоновый циан)
                                            var finalHRx = hRx > 1 ? hRx : Math.max(1.5, 2.5 + idleRipple);
                                            var rxGrad = ctx.createLinearGradient(bx, bottomY - finalHRx, bx, bottomY);
                                            rxGrad.addColorStop(0.0, hRx > 1 ? "#00E5FF" : "rgba(0, 229, 255, 0.45)");
                                            rxGrad.addColorStop(1.0, hRx > 1 ? "rgba(0, 119, 194, 0.25)" : "rgba(0, 229, 255, 0.05)");

                                            ctx.fillStyle = rxGrad;
                                            ctx.beginPath();
                                            var rad = Math.min(barW / 2, 2);
                                            ctx.roundRect(bx, bottomY - finalHRx, barW, finalHRx, [rad, rad, 0, 0]);
                                            ctx.fill();

                                            // 2. Upload наложение (Неоновая маджента)
                                            if (hTx > 1.5) {
                                                var txGrad = ctx.createLinearGradient(bx, bottomY - hTx, bx, bottomY);
                                                txGrad.addColorStop(0.0, "#FF1776");
                                                txGrad.addColorStop(1.0, "rgba(209, 21, 89, 0.3)");
                                                ctx.fillStyle = txGrad;
                                                ctx.beginPath();
                                                ctx.roundRect(bx, bottomY - hTx, barW, hTx, [rad, rad, 0, 0]);
                                                ctx.fill();
                                            }

                                            // 3. Плавающий пиковый колпачок (peak dot)
                                            if (hRx > 4 || hTx > 4) {
                                                var peakY = bottomY - Math.max(hRx, hTx) - 2.5;
                                                ctx.fillStyle = hRx >= hTx ? "#FFFFFF" : "#FF80AB";
                                                ctx.beginPath();
                                                ctx.arc(bx + barW / 2, Math.max(2, peakY), 1.2, 0, Math.PI * 2);
                                                ctx.fill();
                                            }
                                        }

                                        // Бегущий сканирующий луч поверх
                                        var scanX = padX + (chartW * trafficContainer.pulsePhase);
                                        var scanGrad = ctx.createLinearGradient(scanX - 15, 0, scanX + 15, 0);
                                        scanGrad.addColorStop(0.0, "rgba(0, 229, 255, 0)");
                                        scanGrad.addColorStop(0.5, "rgba(0, 229, 255, 0.12)");
                                        scanGrad.addColorStop(1.0, "rgba(0, 229, 255, 0)");
                                        ctx.fillStyle = scanGrad;
                                        ctx.fillRect(scanX - 15, 0, 30, h);

                                    } else if (trafficContainer.graphMode === 1) {
                                        // ── СТИЛЬ 1: НЕОНОВАЯ ТЕКУЧАЯ ВОЛНА С GLOW-СВЕЧЕНИЕМ ──
                                        function drawNeonCurve(hist, strokeCol, fillGradCol, glowCol) {
                                            var hlen = hist ? hist.length : 0;
                                            if (hlen < 2) return;
                                            var step = chartW / Math.max(1, maxSamples - 1);
                                            var startX = padX + chartW - (hlen - 1) * step;

                                            var pts = [];
                                            for (var i = 0; i < hlen; i++) {
                                                var px = startX + i * step;
                                                var norm = Math.min(1.0, (hist[i] || 0) * scaleMul);
                                                var idleP = (norm < 0.02) ? Math.sin(i * 0.4 - trafficContainer.pulsePhase * Math.PI * 2) * 1.5 : 0;
                                                var py = bottomY - norm * chartH - idleP;
                                                pts.push({ x: px, y: py });
                                            }

                                            // Градиентная подложка
                                            ctx.beginPath();
                                            ctx.moveTo(pts[0].x, bottomY);
                                            ctx.lineTo(pts[0].x, pts[0].y);
                                            for (var i = 1; i < pts.length; i++) {
                                                var prev = pts[i - 1];
                                                var curr = pts[i];
                                                ctx.quadraticCurveTo(prev.x, prev.y, (prev.x + curr.x) / 2, (prev.y + curr.y) / 2);
                                            }
                                            ctx.lineTo(pts[pts.length - 1].x, pts[pts.length - 1].y);
                                            ctx.lineTo(pts[pts.length - 1].x, bottomY);
                                            ctx.closePath();

                                            var grad = ctx.createLinearGradient(0, 0, 0, h);
                                            grad.addColorStop(0.0, fillGradCol);
                                            grad.addColorStop(1.0, "rgba(0, 0, 0, 0)");
                                            ctx.fillStyle = grad;
                                            ctx.fill();

                                            // Неоновый контур
                                            ctx.beginPath();
                                            ctx.moveTo(pts[0].x, pts[0].y);
                                            for (var j = 1; j < pts.length; j++) {
                                                var prev = pts[j - 1];
                                                var curr = pts[j];
                                                ctx.quadraticCurveTo(prev.x, prev.y, (prev.x + curr.x) / 2, (prev.y + curr.y) / 2);
                                            }
                                            ctx.lineTo(pts[pts.length - 1].x, pts[pts.length - 1].y);
                                            ctx.strokeStyle = strokeCol;
                                            ctx.lineWidth = 2.0;
                                            ctx.lineCap = "round";
                                            ctx.stroke();

                                            // Пульсирующий маяк на острие
                                            var head = pts[pts.length - 1];
                                            var halo = 2.5 + Math.sin(trafficContainer.pulsePhase * Math.PI * 2) * 1.5;
                                            ctx.beginPath();
                                            ctx.arc(head.x, head.y, halo + 2, 0, Math.PI * 2);
                                            ctx.fillStyle = Qt.alpha(strokeCol, 0.25);
                                            ctx.fill();

                                            ctx.beginPath();
                                            ctx.arc(head.x, head.y, 2.4, 0, Math.PI * 2);
                                            ctx.fillStyle = "#FFFFFF";
                                            ctx.fill();
                                        }

                                        drawNeonCurve(tx, "#FF1776", "rgba(255, 23, 118, 0.22)", "#FF80AB");
                                        drawNeonCurve(rx, "#00E5FF", "rgba(0, 229, 255, 0.30)", "#E0F7FA");

                                    } else {
                                        // ── СТИЛЬ 2: МАТРИЧНЫЙ СТУПЕНЧАТЫЙ ИМПУЛЬС (STEPPED TELEMETRY) ──
                                        var step = chartW / Math.max(1, maxSamples - 1);
                                        var startX = padX + chartW - (len - 1) * step;

                                        ctx.beginPath();
                                        for (var i = 0; i < len; i++) {
                                            var px = startX + i * step;
                                            var norm = Math.min(1.0, (rx[i] || 0) * scaleMul);
                                            var py = bottomY - norm * chartH;
                                            if (i === 0) {
                                                ctx.moveTo(px, py);
                                            } else {
                                                var prevX = startX + (i - 1) * step;
                                                ctx.lineTo(px, bottomY - Math.min(1.0, (rx[i - 1] || 0) * scaleMul) * chartH);
                                                ctx.lineTo(px, py);
                                            }
                                        }
                                        ctx.strokeStyle = "#00E5FF";
                                        ctx.lineWidth = 1.8;
                                        ctx.stroke();

                                        // Узловые кибер-точки
                                        for (var i = 0; i < len; i += 2) {
                                            var px = startX + i * step;
                                            var norm = Math.min(1.0, (rx[i] || 0) * scaleMul);
                                            var py = bottomY - norm * chartH;
                                            ctx.fillStyle = norm > 0.05 ? "#00E5FF" : "rgba(0, 229, 255, 0.3)";
                                            ctx.fillRect(px - 1.5, py - 1.5, 3, 3);
                                        }
                                    }
                                }
                            }

                            // Клик по графику моментально переключает визуальный стиль
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    trafficContainer.graphMode = (trafficContainer.graphMode + 1) % 3;
                                    trafficCanvas.requestPaint();
                                }
                            }
                        }

                        // Правая метрика: Скорость отдачи (Upload)
                        ColumnLayout {
                            Layout.preferredWidth: 74
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            RowLayout {
                                spacing: 4
                                MaterialSymbol {
                                    text: "arrow_upward"
                                    iconSize: 13
                                    color: "#D11559"
                                }
                                Text {
                                    text: NetworkService.txRateText
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    color: AppearanceService.colOnSurface
                                }
                            }

                            Text {
                                text: "Upload"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 9
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }
                    }
                }
            }

            // Отступ снизу для скролла
            Item {
                Layout.fillWidth: true
                implicitHeight: 16
            }

        }
    }
}
}
