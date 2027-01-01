pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services"
import "../widgets"

// Left drawer for home, web, and Chibi settings.
Scope {
    id: root

    readonly property bool isOpen: GlobalService.leftCenterOpen
    readonly property string tab: GlobalService.leftCenterTab
    readonly property bool expanded: false

    readonly property bool barIsTop:    AppearanceService.barPosition === "top"
    readonly property bool barIsBottom: AppearanceService.barPosition === "bottom"
    readonly property bool barIsLeft:   AppearanceService.barPosition === "left"
    readonly property bool barIsRight:  AppearanceService.barPosition === "right"

    /// Толщина бара, которую шторка ему уступает.
    ///
    /// Иначе она ложилась поверх бара: бар оставался «раскрытым», но щёлкнуть
    /// по нему было нельзя, потому что все нажатия забирала шторка.
    readonly property int barFace: Math.round(GlobalService.barWindowThickness > 0
        ? GlobalService.barWindowThickness - GlobalService.barSurfaceInset
        : AppearanceService.barCustomHeight)

    /// Приваренная кромка утоплена в корпус бара на толщину его обвода плюс
    /// пиксель — иначе поперёк стыка остаётся нижняя обводка самого бара.
    /// Тот же приём и то же число, что были у панели ИИ.
    readonly property int weldOverlap: Math.ceil(BarSurface.borderWidth) + 1

    /// Открыто ли поле заметки и что ответил ежедневник.
    property bool noteOpen: false
    property string noteSaid: ""
    property string m_noteText: ""

    /// Кнопки верхнего ряда.
    ///
    /// Голос и жесты — переключатели своих служб, и кнопка горит, пока демон
    /// жив. Остальные запускают чужое и гаснут сразу.
    function rail(what: string): void {
        switch (what) {
        case "companion": CompanionService.toggle(); break;
        case "gestures":  GestureService.toggle(); break;
        case "phone":
            // Честный отказ вместо тишины: без телефона scrcpy просто не
            // откроется, и человек решит, что кнопка сломана.
            phoneProc.command = ["sh", "-c",
                "if adb get-state 2>/dev/null | grep -q '^device$'; then "
                + "setsid -f scrcpy >/dev/null 2>&1; else "
                + "notify-send 'Телефон' "
                + "'Не подключён: нужен кабель с включённой отладкой по USB'; fi"];
            phoneProc.running = true;
            break;
        case "note":
            root.noteSaid = "";
            root.noteOpen = !root.noteOpen;
            break;
        case "wallpaper":
            GlobalService.closeLeftCenter();
            wallpaperProc.command = ["sh", "-c",
                Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper-picker.sh"];
            wallpaperProc.running = true;
            break;
        case "settings":
            GlobalService.closeLeftCenter();
            GlobalService.toggleSettings();
            break;
        }
    }

    /// Запись идёт через obsidian.py компаньона, а не своим кодом: правила,
    /// куда и в каком виде класть строку, должны жить в одном месте.
    function saveNote(): void {
        const text = String(root.m_noteText).trim();
        if (text.length === 0)
            return;
        noteProc.command = ["python3", "-c",
            "import asyncio, sys; sys.path.insert(0, '"
            + Quickshell.env("HOME") + "/Projects/gemini-companion'); "
            + "import obsidian; print(asyncio.run(obsidian.note(sys.argv[1])))",
            text];
        noteProc.running = true;
    }

    Process {
        id: noteProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.noteSaid = String(this.text).trim();
                root.m_noteText = "";
                hideNote.restart();
            }
        }
    }

    Timer {
        id: hideNote
        interval: 1800
        onTriggered: { root.noteOpen = false; root.noteSaid = ""; }
    }

    Process { id: phoneProc }
    Process { id: wallpaperProc }
    Process {
        id: drawerHideProc
        command: [(Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/zen-drawer.sh"), "hide"]
    }

    // Большим поверхностям делить экран нечем: своего распорядителя у них в
    // оболочке нет, поэтому связь заводится с обеих сторон.
    readonly property bool otherSurfaceOpen:
           GlobalService.quickPanelOpen
        || GlobalService.overviewOpen
        || TaskService.panelOpen


    onIsOpenChanged: {
        if (!root.isOpen) {
            GlobalService.aiPanelExpanded = false;
            drawerHideProc.running = true;
            return;
        }
        if (GlobalService.quickPanelOpen) GlobalService.closeQuickPanel();
        if (TaskService.panelOpen) TaskService.panelOpen = false;
        MenuBarService.closeAll();
        WeatherService.refresh();
        UpdatesService.refresh(false);
    }

    onTabChanged: {
        if (root.tab !== "web") {
            drawerHideProc.running = true;
        }
    }

    onOtherSurfaceOpenChanged: {
        if (root.otherSurfaceOpen && root.isOpen)
            GlobalService.closeLeftCenter();
    }

    PanelWindow {
        id: sheet

        visible: AppearanceService.ready && (root.isOpen || slide.running)
        color: "transparent"

        WlrLayershell.namespace: "quickshell:leftcenter"
        // Слой Top, а не Overlay: бар живёт на Overlay и обязан лежать поверх
        // приваренной кромки, иначе кнопка, которой шторку вызвали, перестала
        // бы нажиматься.
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand
                                                 : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        anchors { top: true; bottom: true; left: true; right: true }

        // Полоса бара — не наша. Сверху окно начинается чуть выше лицевой
        // стороны бара, ровно на кромку сварки.
        margins {
            top:    root.barIsTop    ? Math.max(0, root.barFace - root.weldOverlap) : 0
            bottom: root.barIsBottom ? root.barFace : 0
            left:   root.barIsLeft   ? root.barFace : 0
            right:  root.barIsRight  ? root.barFace : 0
        }

        // На вкладке web маска ограничивается карточкой сайдбара, чтобы клики
        // и ввод с клавиатуры беспрепятственно проходили в окно браузера zen-drawer.
        mask: Region {
            x: card.x
            y: card.y
            width: root.tab === "web" ? card.width : sheet.width
            height: card.height
        }

        // Щелчок мимо закрывает, как у всех остальных больших поверхностей (кроме web-шторки).
        MouseArea {
            anchors.fill: parent
            enabled: root.tab !== "web"
            onClicked: GlobalService.closeLeftCenter()
        }

        Shortcut {
            sequence: "Escape"
            enabled: root.isOpen
            // Первый Escape сворачивает развёрнутый ИИ, второй закрывает.
            onActivated: {
                if (root.expanded)
                    GlobalService.aiPanelExpanded = false;
                else
                    GlobalService.closeLeftCenter();
            }
        }

        // Обводка по свободным краям. Сверху у свёрнутой шторки стык с
        // баром, и линии там быть не должно.
        Rectangle {
            readonly property real w: BarSurface.borderWidth
            readonly property bool welded: root.barIsTop && !root.expanded

            visible: card.width > 0 && w > 0
            z: card.z - 1
            x: card.x - w
            y: card.y - (welded ? 0 : w)
            width: card.width + w * 2
            height: card.height + w * (welded ? 1 : 2)
            color: BarSurface.borderColour
            radius: card.radius + w
            topLeftRadius:  welded ? 0 : radius
            topRightRadius: welded ? 0 : radius
            bottomLeftRadius: root.expanded ? radius : 0
            opacity: card.opacity
        }

        Rectangle {
            id: card

            /// Поле вокруг развёрнутой: впритык к краям окно читается как
            /// сломанное, а не как развёрнутое.
            readonly property int margin: 24

            // Ширина та же, что у быстрой панели справа и у прежней панели
            // ИИ; настраивается в разделе ИИ (AiService.panelWidth).
            width: root.expanded ? parent.width - card.margin * 2 : 392
            height: root.expanded ? parent.height - card.margin * 1.5 : parent.height
            x: !root.isOpen ? -card.width - 12 : (root.expanded ? card.margin : 0)
            y: root.expanded ? card.margin / 2 + root.weldOverlap : 0

            Behavior on x {
                NumberAnimation {
                    id: slide
                    duration: AppearanceService.reduceMotion ? 0 : 240
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on width  { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on y      { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            radius: BarSurface.radiusOr(14)
            // Кромкой шторка лежит на баре — значит и материал у неё барный,
            // вместе с прозрачностью из настроек бара.
            color: BarSurface.material
            // Обводка идёт сзади, по свободным краям: у Rectangle она рисуется
            // со всех четырёх сторон, и верхняя линия легла бы поперёк стыка.
            border.width: 0
            topLeftRadius:  (root.barIsTop && !root.expanded) ? 0 : card.radius
            topRightRadius: (root.barIsTop && !root.expanded) ? 0 : card.radius
            bottomLeftRadius: root.expanded ? card.radius : 0
            clip: true

            LiquidGlassOverlay {
                topLeftRadius: card.topLeftRadius
                topRightRadius: card.topRightRadius
                bottomLeftRadius: card.bottomLeftRadius
                bottomRightRadius: card.bottomRightRadius
                sheenOpacity: 0.14
                showBorder: false
            }

            // Свой щелчок наружу не пускаем, иначе шторка закрывалась бы от
            // нажатия на собственное содержимое.
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                anchors.topMargin: 12 + (root.barIsTop && !root.expanded ? root.weldOverlap : 0)
                spacing: 12

                // ── вкладки ───────────────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 17
                    color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassPillFill
                        : Qt.alpha(AppearanceService.colOnSurface, 0.06)
                    border.width: AppearanceService.isLiquidGlass ? 1 : 0
                    border.color: AppearanceService.glassRimSoft

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "home", label: "Главное", icon: "space_dashboard" },
                                { id: "web",  label: "Web",     icon: "language" },
                                { id: "ai",   label: "AI",      icon: "auto_awesome" }
                            ]

                            delegate: Rectangle {
                                id: tabButton
                                required property var modelData
                                readonly property bool current: root.tab === tabButton.modelData.id

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: height / 2
                                color: tabButton.current ? Qt.alpha(AppearanceService.colPrimary, 0.24)
                                     : (tabHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.07)
                                                         : "transparent")
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialSymbol {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tabButton.modelData.icon
                                        iconSize: 16
                                        color: tabButton.current ? AppearanceService.colPrimary
                                                                 : AppearanceService.colOnSurfaceVariant
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: LocaleService.t("sidebar." + tabButton.modelData.id, tabButton.modelData.label)
                                        color: tabButton.current ? AppearanceService.colOnSurface
                                                                 : AppearanceService.colOnSurfaceVariant
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 13
                                        font.weight: tabButton.current ? Font.Medium : Font.Normal
                                    }
                                }

                                // Непрочитанная новость Arch видна и отсюда.
                                Rectangle {
                                    visible: tabButton.modelData.id === "feed" && NewsService.archUnread
                                    width: 7; height: 7; radius: 3.5
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.rightMargin: 10
                                    anchors.topMargin: 6
                                    color: AppearanceService.colError
                                }

                                HoverHandler { id: tabHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: GlobalService.leftCenterTab = tabButton.modelData.id }
                            }
                        }
                    }
                }

                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: root.tab === "ai" ? 2 : (root.tab === "web" ? 1 : 0)

                    // ── главное ─────────────────────────────────────────
                    Flickable {
                        id: homeFlick
                        clip: true
                        contentWidth: width
                        contentHeight: homeCol.implicitHeight + 24
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: homeCol
                            width: homeFlick.width
                            spacing: 12

                            // Быстрые действия (скрыты по запросу пользователя).
                            Rectangle {
                                visible: false
                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                radius: 22
                                color: Qt.alpha(AppearanceService.colOnSurface, 0.06)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            { glyph: "mic",        what: "companion", on: CompanionService.running },
                                            { glyph: "gesture",    what: "gestures",  on: GestureService.running },
                                            { glyph: "smartphone", what: "phone",     on: false },
                                            { glyph: "edit_note",  what: "note",      on: root.noteOpen },
                                            { glyph: "wallpaper",  what: "wallpaper", on: false },
                                            { glyph: "tune",       what: "settings",  on: false }
                                        ]

                                        delegate: Rectangle {
                                            id: action
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: height / 2
                                            color: action.modelData.on ? AppearanceService.colPrimaryContainer
                                                 : (actionHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                                                        : "transparent")
                                            Behavior on color { ColorAnimation { duration: 140 } }

                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                text: action.modelData.glyph
                                                iconSize: 19
                                                color: action.modelData.on ? AppearanceService.colOnPrimaryContainer
                                                                           : AppearanceService.colOnSurfaceVariant
                                            }

                                            HoverHandler { id: actionHover; cursorShape: Qt.PointingHandCursor }
                                            TapHandler { onTapped: root.rail(action.modelData.what) }
                                        }
                                    }
                                }
                            }

                            // Заметка — строка ввода под рядом, пока открыта.
                            Rectangle {
                                visible: root.noteOpen
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: 12
                                color: Qt.alpha(AppearanceService.colOnSurface, 0.07)

                                TextInput {
                                    id: noteInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: AppearanceService.colOnSurface
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    clip: true
                                    text: root.m_noteText
                                    onTextEdited: root.m_noteText = noteInput.text
                                    onAccepted: root.saveNote()
                                    onVisibleChanged: if (visible) forceActiveFocus()

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: noteInput.text.length === 0
                                        text: root.noteSaid.length > 0 ? root.noteSaid : LocaleService.t("sidebar.note_placeholder", "Заметка… Enter — сохранить")
                                        color: AppearanceService.colOnSurfaceVariant
                                        font: noteInput.font
                                    }
                                }
                            }

                            WeatherCard { Layout.fillWidth: true }

                            MediaCard {
                                Layout.fillWidth: true
                                visible: MprisService.hasPlayer
                            }

                            AgendaCard {
                                Layout.fillWidth: true
                                onNoteRequested: root.rail("note")
                            }

                            ScreenTimeCard {
                                Layout.fillWidth: true
                            }

                            UpdatesCard {
                                Layout.fillWidth: true
                                onNewsRequested: {
                                    GlobalService.leftCenterTab = "web";
                                    webDrawerCard.openUrl("https://archlinux.org");
                                }
                            }

                            VisualizerCard {
                                Layout.fillWidth: true
                            }

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: 24
                            }

                        }
                    }

                    // ── браузер-шторка ──────────────────────────────────
                    WebDrawerCard {
                        id: webDrawerCard
                        active: root.isOpen && root.tab === "web"
                    }

                    ChibiSettings {
                        active: root.isOpen && root.tab === "ai"
                    }

                }
            }
        }
    }
}
