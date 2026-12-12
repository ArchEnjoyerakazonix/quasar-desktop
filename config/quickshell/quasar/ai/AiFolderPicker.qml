pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"

/**
 * AiFolderPicker.qml — откуда агент будет работать.
 *
 * Спрашиваем до первого слова, а не потом: рабочий каталог задаётся при
 * запуске процесса и на лету не меняется. Агент, поднятый не в том месте,
 * пришлось бы поднимать заново, а первый его ход стоит секунд.
 */
ColumnLayout {
    id: root

    spacing: 8

    /// Каталог выбран, и человек хочет вернуться к прошлому разговору в нём.
    /// Список прошлых живёт этажом выше, поэтому просим показать его оттуда.
    signal sessionsRequested()

    /// Путь, который сейчас проверяется, и жалоба, если проверка не прошла.
    property string pending: ""
    property string complaint: ""

    Process {
        id: check
        onExited: (code) => {
            if (code === 0) {
                root.complaint = "";
                AiService.openFolder(root.pending, "", "");
                pathInput.text = "";
            } else {
                root.complaint = "нет такого каталога: " + root.pending;
            }
            root.pending = "";
        }
    }

    /// Куда предлагаем: недавние и домашний, больше ничего.
    ///
    /// Обход каталогов проектов отсюда убран намеренно. Он выкладывал два
    /// десятка строк, среди которых нужная терялась, а нужная почти всегда
    /// одна из двух последних. Новый каталог добавляется вводом пути — и
    /// сразу становится недавним.
    readonly property var choices: {
        const out = [];
        const seen = ({});
        const add = (path, note) => {
            const p = String(path).replace(/\/+$/, "");
            if (p.length === 0 || seen[p])
                return;
            seen[p] = true;
            out.push({ path: p, note: note });
        };
        const recent = AiService.recentFolders || [];
        for (let i = 0; i < recent.length; i++)
            add(recent[i], "recent");
        add(Quickshell.env("HOME"), "home");
        return out;
    }

    Text {
        Layout.fillWidth: true
        text: "Where should " + (AiService.mode ? AiService.mode.title : "the agent") + " work?"
        color: AppearanceService.colOnSurface
        font.family: AppearanceService.fontFamily
        font.pixelSize: 13
        font.weight: Font.Medium
        wrapMode: Text.Wrap
    }

    Text {
        Layout.fillWidth: true
        text: "The folder belongs to the conversation: the agent is started inside it, "
            + "and changing it later starts a new one. Pick a folder to start fresh, "
            + "or continue what you were doing there."
        color: AppearanceService.colOnSurfaceVariant
        font.family: AppearanceService.fontFamily
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 3
        model: root.choices

        delegate: Rectangle {
            id: row
            required property var modelData

            width: list.width
            height: 34
            radius: 7
            color: rowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                    : Qt.alpha(AppearanceService.colOnSurface, 0.05)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    // Обрезаем слева: хвост пути говорит, что это за каталог,
                    // а начало у всех одинаковое.
                    text: row.modelData.path
                    elide: Text.ElideLeft
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 12
                }

                // Продолжить и вернуться к прошлому — прямо здесь, а не после
                // выбора каталога. Разговор живёт в каталоге, и спрашивать
                // «где» отдельно от «какой» значит спрашивать дважды об одном.
                Repeater {
                    model: [
                        { key: "continue", label: "continue", on: AiService.canContinue },
                        { key: "past",     label: "past…",    on: AiService.canResume }
                    ]

                    delegate: Rectangle {
                        id: act
                        required property var modelData

                        // Показываем только под курсором: на покое строка —
                        // это путь, и две подписи рядом с ним превращают
                        // список в частокол.
                        visible: act.modelData.on && rowHover.hovered
                        implicitWidth: actLabel.implicitWidth + 12
                        implicitHeight: 20
                        radius: 6
                        color: actHover.hovered
                               ? Qt.alpha(AppearanceService.colOnSurface, 0.18)
                               : Qt.alpha(AppearanceService.colOnSurface, 0.10)

                        Text {
                            id: actLabel
                            anchors.centerIn: parent
                            text: act.modelData.label
                            color: AppearanceService.colOnSurface
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 10
                        }

                        HoverHandler { id: actHover }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (act.modelData.key === "continue") {
                                    AiService.openFolder(row.modelData.path,
                                                         "continue", "");
                                } else {
                                    // Сначала каталог, потом список: он
                                    // показывает разговоры того каталога, где
                                    // агент стоит, и пустым иначе и будет.
                                    AiService.openFolder(row.modelData.path, "", "");
                                    root.sessionsRequested();
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: row.modelData.note.length > 0 && !rowHover.hovered
                    text: row.modelData.note
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 10
                }
            }

            HoverHandler { id: rowHover }

            MouseArea {
                anchors.fill: parent
                // Ниже кнопок: иначе он забирает нажатия себе, и «continue»
                // открывал бы чистый лист — ровно то, чего не просили.
                z: -1
                cursorShape: Qt.PointingHandCursor
                onClicked: AiService.openFolder(row.modelData.path, "", "")
            }
        }
    }

    // Любой другой путь. Выбиралки файлов нет намеренно: она тянет за собой
    // чужое приложение, а путь всё равно чаще вставляют, чем выбирают мышью.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 34
        radius: 8
        color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

        TextField {
            id: pathInput
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            placeholderText: "…or type a path"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 12
            background: null

            // Пока правят путь, старая жалоба ни о чём: она про прошлый ввод.
            onTextChanged: root.complaint = ""

            onAccepted: {
                const raw = pathInput.text.trim();
                if (raw.length === 0)
                    return;
                // ~ разворачиваем сами: его раскрывает оболочка, а мы запускаем
                // процесс напрямую, и агент получил бы каталог с тильдой.
                const path = raw.indexOf("~") === 0
                    ? Quickshell.env("HOME") + raw.slice(1)
                    : raw;
                // Сначала проверяем, что каталог есть.
                //
                // Без этого опечатка принималась молча: агент поднимался в
                // несуществующем месте, панель навсегда застревала на
                // «starting…», а путь оставался первым в недавних и
                // подставлялся сам при каждом открытии. Стоило это живого
                // `/home/projects` вместо `/home/example/Projects`.
                root.pending = path;
                check.command = ["test", "-d", path];
                check.running = true;
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: root.complaint.length > 0
        text: root.complaint
        color: AppearanceService.colError
        font.family: AppearanceService.fontFamily
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
}
