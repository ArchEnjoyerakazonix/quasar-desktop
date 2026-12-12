pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "../services"
import "../widgets"

/**
 * NotificationsCard.qml — the panel's inbox: what came in, and what is owed.
 *
 * The banners disappear on a timer whether or not anyone read them, so a missed
 * notification used to be simply lost. A full-height panel has the room to keep
 * them, which is most of the reason to make it full height.
 *
 * That room is shared with the planner. Notifications and tasks answer the same
 * question -- what still wants me -- so they are two tabs of one card rather
 * than two cards competing for the bottom of the panel. The switch sits under
 * the list: it is a place you go once, not a control you keep reaching for.
 *
 * Tasks are shown and ticked off here, never typed: this surface asks for no
 * keyboard focus. Writing one is what the planner panel on the bar is for.
 */
CCCard {
    id: card

    contentItem: layout

    /// "notifications" | "tasks"
    property string tab: "notifications"

    /// Потолок списка в точках.
    ///
    /// Высота карточки от числа уведомлений больше не зависит: всё, что выше
    /// потолка, прокручивается внутри. Значение приходит от панели и считается
    /// от высоты экрана — на большом мониторе видно больше строк.
    property int listMaxHeight: 280

    /// Сколько места карточке дали снизу панели, целиком. -1 — не дали, и
    /// тогда действует listMaxHeight.
    ///
    /// Список растёт до низа панели, а не упирается в четверть экрана, под
    /// которой оставалась пустая полоса. Считается без петли: доступная высота
    /// приходит снаружи и от высоты карточки не зависит, а собственный «хром»
    /// (шапка, переключатель, отступы) складывается из частей, которые от
    /// списка тоже не зависят. Прошлая попытка растянуть карточку брала размер
    /// от числа, в которое входила её же высота, и раскладка пересчитывалась
    /// каждый кадр — полъядра.
    property real availableHeight: -1

    readonly property real chrome: card.padding * 2
        + headerRow.implicitHeight + switchBar.implicitHeight + 2
        + layout.spacing * 3

    readonly property int listCeiling: card.availableHeight > 0
        ? Math.max(card.listMaxHeight, Math.floor(card.availableHeight - card.chrome))
        : card.listMaxHeight

    /// Ручка у правого края. Показывается только когда списку есть куда ехать,
    /// и остаётся на виду, а не проявляется от прикосновения: за неё тянут.
    /// Своё начертание у карточки: оболочка перешла на Adwaita Sans, а
    /// уведомления оставлены в Noto Sans, которым они и выглядели раньше, —
    /// так попросили. Тексты карточки берут его через CardText.
    readonly property string face: "Noto Sans"

    component CardText: StyledText {
        font.family: card.face
    }

    component ListScrollBar: ScrollBar {
        policy: ScrollBar.AsNeeded
        active: true
        // Ширина полосы минус её собственные отступы — это и есть толщина
        // ручки. По умолчанию padding съедал от шести точек четыре, и вместо
        // ручки оставался волосок, за который не ухватишься.
        implicitWidth: 10
        padding: 2
        contentItem: Rectangle {
            implicitWidth: 6
            radius: 3
            color: Qt.alpha(AppearanceService.colOnSurfaceVariant,
                            parent.pressed ? 0.9 : (parent.hovered ? 0.7 : 0.45))
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }
    }

    readonly property var items: NotificationService.notifications || []

    /// «сейчас», «5 мин», «14:32», «вчера», «12.09» — время как на телефоне.
    function ago(ms: real): string {
        if (!ms)
            return "";
        const d = new Date(ms), now = new Date();
        const s = (now - d) / 1000;
        if (s < 60) return LocaleService.t("quick.time_now", "now");
        if (s < 3600) return Math.floor(s / 60) + LocaleService.t("quick.time_min", "m");
        if (d.toDateString() === now.toDateString())
            return Qt.formatTime(d, "hh:mm");
        const y = new Date(now); y.setDate(now.getDate() - 1);
        if (d.toDateString() === y.toDateString())
            return LocaleService.t("quick.time_yesterday", "yesterday");
        return Qt.formatDate(d, "dd.MM");
    }
    readonly property bool onTasks: card.tab === "tasks"

    // Overdue first, then today, then the rest -- the planner's own order,
    // flattened, because a card this size has no room for section headings.
    readonly property var taskItems: {
        const _ = TaskService.revision;
        return TaskService.overdue
            .concat(TaskService.today)
            .concat(TaskService.upcoming)
            .concat(TaskService.someday);
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 8

        // ---- header ---------------------------------------------------------
        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            spacing: 8

            CardText {
                // This is the last section of the panel and the only one whose
                // title has to be read rather than glanced at: at 11 px it sat
                // below its own list items.
                text: card.onTasks ? LocaleService.t("quick.tasks", "Задачи") : LocaleService.t("quick.notifications", "Уведомления")
                font.pixelSize: AppearanceService.fontSize.medium
                font.weight: AppearanceService.fontWeight.sectionTitle
                color: AppearanceService.colOnSurface
            }

            // Silence is different from nothing to say, and it is the only
            // thing the removed empty-state line told you that an empty list
            // cannot.
            MaterialSymbol {
                visible: !card.onTasks && NotificationService.dnd
                iconSize: 14
                text: "do_not_disturb_on"
                color: AppearanceService.colOnSurfaceVariant
            }

            // Просто число рядом с заголовком. Пилюля вокруг него читалась как
            // кнопка или непрочитанное, хотя это всего лишь счётчик.
            CardText {
                id: countBadge

                readonly property int count: card.onTasks ? card.taskItems.length
                                                          : card.items.length
                readonly property bool alarming: card.onTasks && TaskService.overdueCount > 0

                visible: countBadge.count > 0
                text: countBadge.count
                font.pixelSize: AppearanceService.fontSize.medium
                font.features: { "tnum": 1 }
                color: countBadge.alarming ? AppearanceService.colError
                                           : Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.8)
            }

            Item { Layout.fillWidth: true }

            // «Не беспокоить» здесь, а не только плиткой в панели: человек
            // ищет его там, где видит уведомления. Плитка остаётся и
            // показывает то же самое — состояние у них одно.
            Rectangle {
                id: dndBtn
                visible: !card.onTasks

                implicitWidth: dndLabel.implicitWidth + 16
                implicitHeight: 24
                radius: 6
                color: NotificationService.dnd
                    ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                    : (dndHover.hovered ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2)
                                        : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35))
                border.width: 1
                border.color: NotificationService.dnd
                    ? Qt.alpha(AppearanceService.colPrimary, 0.5)
                    : (dndHover.hovered ? Qt.alpha(AppearanceService.colOutlineVariant, 0.35)
                                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.25))

                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                Behavior on border.color { ColorAnimation { duration: AppearanceService.anim.fast } }

                CardText {
                    id: dndLabel
                    anchors.centerIn: parent
                    text: NotificationService.dnd ? LocaleService.t("quick.muted", "Без звука") : LocaleService.t("quick.mute", "Заглушить")
                    font.family: "JetBrainsMono Nerd Font, JetBrains Mono, monospace"
                    font.pixelSize: 11
                    font.weight: NotificationService.dnd ? Font.DemiBold : Font.Normal
                    color: NotificationService.dnd ? AppearanceService.colPrimary
                                                   : AppearanceService.colOnSurfaceVariant
                }

                HoverHandler { id: dndHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: NotificationService.setDnd(!NotificationService.dnd) }
            }

            // One action, whichever tab is up: clear the notifications, or
            // clear out the tasks already finished.
            Rectangle {
                id: clearBtn

                readonly property bool armed: card.onTasks
                    ? TaskService.completed.length > 0
                    : card.items.length > 0

                visible: clearBtn.armed
                implicitWidth: clearLabel.implicitWidth + 16
                implicitHeight: 24
                radius: 6
                color: clearHover.hovered ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2)
                                          : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35)
                border.width: 1
                border.color: clearHover.hovered ? Qt.alpha(AppearanceService.colOutlineVariant, 0.35)
                                                 : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                Behavior on border.color { ColorAnimation { duration: AppearanceService.anim.fast } }

                CardText {
                    id: clearLabel
                    anchors.centerIn: parent
                    text: card.onTasks ? LocaleService.t("quick.clear_done", "Очистить готовые") : LocaleService.t("quick.clear", "Очистить")
                    font.family: "JetBrainsMono Nerd Font, JetBrains Mono, monospace"
                    font.pixelSize: 11
                    color: AppearanceService.colOnSurfaceVariant
                }

                HoverHandler { id: clearHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: card.onTasks ? TaskService.clearCompleted()
                                           : NotificationService.clearHistory()
                }
            }
        }

        // No empty-state line. An empty list says "nothing here" by being
        // empty -- spelling it out cost a row of type and left the switch
        // stranded in the middle of the card. Do-not-disturb is the one state
        // worth announcing, and the header badge carries it below.

        // ---- список -----------------------------------------------------------
        //
        // Раньше строки просто добавлялись в колонку: шесть штук подряд, и
        // карточка росла вместе с ними. Панель переставала помещаться в экран,
        // листать приходилось её целиком — вместе с тумблерами и регуляторами,
        // которые в этот момент уезжали наверх, — а нижние уведомления всё
        // равно оказывались за краем.
        //
        // Теперь у списка есть потолок. Высота карточки от числа уведомлений не
        // зависит вовсе, а всё, что выше потолка, прокручивается внутри: ручкой
        // у правого края или колесом. Обрезать список до шести штук больше не
        // нужно — видно каждое.
        Item {
            id: listBox

            readonly property int rows: card.onTasks ? card.taskItems.length : card.items.length
            readonly property real contentReach: card.onTasks ? taskList.contentHeight
                                                              : notifList.contentHeight

            Layout.fillWidth: true
            visible: listBox.rows > 0
            implicitHeight: Math.min(listBox.contentReach, card.listCeiling)

            ListView {
                id: notifList

                anchors.fill: parent
                visible: !card.onTasks
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                // Колесо забирает только тот список, которому есть куда ехать.
                // Иначе он глотал прокрутку всей панели, стоя при этом на месте.
                interactive: notifList.contentHeight > notifList.height
                model: card.onTasks ? [] : card.items

                ScrollBar.vertical: ListScrollBar {}

                delegate: Rectangle {
                    id: row
                    required property var modelData

                    /// Картинка слева: аватар из самого уведомления (Telegram
                    /// кладёт туда отправителя), иначе значок приложения. Имя
                    /// значка вида «telegram» — не путь, и Image его не
                    /// загрузит, поэтому оно идёт через тему значков.
                    readonly property string picture: {
                        const img = String(row.modelData.image || "");
                        if (img.length > 0)
                            return img;
                        const icon = String(row.modelData.appIcon || "");
                        if (icon.length === 0)
                            return "";
                        if (icon.startsWith("/"))
                            return "file://" + icon;
                        if (icon.indexOf("://") > 0)
                            return icon;
                        return Quickshell.iconPath(icon, true);
                    }
                    readonly property string source: String(row.modelData.appName || "")

                    width: notifList.width - 12
                    implicitHeight: rowLayout.implicitHeight + 20
                    radius: AppearanceService.rounding.medium
                    color: rowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                                            : Qt.alpha(AppearanceService.colOnSurface, 0.04)
                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                    RowLayout {
                        id: rowLayout
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        // Аватар или значок. Нет ни того ни другого — первая
                        // буква приложения на круге, чтобы строки стояли ровной
                        // колонкой, а не прыгали по отступу.
                        Item {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                visible: pic.status !== Image.Ready
                                color: Qt.alpha(AppearanceService.colPrimary, 0.18)

                                CardText {
                                    anchors.centerIn: parent
                                    text: (row.source || row.modelData.summary || "?").charAt(0).toUpperCase()
                                    font.pixelSize: AppearanceService.fontSize.normal
                                    font.weight: Font.DemiBold
                                    color: AppearanceService.colPrimary
                                }
                            }

                            Image {
                                id: pic
                                anchors.fill: parent
                                source: row.picture
                                sourceSize.width: 64
                                sourceSize.height: 64
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: status === Image.Ready
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: picMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }
                            }

                            Rectangle {
                                id: picMask
                                anchors.fill: parent
                                radius: width / 2
                                visible: false
                                layer.enabled: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            // Откуда и когда — мелко и сверху, как подпись, а не
                            // третьей строкой под текстом, где её не искали.
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                CardText {
                                    Layout.fillWidth: true
                                    text: row.source
                                    visible: row.source.length > 0
                                    font.pixelSize: AppearanceService.fontSize.tiny
                                    color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.85)
                                    elide: Text.ElideRight
                                }
                                Item { Layout.fillWidth: true; visible: row.source.length === 0 }

                                CardText {
                                    visible: !rowHover.hovered
                                    text: card.ago(row.modelData.time)
                                    font.pixelSize: AppearanceService.fontSize.tiny
                                    color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                                }

                                MaterialSymbol {
                                    visible: rowHover.hovered
                                    iconSize: 15
                                    text: "close"
                                    color: AppearanceService.colOnSurfaceVariant

                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        onTapped: NotificationService.dismiss(row.modelData.id)
                                    }
                                }
                            }

                            CardText {
                                Layout.fillWidth: true
                                text: row.modelData.summary || row.modelData.appName || LocaleService.t("quick.notification_singular", "Notification")
                                font.pixelSize: AppearanceService.fontSize.small
                                font.weight: Font.DemiBold
                                // Urgency used to be a 6 px dot in front of every
                                // row. Only critical is worth saying, and the title
                                // itself can say it.
                                color: Number(row.modelData.urgency) === 2
                                    ? AppearanceService.colError : AppearanceService.colOnSurface
                                elide: Text.ElideRight
                            }

                            CardText {
                                Layout.fillWidth: true
                                visible: String(row.modelData.body || "") !== ""
                                text: String(row.modelData.body || "").replace(/<[^>]*>/g, "")
                                font.pixelSize: AppearanceService.fontSize.small
                                color: AppearanceService.colOnSurfaceVariant
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                                lineHeight: 1.1
                            }
                        }
                    }

                    HoverHandler { id: rowHover }
                }
            }

            // ---- задачи ---------------------------------------------------
            // Тот же потолок и та же ручка: список тут живёт по тем же
            // правилам, и обрезка «+N ещё в планировщике» больше не нужна.
            ListView {
                id: taskList

                anchors.fill: parent
                visible: card.onTasks
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                interactive: taskList.contentHeight > taskList.height
                model: card.onTasks ? card.taskItems : []

                ScrollBar.vertical: ListScrollBar {}

                delegate: Rectangle {
                    id: taskRow
                    required property var modelData

                    readonly property bool late: taskRow.modelData.due > 0
                                              && taskRow.modelData.due < TaskService.now

                    width: taskList.width
                    implicitHeight: 36
                    radius: AppearanceService.rounding.medium
                    color: taskHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.07)
                                             : Qt.alpha(AppearanceService.colOnSurface, 0.035)
                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 16
                        spacing: 9

                        // Ticking one off is the one thing worth doing from here;
                        // everything else about a task belongs to the planner.
                        Rectangle {
                            implicitWidth: 16
                            implicitHeight: 16
                            radius: 5
                            color: checkHover.hovered ? Qt.alpha(AppearanceService.colPrimary, 0.18)
                                                      : "transparent"
                            border.width: 1.5
                            border.color: taskRow.late
                                ? Qt.alpha(AppearanceService.colError, 0.8)
                                : Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                            HoverHandler { id: checkHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: TaskService.toggleDone(taskRow.modelData.id) }
                        }

                        CardText {
                            Layout.fillWidth: true
                            text: taskRow.modelData.title
                            font.pixelSize: AppearanceService.fontSize.small
                            font.weight: AppearanceService.fontWeight.itemStrong
                            color: taskRow.modelData.priority === "high"
                                ? AppearanceService.colError : AppearanceService.colOnSurface
                            elide: Text.ElideRight
                        }

                        CardText {
                            visible: taskRow.modelData.due > 0
                            text: taskRow.late ? TaskService.lateLabel(taskRow.modelData.due)
                                               : TaskService.dueLabel(taskRow.modelData.due)
                            font.pixelSize: AppearanceService.fontSize.tiny
                            color: taskRow.late ? AppearanceService.colError
                                                : AppearanceService.colOnSurfaceVariant
                        }
                    }

                    HoverHandler { id: taskHover }
                }
            }
        }

        // ---- the switch -------------------------------------------------------
        Item { Layout.fillWidth: true; implicitHeight: 2 }

        Rectangle {
            id: switchBar
            Layout.fillWidth: true
            implicitHeight: 30
            radius: 15
            color: Qt.alpha(AppearanceService.colOnSurface, 0.05)

            Row {
                id: segments
                anchors.fill: parent
                anchors.margins: 3

                Repeater {
                    model: [
                        { key: "notifications", label: qsTr("Notifications") },
                        { key: "tasks",         label: qsTr("Tasks") }
                    ]

                    delegate: Rectangle {
                        id: seg

                        required property var modelData
                        readonly property bool active: card.tab === seg.modelData.key
                        readonly property int badge: seg.modelData.key === "tasks"
                            ? card.taskItems.length : card.items.length

                        width: segments.width / 2
                        height: segments.height
                        radius: height / 2
                        color: seg.active ? Qt.alpha(AppearanceService.colPrimary, 0.18)
                             : segHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.07)
                             : "transparent"
                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            CardText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: LocaleService.t("quick." + seg.modelData.key, seg.modelData.label)
                                font.pixelSize: AppearanceService.fontSize.small
                                font.weight: seg.active ? AppearanceService.fontWeight.itemStrong
                                                        : Font.Normal
                                color: seg.active ? AppearanceService.colPrimary
                                                  : AppearanceService.colOnSurfaceVariant
                            }

                            // The count only on the tab you are not looking at:
                            // the active one already has it in the header.
                            CardText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: seg.badge > 0 && !seg.active
                                text: seg.badge
                                font.family: AppearanceService.fontFamilyMono
                                font.pixelSize: AppearanceService.fontSize.tiny
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.8)
                            }
                        }

                        HoverHandler { id: segHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: card.tab = seg.modelData.key }
                    }
                }
            }
        }
    }
}
