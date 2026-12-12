pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * AiPanel.qml — разговор с агентом, вкладкой левой шторки.
 *
 * Раньше это было своё окно у левого края под кнопкой AI на баре. Теперь
 * окном владеет LeftCenter, а здесь только содержимое: у шторки и панели была
 * одна и та же полоса экрана, и две поверхности на одном месте только
 * вытесняли друг друга.
 *
 * Клавиатура достаётся полю ввода от окна шторки, которое просит её
 * OnDemand, — по той же причине, по какой у панели было своё окно: бар
 * клавиатуру не запрашивает.
 */
Item {
    id: root

    /// Вкладку сейчас видно. Шторка выставляет это сама.
    property bool active: false

    /// Показана ли подсказка про отсутствующее приложение. Гаснет при
    /// смене режима: у другого агента приложение может быть на месте.
    property bool appHintShown: false

    Connections {
        target: AiService
        function onModeIdChanged() { root.appHintShown = false; }
    }

    // Агент поднимается при открытии вкладки, а не при первом запросе: подъём
    // занимает секунды, и пусть они уйдут, пока человек печатает.
    onActiveChanged: {
        if (!root.active)
            return;
        // Проверяем наличие агентов при каждом открытии, а не один раз при
        // запуске шелла: агента могли поставить минуту назад из этой же
        // панели, и требовать перезапуск ради этого — грубо.
        // Разворот при открытии — настройка, а не память о прошлом разе:
        // иначе панель однажды открылась бы во весь экран без причины.
        GlobalService.aiPanelExpanded = AiService.openExpanded;
        AiModes.probeAgain();
        // Скилл могли положить минуту назад — обходим каталоги заново по той
        // же причине, по какой заново ищем самих агентов.
        AiCommands.rescan();
        AiService.reuseFolderIfAsked();
        AiService.warmUp();
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        AiModeChips {
            Layout.fillWidth: true
            onAppMissing: root.appHintShown = true
        }

        // Приложения нет. Говорим, где его взять, и не делаем вид,
        // что можем поставить его сами: все четыре ставятся из своих
        // мест, и половина требует согласия с условиями.
        Rectangle {
            visible: root.appHintShown
            Layout.fillWidth: true
            implicitHeight: hintRow.implicitHeight + 14
            radius: 8
            color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

            RowLayout {
                id: hintRow
                anchors.fill: parent
                anchors.margins: 7
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: AiService.appHint()
                    wrapMode: Text.Wrap
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    text: "×"
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 15

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.appHintShown = false
                    }
                }
            }
        }

        // Пока каталог не выбран, разговора нет — и показывать поле
        // ввода было бы обманом: отправить в нём всё равно нельзя.
        AiFolderPicker {
            visible: AiService.needsFolder
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Каталог уже выбран, дальше показывает разговоры в нём
            // тот, кто их показывает всегда.
            onSessionsRequested: conversation.sessionsOpen = true
        }

        AiConversation {
            id: conversation
            visible: !AiService.needsFolder
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
