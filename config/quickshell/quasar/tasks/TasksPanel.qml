pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../widgets"

/**
 * TasksPanel.qml — the planner surface.
 *
 * Its own layer-shell window rather than a PopupCard in the bar: the quick-add
 * field needs the keyboard, and the bar's surface asks for no keyboard focus at
 * all (by design -- a bar that steals focus is a bar that eats your typing).
 * This window takes focus on demand, and only while it is open.
 *
 * Everything is drawn from AppearanceService, so the panel follows the
 * wallpaper the way the rest of the shell does.
 */
Scope {
    id: root

    readonly property bool isOpen: TaskService.panelOpen

    readonly property bool barIsBottom: AppearanceService.barPosition === "bottom"
    readonly property bool barIsVertical: AppearanceService.barPosition === "left"
                                       || AppearanceService.barPosition === "right"
    readonly property int barFace: Math.max(24, AppearanceService.barCustomHeight)

    // Сварка с баром. Числа и формулы — те же, что в widgets/PopupCard.qml:
    // разойдись они хоть на пиксель, стык у Tasks не совпал бы со стыком
    // соседних виджетов, и ровно это было бы видно.
    readonly property int weldFillet: 16
    readonly property int weldOverlap: Math.ceil(GlobalService.barSurfaceBorder) + 2
    /// Варить не к чему, если корпуса бара нет на экране. Вертикальный бар
    /// пока не варится: карточка привязана только по x, и стык сбоку — это
    /// отдельная работа, а бар у нас сверху.
    readonly property bool welded: GlobalService.barSurfaceVisible && !root.barIsVertical
    /// Цвет самого бара, чтобы уголки продолжали его, а не карточку.
    readonly property color weldColour: Qt.rgba(GlobalService.barSurfaceColour.r,
                                                GlobalService.barSurfaceColour.g,
                                                GlobalService.barSurfaceColour.b,
                                                GlobalService.barSurfaceOpacity)

    // Draft state for the composer.
    property double draftDue: 0
    /// Open state of the inline custom-deadline field.
    property bool customOpen: false
    property string editingId: ""

    function close(): void {
        TaskService.panelOpen = false;
        root.draftDue = 0;
        root.customOpen = false;
        root.pickedKind = "";
        root.editingId = "";
    }

    // One surface at a time. The bar's widgets already share MenuBarService's
    // single active key, so they close each other; the planner lives outside
    // that and has to watch for anything else opening.
    Connections {
        target: MenuBarService
        function onActiveKeyChanged() {
            if (MenuBarService.activeKey !== "")
                TaskService.panelOpen = false;
        }
    }

    Connections {
        target: GlobalService
        function onQuickPanelOpenChanged() {
            if (GlobalService.quickPanelOpen)
                TaskService.panelOpen = false;
        }
        function onOverviewOpenChanged() {
            if (GlobalService.overviewOpen)
                TaskService.panelOpen = false;
        }
    }

    function toggle(): void {
        TaskService.panelOpen = !TaskService.panelOpen;
        if (TaskService.panelOpen)
            TaskService.now = Date.now();
    }

    PanelWindow {
        id: win

        visible: AppearanceService.ready && root.isOpen
        color: "transparent"

        WlrLayershell.namespace: "quickshell:tasks"
        WlrLayershell.layer: WlrLayer.Overlay
        // On demand, not exclusive: the panel can be typed into, but clicking
        // anything else hands the keyboard straight back.
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand
                                                 : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        anchors { top: true; bottom: true; left: true; right: true }

        // Only the card takes input; the rest of the screen stays clickable and
        // a click out there closes the panel.
        mask: Region { item: card }

        HoverHandler { }

        // ---- dismiss ------------------------------------------------------
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }


        // Два внешних угла стыка, залитых материалом бара и выкушенных
        // четвертью круга: кромка карточки перетекает в бар, а не упирается
        // в него. Тот же приём и тот же виджет, что у PopupCard, — иначе
        // стык Tasks отличался бы от стыка соседних виджетов.
        readonly property real weldAcross: root.barIsBottom
            ? card.y + card.height - root.weldFillet - root.weldOverlap
            : card.y + root.weldOverlap

        InvertedCorner {
            visible: root.welded && card.height > 0
            x: card.x - root.weldFillet
            y: win.weldAcross
            size: root.weldFillet
            corner: root.barIsBottom ? InvertedCorner.Corner.BottomRight
                                     : InvertedCorner.Corner.TopRight
            color: root.weldColour
            opacity: card.opacity
        }

        InvertedCorner {
            visible: root.welded && card.height > 0
            x: card.x + card.width
            y: win.weldAcross
            size: root.weldFillet
            corner: root.barIsBottom ? InvertedCorner.Corner.BottomLeft
                                     : InvertedCorner.Corner.TopLeft
            color: root.weldColour
            opacity: card.opacity
        }

        // ---- обводка ---------------------------------------------------------
        // Прямоугольник позади карточки, шире её на толщину обводки со всех
        // сторон, кроме приваренной: там он вровень, и линии на стыке не
        // возникает. Так обводка обходит карточку ровно по свободным краям.
        Rectangle {
            id: cardOutline

            // Ровно та же толщина, что у обвода бара, включая ноль: когда у
            // бара обвода нет, у выросшей из него панели его быть тоже
            // не должно — иначе она снова читается как чужая.
            readonly property real w: BarSurface.borderWidth
            readonly property bool weldTop: root.welded && !root.barIsBottom
            readonly property bool weldBottom: root.welded && root.barIsBottom

            visible: card.height > 0 && cardOutline.w > 0
            z: card.z - 1
            x: card.x - cardOutline.w
            y: card.y - (cardOutline.weldTop ? 0 : cardOutline.w)
            width: card.width + cardOutline.w * 2
            height: card.height + cardOutline.w
                    * ((cardOutline.weldTop || cardOutline.weldBottom) ? 1 : 2)

            color: BarSurface.borderColour
            opacity: card.opacity

            radius: card.radius + cardOutline.w
            topLeftRadius:     cardOutline.weldTop    ? 0 : cardOutline.radius
            topRightRadius:    cardOutline.weldTop    ? 0 : cardOutline.radius
            bottomLeftRadius:  cardOutline.weldBottom ? 0 : cardOutline.radius
            bottomRightRadius: cardOutline.weldBottom ? 0 : cardOutline.radius
        }

        // ---- the card ------------------------------------------------------
        Rectangle {
            id: card

            width: 430

            readonly property real fullHeight: Math.min(parent.height - root.barFace - 28, 620)

            // Приваренная карточка не масштабируется, а растёт: кромка у бара
            // стоит на месте, а высота идёт от нуля. Масштаб растягивал бы и
            // содержимое, и панель читалась бы как всплывшая поверх бара, а не
            // выросшая из него.
            height: root.welded ? (root.isOpen ? card.fullHeight : 0) : card.fullHeight
            clip: true

            Behavior on height {
                enabled: root.welded
                NumberAnimation {
                    duration: AppearanceService.anim.emphasized
                    easing.type: Easing.Bezier
                    easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                }
            }

            // Hung from the left edge of the bar button that opened it, with a
            // small overhang, and kept clear of both screen edges. Falls back
            // to the right edge only if the button has never reported a
            // position (vertical bar, or not laid out yet).
            // Приваренная висит на -weldFillet от кнопки, как PopupCard;
            // отвязанная — на прежнем свесе в 10 px.
            x: TaskService.anchorX >= 0
                ? Math.max(14, Math.min(TaskService.anchorX - (root.welded ? root.weldFillet : 10),
                                        parent.width - width - 14))
                : parent.width - width - 14

            // Приваренная утоплена в корпус бара на толщину его обвода плюс
            // два пикселя — иначе между ними осталась бы щель в волос.
            y: {
                if (root.barIsVertical)
                    return 14;
                const near = root.welded ? (root.barFace - root.weldOverlap)
                                         : (root.barFace + 10);
                return root.barIsBottom ? (parent.height - height - near) : near;
            }

            radius: BarSurface.radiusOr(16)
            // Квадратная там, где касается бара, круглая везде, где не касается.
            topLeftRadius:     (root.welded && !root.barIsBottom) ? 0 : card.radius
            topRightRadius:    (root.welded && !root.barIsBottom) ? 0 : card.radius
            bottomLeftRadius:  (root.welded && root.barIsBottom)  ? 0 : card.radius
            bottomRightRadius: (root.welded && root.barIsBottom)  ? 0 : card.radius

            // Материал бара, а не свой. Пока он был своим, разница была видна
            // глазом и меряется числами: бар (23,28,26), панель (27,33,34).
            // Разный цвет — это и есть «лежит поверх», а не «выросла из».
            color: BarSurface.material

            // Своей обводки нет: у Rectangle она рисуется со всех четырёх
            // сторон, и верхняя линия ложилась поперёк стыка — та самая
            // полоска, замеренная строкой (55,64,65) между баром и панелью.
            // Обводка идёт сзади, по свободным краям, ниже.
            border.width: 0

            opacity: root.isOpen ? 1 : 0
            // Приваренная уже растёт высотой; масштабировать её сверх этого
            // значит дёргать содержимое дважды.
            scale: root.welded ? 1 : (root.isOpen ? 1 : 0.97)
            transformOrigin: root.barIsBottom ? Item.Bottom : Item.Top
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            LiquidGlassOverlay {
                topLeftRadius: card.topLeftRadius
                topRightRadius: card.topRightRadius
                bottomLeftRadius: card.bottomLeftRadius
                bottomRightRadius: card.bottomRightRadius
                sheenOpacity: 0.14
                showBorder: false
            }

            // Swallow clicks so the dismiss handler underneath never sees them,
            // and put the caret back in the composer: a planner you have to
            // click before you can type is a planner you stop using.
            MouseArea {
                anchors.fill: parent
                onClicked: input.forceActiveFocus()
            }

            // The keyboard arrives with the window, not with a click. An Item
            // holding `focus` used to sit over the whole surface for the Escape
            // handler and swallowed every keystroke on its way to the field.
            Connections {
                target: root
                function onIsOpenChanged() {
                    if (root.isOpen)
                        Qt.callLater(function () { input.forceActiveFocus(); });
                }
            }

            Component.onCompleted: if (root.isOpen) input.forceActiveFocus()

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // ---- header -------------------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Progress ring: everything due today, and how much of it
                    // is behind you.
                    Item {
                        implicitWidth: 44
                        implicitHeight: 44

                        Canvas {
                            id: ring
                            anchors.fill: parent
                            readonly property real value: TaskService.todayProgress
                            readonly property color track: Qt.alpha(AppearanceService.colOnSurface, 0.12)
                            readonly property color fill: TaskService.overdueCount > 0
                                ? AppearanceService.colError : AppearanceService.colPrimary

                            onValueChanged: requestPaint()
                            onFillChanged: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                const w = width, h = height;
                                ctx.reset();
                                ctx.lineWidth = 4;
                                ctx.lineCap = "round";

                                ctx.beginPath();
                                ctx.strokeStyle = ring.track;
                                ctx.arc(w / 2, h / 2, w / 2 - 3, 0, Math.PI * 2);
                                ctx.stroke();

                                if (ring.value > 0) {
                                    ctx.beginPath();
                                    ctx.strokeStyle = ring.fill;
                                    ctx.arc(w / 2, h / 2, w / 2 - 3,
                                            -Math.PI / 2,
                                            -Math.PI / 2 + Math.PI * 2 * ring.value);
                                    ctx.stroke();
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: TaskService.openCount
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: AppearanceService.colOnSurface
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: LocaleService.t("tasks.title", "Tasks")
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: {
                                if (TaskService.overdueCount > 0)
                                    return LocaleService.t("tasks.overdue_due_today", "%1 overdue · %2 due today")
                                            .replace("%1", TaskService.overdueCount)
                                            .replace("%2", TaskService.today.length);
                                if (TaskService.today.length > 0)
                                    return LocaleService.t("tasks.due_today_done", "%1 due today · %2 done")
                                            .replace("%1", TaskService.today.length)
                                            .replace("%2", TaskService.doneToday);
                                if (TaskService.openCount > 0)
                                    return LocaleService.t("tasks.nothing_waiting", "Nothing due today · %1 waiting")
                                            .replace("%1", TaskService.openCount);
                                return LocaleService.t("tasks.all_clear", "All clear");
                            }
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 11
                            color: TaskService.overdueCount > 0
                                ? AppearanceService.colError
                                : AppearanceService.colOnSurfaceVariant
                        }
                    }

                    // Reminder switch, right where the reminders are produced.
                    Rectangle {
                        implicitWidth: 30
                        implicitHeight: 30
                        radius: 15
                        color: bellHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                                 : "transparent"

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: TaskService.remindersEnabled ? "notifications_active" : "notifications_off"
                            iconSize: 17
                            color: TaskService.remindersEnabled ? AppearanceService.colPrimary
                                                               : AppearanceService.colOnSurfaceVariant
                        }

                        HoverHandler { id: bellHover }
                        TapHandler {
                            onTapped: {
                                TaskService.remindersEnabled = !TaskService.remindersEnabled;
                                TaskService.save();
                            }
                        }
                    }
                }

                // ---- composer -----------------------------------------------
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: composerCol.implicitHeight + 18
                    radius: 14
                    color: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.8)
                    border.width: 1
                    border.color: input.activeFocus
                        ? Qt.alpha(AppearanceService.colPrimary, 0.55)
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.6)
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    ColumnLayout {
                        id: composerCol
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            MaterialSymbol {
                                text: "add_task"
                                iconSize: 16
                                color: AppearanceService.colPrimary
                            }

                            TextInput {
                                id: input
                                Layout.fillWidth: true
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                color: AppearanceService.colOnSurface
                                selectionColor: Qt.alpha(AppearanceService.colPrimary, 0.4)
                                selectedTextColor: AppearanceService.colOnSurface
                                clip: true
                                focus: root.isOpen

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: input.text.length === 0
                                    text: LocaleService.t("tasks.placeholder", "What needs doing?")
                                    font: input.font
                                    color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                                }

                                Keys.onReturnPressed: commit()
                                Keys.onEnterPressed: commit()
                                Keys.onEscapePressed: {
                                    if (input.text.length > 0)
                                        input.text = "";
                                    else
                                        root.close();
                                }

                                function commit(): void {
                                    if (input.text.trim().length === 0)
                                        return;
                                    TaskService.addTask(input.text, root.draftDue, "normal");
                                    input.text = "";
                                    root.draftDue = 0;
                                    root.pickedKind = "";
                                    root.customOpen = false;
                                }
                            }

                        }

                        // Deadlines.
                        //
                        // Four spans and a field. The old row -- "In 1 h",
                        // "Tonight", "Tomorrow", "Next week", "No date" -- was
                        // five buttons for four fixed moments, none of which was
                        // the one you wanted often enough. A lit chip toggles
                        // off, so clearing the date needs no button of its own.
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { label: "1m", minutes: 1 },
                                    { label: "1h", minutes: 60 },
                                    { label: "1d", minutes: 60 * 24 }
                                ]

                                delegate: Rectangle {
                                    id: chip

                                    required property var modelData
                                    readonly property bool picked:
                                        root.draftDue > 0 && root.pickedKind === chip.modelData.label

                                    implicitWidth: chipLabel.implicitWidth + 20
                                    implicitHeight: 24
                                    radius: 12
                                    color: chip.picked ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                         : (chipHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                                              : Qt.alpha(AppearanceService.colOnSurface, 0.05))
                                    border.width: 1
                                    border.color: chip.picked ? Qt.alpha(AppearanceService.colPrimary, 0.55)
                                                              : "transparent"
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Text {
                                        id: chipLabel
                                        anchors.centerIn: parent
                                        text: chip.modelData.label
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: 11
                                        font.weight: chip.picked ? Font.DemiBold : Font.Normal
                                        color: chip.picked ? AppearanceService.colPrimary
                                                           : AppearanceService.colOnSurfaceVariant
                                    }

                                    HoverHandler { id: chipHover }
                                    TapHandler {
                                        onTapped: {
                                            if (chip.picked) {
                                                // Tapping the lit one takes the
                                                // date off again.
                                                root.draftDue = 0;
                                                root.pickedKind = "";
                                            } else {
                                                root.draftDue = TaskService.inMinutes(chip.modelData.minutes);
                                                root.pickedKind = chip.modelData.label;
                                                root.customOpen = false;
                                            }
                                        }
                                    }
                                }
                            }

                            // Custom. Opens in place rather than in a dialog:
                            // the whole point is to type "20m" and be done.
                            Rectangle {
                                id: customChip

                                readonly property bool picked: root.pickedKind === "custom" && root.draftDue > 0

                                implicitWidth: root.customOpen ? 116 : (customLabel.implicitWidth + 20)
                                implicitHeight: 24
                                radius: 12
                                color: (customChip.picked || root.customOpen)
                                    ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                    : (customHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                                           : Qt.alpha(AppearanceService.colOnSurface, 0.05))
                                border.width: 1
                                border.color: (customChip.picked || root.customOpen)
                                    ? Qt.alpha(AppearanceService.colPrimary, 0.55) : "transparent"
                                Behavior on color { ColorAnimation { duration: 100 } }
                                Behavior on implicitWidth {
                                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                }

                                Text {
                                    id: customLabel
                                    anchors.centerIn: parent
                                    visible: !root.customOpen
                                    text: customChip.picked
                                        ? TaskService.dueLabel(root.draftDue) : LocaleService.t("tasks.custom", "Custom")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: customChip.picked ? Font.DemiBold : Font.Normal
                                    color: customChip.picked ? AppearanceService.colPrimary
                                                             : AppearanceService.colOnSurfaceVariant
                                }

                                TextInput {
                                    id: customInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    visible: root.customOpen
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 11
                                    color: TaskService.parseWhen(customInput.text) > 0
                                        ? AppearanceService.colPrimary
                                        : AppearanceService.colError
                                    selectionColor: Qt.alpha(AppearanceService.colPrimary, 0.4)
                                    clip: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: customInput.text.length === 0
                                        text: qsTr("20m · 18:30")
                                        font: customInput.font
                                        color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                                    }

                                    onTextChanged: {
                                        const when = TaskService.parseWhen(customInput.text);
                                        if (when > 0) {
                                            root.draftDue = when;
                                            root.pickedKind = "custom";
                                        }
                                    }

                                    // Enter commits the time and hands the caret
                                    // back to the title: two keystrokes, no
                                    // reaching for the mouse.
                                    Keys.onReturnPressed: customChip.commit()
                                    Keys.onEnterPressed: customChip.commit()
                                    Keys.onEscapePressed: {
                                        root.customOpen = false;
                                        customInput.text = "";
                                        Qt.callLater(function () { input.forceActiveFocus(); });
                                    }
                                }

                                function commit(): void {
                                    const when = TaskService.parseWhen(customInput.text);
                                    if (when > 0) {
                                        root.draftDue = when;
                                        root.pickedKind = "custom";
                                        root.customOpen = false;
                                        customInput.text = "";
                                    }
                                    // After the field is hidden, not before:
                                    // handing focus back in the same tick let
                                    // Qt's own reassignment (triggered by the
                                    // field going invisible) land afterwards,
                                    // and the next space dragged the caret back
                                    // into a chip that was no longer there.
                                    Qt.callLater(function () { input.forceActiveFocus(); });
                                }

                                HoverHandler { id: customHover }
                                TapHandler {
                                    onTapped: {
                                        root.customOpen = !root.customOpen;
                                        if (root.customOpen)
                                            Qt.callLater(function () { customInput.forceActiveFocus(); });
                                        else
                                            input.forceActiveFocus();
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            visible: root.draftDue > 0
                            text: qsTr("Due %1").arg(TaskService.dueLabel(root.draftDue))
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 10
                            color: AppearanceService.colPrimary
                        }
                    }
                }

                // ---- the list -----------------------------------------------
                ListView {
                    id: list

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds

                    model: root.rows

                    delegate: Loader {
                        required property var modelData
                        width: list.width
                        sourceComponent: modelData.kind === "header" ? headerRow : taskRow
                        onLoaded: item.entry = modelData
                    }

                    // Nothing to do is a state worth drawing properly.
                    Item {
                        anchors.centerIn: parent
                        width: parent.width
                        height: 120
                        visible: root.rows.length === 0

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: "task_alt"
                                iconSize: 30
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.5)
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: LocaleService.t("tasks.no_tasks", "No tasks yet")
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: LocaleService.t("tasks.type_prompt", "Type above and press Enter")
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                            }
                        }
                    }
                }

                // ---- footer --------------------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    visible: TaskService.completed.length > 0
                    spacing: 8

                    // The count was a label; now it is the way in. "Clear
                    // completed" has been sitting next to a list you could not
                    // see -- the switch to show it existed in the code and
                    // nothing ever flipped it.
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 24
                        radius: 12
                        color: doneHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                                                 : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            MaterialSymbol {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.showCompleted ? "expand_more" : "chevron_right"
                                iconSize: 14
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: LocaleService.t("tasks.completed_count", "%1 completed").replace("%1", TaskService.completed.length)
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }

                        HoverHandler { id: doneHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.showCompleted = !root.showCompleted }
                    }

                    Rectangle {
                        implicitWidth: clearLabel.implicitWidth + 18
                        implicitHeight: 24
                        radius: 12
                        color: clearHover.hovered ? Qt.alpha(AppearanceService.colError, 0.16)
                                                  : Qt.alpha(AppearanceService.colOnSurface, 0.06)

                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: LocaleService.t("tasks.clear_completed", "Clear completed")
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 11
                            color: clearHover.hovered ? AppearanceService.colError
                                                      : AppearanceService.colOnSurfaceVariant
                        }

                        HoverHandler { id: clearHover }
                        TapHandler { onTapped: TaskService.clearCompleted() }
                    }
                }
            }
        }
    }

    // Which quick-time chip produced the current draft, so "In 1 h" can stay
    // lit without its timestamp having to match to the millisecond.
    property string pickedKind: ""

    /// Flipped by the footer's completed count.
    property bool showCompleted: false

    /// One flat model of headers and tasks: a ListView with section headers is
    /// far less code than five stacked Repeaters, and it scrolls as one list.
    readonly property var rows: {
        const out = [];
        const bucket = function (title, items, tone) {
            if (!items || items.length === 0)
                return;
            out.push({ kind: "header", title: title, count: items.length, tone: tone });
            for (let i = 0; i < items.length; i++)
                out.push({ kind: "task", task: items[i] });
        };

        // Revision is read so the list rebuilds on every mutation.
        const _ = TaskService.revision;

        bucket(LocaleService.t("tasks.overdue", "Overdue"), TaskService.overdue, "error");
        bucket(LocaleService.t("tasks.today", "Today"), TaskService.today, "primary");
        bucket(LocaleService.t("tasks.upcoming", "Upcoming"), TaskService.upcoming, "normal");
        bucket(LocaleService.t("tasks.someday", "Someday"), TaskService.someday, "normal");
        if (root.showCompleted)
            bucket(LocaleService.t("tasks.completed", "Completed"), TaskService.completed, "muted");
        return out;
    }

    // ---- row components ----------------------------------------------------
    Component {
        id: headerRow

        Item {
            id: headerRoot

            property var entry: null
            implicitHeight: 26

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 2
                spacing: 6

                Text {
                    text: headerRoot.entry ? headerRoot.entry.title : ""
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 0.6
                    color: (headerRoot.entry && headerRoot.entry.tone === "error")
                        ? AppearanceService.colError
                        : AppearanceService.colOnSurfaceVariant
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Qt.alpha(AppearanceService.colOutlineVariant, 0.5)
                }

                Text {
                    text: headerRoot.entry ? headerRoot.entry.count : ""
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                    color: AppearanceService.colOnSurfaceVariant
                }
            }
        }
    }

    Component {
        id: taskRow

        Rectangle {
            id: rowRoot

            property var entry: null
            readonly property var task: rowRoot.entry ? rowRoot.entry.task : null
            readonly property bool late: rowRoot.task && !rowRoot.task.done
                && rowRoot.task.due > 0 && rowRoot.task.due < TaskService.now
            readonly property bool editing: rowRoot.task && root.editingId === rowRoot.task.id

            implicitHeight: 40
            radius: 10
            color: rowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.07) : "transparent"
            Behavior on color { ColorAnimation { duration: 100 } }

            HoverHandler { id: rowHover }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 10

                // Checkbox
                Rectangle {
                    implicitWidth: 19
                    implicitHeight: 19
                    radius: 6
                    color: rowRoot.task && rowRoot.task.done
                        ? AppearanceService.colPrimary : "transparent"
                    border.width: 1.6
                    border.color: rowRoot.task && rowRoot.task.done
                        ? AppearanceService.colPrimary
                        : Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: rowRoot.task && rowRoot.task.done
                        text: "check"
                        iconSize: 13
                        color: AppearanceService.colBackground
                    }

                    TapHandler {
                        onTapped: if (rowRoot.task) TaskService.toggleDone(rowRoot.task.id)
                    }
                }

                // Priority tick, and the way to set it. The model has carried
                // a priority all along and the row has always drawn it, but
                // nothing could change it once the composer chip was removed --
                // a colour with no way in. Click the tick to raise or drop it.
                // A 3 px bar is the right size to read and the wrong size to
                // hit, so the mark keeps its width and the target does not.
                Item {
                    implicitWidth: 12
                    implicitHeight: 22

                    Rectangle {
                        anchors.centerIn: parent
                        width: 3
                        height: 18
                        radius: 1.5
                        color: rowRoot.task && rowRoot.task.priority === "high"
                            ? AppearanceService.colError
                            : (tickHover.hovered ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.55)
                                                 : "transparent")
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    HoverHandler { id: tickHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: if (rowRoot.task)
                            TaskService.setPriority(rowRoot.task.id,
                                rowRoot.task.priority === "high" ? "normal" : "high")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    // Click the title to fix it. Until now the only way to
                    // correct a typo was to delete the task and type it again,
                    // which is also the only way it could lose its deadline.
                    Text {
                        id: titleText
                        Layout.fillWidth: true
                        visible: !rowRoot.editing
                        text: rowRoot.task ? rowRoot.task.title : ""
                        elide: Text.ElideRight
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 13
                        font.strikeout: rowRoot.task && rowRoot.task.done
                        color: rowRoot.task && rowRoot.task.done
                            ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                            : AppearanceService.colOnSurface

                        TapHandler {
                            onTapped: {
                                if (!rowRoot.task || rowRoot.task.done)
                                    return;
                                titleEdit.text = rowRoot.task.title;
                                root.editingId = rowRoot.task.id;
                                Qt.callLater(function () { titleEdit.forceActiveFocus(); });
                            }
                        }
                    }

                    TextInput {
                        id: titleEdit
                        Layout.fillWidth: true
                        visible: rowRoot.editing
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 13
                        color: AppearanceService.colOnSurface
                        selectionColor: Qt.alpha(AppearanceService.colPrimary, 0.4)
                        clip: true

                        function save(): void {
                            if (rowRoot.task)
                                TaskService.setTitle(rowRoot.task.id, titleEdit.text);
                            root.editingId = "";
                        }

                        Keys.onReturnPressed: titleEdit.save()
                        Keys.onEnterPressed: titleEdit.save()
                        Keys.onEscapePressed: root.editingId = ""
                        // Clicking away keeps the edit rather than dropping it:
                        // losing a rename because you looked elsewhere is worse
                        // than saving one you meant to abandon, and Esc is there.
                        onActiveFocusChanged: if (!activeFocus && rowRoot.editing) titleEdit.save()
                    }

                    Text {
                        visible: rowRoot.late
                        text: rowRoot.task ? TaskService.lateLabel(rowRoot.task.due) : ""
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 10
                        color: AppearanceService.colError
                    }
                }

                // Due badge
                Rectangle {
                    visible: rowRoot.task && rowRoot.task.due > 0 && !rowRoot.late
                    implicitWidth: dueLabel.implicitWidth + 14
                    implicitHeight: 20
                    radius: 10
                    color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

                    Text {
                        id: dueLabel
                        anchors.centerIn: parent
                        text: rowRoot.task ? TaskService.dueLabel(rowRoot.task.due) : ""
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 10
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }

                // Push a task an hour out without opening anything.
                Rectangle {
                    visible: rowHover.hovered && rowRoot.task && !rowRoot.task.done
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 12
                    color: snoozeHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                               : "transparent"

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "schedule"
                        iconSize: 14
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    HoverHandler { id: snoozeHover }
                    TapHandler {
                        onTapped: if (rowRoot.task)
                            TaskService.setDue(rowRoot.task.id, TaskService.inMinutes(60))
                    }
                }

                Rectangle {
                    visible: rowHover.hovered
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 12
                    color: delHover.hovered ? Qt.alpha(AppearanceService.colError, 0.18)
                                            : "transparent"

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "delete"
                        iconSize: 14
                        color: delHover.hovered ? AppearanceService.colError
                                                : AppearanceService.colOnSurfaceVariant
                    }

                    HoverHandler { id: delHover }
                    TapHandler {
                        onTapped: if (rowRoot.task) TaskService.removeTask(rowRoot.task.id)
                    }
                }
            }
        }
    }
}
