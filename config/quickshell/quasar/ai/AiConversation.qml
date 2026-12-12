pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "../services"

/// Переписка и поле ввода. Общий кусок: карточка — это рамка вокруг него.
ColumnLayout {
    id: root

    spacing: 8

    // Когда агента нет, это и есть содержимое панели, а не приписка снизу:
    // разговора всё равно не будет, пока его не поставят.
    AiSetupCard { Layout.fillWidth: true }

    /// Пузырь заводится пустым заранее — в него потом льётся ответ. Если ход
    /// оборвался, не начавшись (агент отказал на своём же вызове инструмента),
    /// пустой пузырь так и остаётся на экране полосой ни о чём. Показываем
    /// только то, в чём есть текст: чинить это в самом состоянии значило бы
    /// трогать место, куда льётся поток, ради чисто показной мелочи.
    readonly property var shown:
        (AiService.messages || []).filter(m => String(m.text).trim().length > 0)

    AiSessionList {
        id: sessions
        visible: root.sessionsOpen
        Layout.fillWidth: true
        Layout.fillHeight: true

        onDismissed: root.sessionsOpen = false
        onPicked: (sessionId) => {
            AiService.resumeSession(sessionId);
            root.sessionsOpen = false;
        }
    }

    ListView {
        id: list
        visible: !root.sessionsOpen
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 6
        model: root.shown
        onCountChanged: list.positionViewAtEnd()

        delegate: Rectangle {
            required property var modelData
            width: list.width
            implicitHeight: body.implicitHeight + 14
            radius: 8
            // Отказ в разрешении — не ошибка и не ответ: агент просил, ему не
            // дали. Цвет отдельный, потому что и делать с ним надо другое —
            // не повторять запрос, а поменять уровень строкой ниже.
            color: modelData.role === "user"
                ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                : (modelData.role === "error"
                    ? Qt.alpha(AppearanceService.colError, 0.18)
                    : (modelData.role === "denied"
                        ? Qt.alpha(AppearanceService.colTertiary, 0.20)
                        : Qt.alpha(AppearanceService.colOnSurface, 0.06)))

            Text {
                id: body
                anchors.fill: parent
                anchors.margins: 7
                text: modelData.text
                wrapMode: Text.Wrap
                color: AppearanceService.colOnSurface
                font.family: AppearanceService.fontFamily
                font.pixelSize: 13
                // Размышление тише ответа: это подсобный текст, а не результат.
                opacity: modelData.role === "thought" ? 0.6 : 1.0
            }
        }
    }

    // Связь оборвалась: переписка остаётся, возврат одной кнопкой.
    Rectangle {
        visible: AiService.broken
        Layout.fillWidth: true
        implicitHeight: 30
        radius: 8
        color: Qt.alpha(AppearanceService.colError, 0.14)

        Text {
            anchors.centerIn: parent
            text: "Agent disconnected — click to resume"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 12
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: AiService.reconnect()
        }
    }

    // Подъём агента показывается отдельно от «думает»: замерено, что первый
    // ответ может идти десятки секунд, и молчащая панель выглядит зависшей.
    Text {
        visible: AiService.starting
        Layout.fillWidth: true
        text: "starting " + (AiService.mode ? AiService.mode.title : "agent") + "…"
        color: AppearanceService.colOnSurfaceVariant
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
    }

    readonly property string permissionTitle: {
        const levels = AiService.permissionLevels || [];
        for (let i = 0; i < levels.length; i++) {
            if (levels[i].id === AiService.permission)
                return levels[i].title;
        }
        return "—";
    }

    function cyclePermission(): void {
        const levels = AiService.permissionLevels || [];
        if (levels.length < 2)
            return;
        let at = 0;
        for (let i = 0; i < levels.length; i++) {
            if (levels[i].id === AiService.permission) { at = i; break; }
        }
        AiService.setPermission(AiService.modeId,
                                levels[(at + 1) % levels.length].id);
    }

    /// Команда набирается первым словом и только первым: как только появился
    /// пробел, команда уже выбрана, и список мешал бы набирать довод.
    readonly property bool commandMode: input.text.indexOf("/") === 0
        && input.text.indexOf(" ") === -1

    AiCommandPopup {
        id: commands
        Layout.fillWidth: true
        visible: root.commandMode
        query: input.text

        onPicked: (name) => {
            // Пробел в конце не украшение: почти у всех команд есть довод, и
            // без пробела его пришлось бы дописывать вручную. А ещё он гасит
            // список — слово уже выбрано.
            input.text = "/" + name + " ";
            input.cursorPosition = input.text.length;
        }
    }

    /// Открыт ли список прошлых разговоров. Заменяет переписку, как выбор
    /// каталога: это тоже «до разговора», а не «вместе с ним».
    property bool sessionsOpen: false
    onSessionsOpenChanged: {
        if (root.sessionsOpen)
            sessions.reload();
    }

    // Сам разговор: начать заново, продолжить последний, взять прошлый.
    // Здесь, а не в шапке: шапка про то, с кем говоришь, а эта полоса — про
    // то, какой именно разговор идёт, рядом с каталогом и разрешениями.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 26
        radius: 8
        color: Qt.alpha(AppearanceService.colOnSurface, 0.05)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 5
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: "Conversation"
                color: AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
            }

            Repeater {
                model: [
                    { key: "new",      label: "New",      on: true },
                    { key: "continue", label: "Continue", on: AiService.canContinue },
                    { key: "past",     label: "Past…",    on: AiService.canResume }
                ]

                delegate: Rectangle {
                    id: act
                    required property var modelData

                    visible: act.modelData.on
                    implicitWidth: actLabel.implicitWidth + 14
                    implicitHeight: 20
                    radius: 6
                    color: actHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.16)
                                            : Qt.alpha(AppearanceService.colOnSurface, 0.08)

                    Text {
                        id: actLabel
                        anchors.centerIn: parent
                        text: act.modelData.label
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 11
                    }

                    HoverHandler { id: actHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const key = act.modelData.key;
                            if (key === "new")
                                AiService.newConversation();
                            else if (key === "continue")
                                AiService.continueLast();
                            else
                                root.sessionsOpen = true;
                        }
                    }
                }
            }
        }
    }

    // Где агент работает. Рядом с уровнем разрешений, потому что это вторая
    // половина того же вопроса: что агенту можно и где.
    Rectangle {
        visible: AiService.cwd.length > 0
        Layout.fillWidth: true
        implicitHeight: 26
        radius: 8
        color: folderHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                   : Qt.alpha(AppearanceService.colOnSurface, 0.05)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 9
            width: parent.width - 18
            text: AiService.cwd
            // Слева, а не справа: у всех путей одинаковое начало и разный хвост.
            elide: Text.ElideLeft
            color: AppearanceService.colOnSurfaceVariant
            font.family: AppearanceService.fontFamily
            font.pixelSize: 11
        }

        HoverHandler { id: folderHover }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            // Снять каталог значит вернуться к выбору. Сама переписка при этом
            // не трогается: сотрёт её только выбор другого каталога.
            onClicked: AiService.clearCwd(AiService.modeId)
        }
    }

    // Уровень разрешений. Прямо над полем ввода, а не в настройках: именно
    // здесь человек узнаёт, что агенту не дали, и здесь же должен мочь это
    // изменить. Скрыт, когда выбора нет: у hermes разрешения живут в
    // протоколе, а не во флаге запуска.
    Rectangle {
        visible: AiService.permissionLevels.length > 1
        Layout.fillWidth: true
        implicitHeight: 26
        radius: 8
        color: permHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                 : Qt.alpha(AppearanceService.colOnSurface, 0.05)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 9
            width: parent.width - 18
            text: "Permissions: " + root.permissionTitle
            color: AppearanceService.colOnSurfaceVariant
            font.family: AppearanceService.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        HoverHandler { id: permHover }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            // Перебор по кругу, а не список: уровней два-три, и всплывающий
            // список ради трёх строк здесь дороже самой задачи.
            onClicked: root.cyclePermission()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: input.implicitHeight + 16
        radius: 10
        color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

        TextArea {
            id: input
            anchors.fill: parent
            anchors.margins: 8
            wrapMode: TextArea.Wrap
            placeholderText: AiService.sendOnEnter ? "Ask anything…"
                                                   : "Ask anything… (Ctrl+Enter to send)"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 13
            background: null

            Keys.onPressed: (event) => {
                // Пока открыт список команд, стрелки и ввод принадлежат ему:
                // иначе стрелка вверх уводила бы курсор по тексту, а ввод
                // отправлял бы агенту недописанное имя команды.
                if (root.commandMode) {
                    if (event.key === Qt.Key_Down) {
                        commands.move(1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Up) {
                        commands.move(-1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Tab
                            || event.key === Qt.Key_Return
                            || event.key === Qt.Key_Enter) {
                        // Не выбралось — значит список пуст, и тогда это
                        // обычный текст: пусть уходит агенту как набрано.
                        if (commands.accept()) {
                            event.accepted = true;
                            return;
                        }
                    }
                }

                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    // Shift+Enter переносит строку всегда: это привычка, и
                    // ломать её ради настройки незачем. Сама настройка решает
                    // другое — отправляет ли голый Enter или нужен Ctrl.
                    const withCtrl = Boolean(event.modifiers & Qt.ControlModifier);
                    const plain = !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier));
                    const sends = AiService.sendOnEnter ? plain : withCtrl;
                    if (sends) {
                        AiService.send(input.text);
                        input.text = "";
                        event.accepted = true;
                    }
                }
            }
        }
    }
}
