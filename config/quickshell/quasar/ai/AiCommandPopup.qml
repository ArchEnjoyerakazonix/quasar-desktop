pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * AiCommandPopup.qml — что агент понимает, показанное по набранной «/».
 *
 * Список не свой: он приходит от самого агента или из его каталогов, через
 * AiCommands. Здесь только показ и выбор.
 */
Rectangle {
    id: root

    /// Набранное вместе с косой чертой — фильтр приходит снаружи, чтобы поле
    /// ввода осталось единственным владельцем текста.
    property string query: ""
    property int current: 0

    signal picked(string name)

    readonly property var items: AiService.commandsMatching(root.query)
    readonly property int rowHeight: 34

    // Высота по содержимому, но не во весь экран: у agy полторы сотни
    // скиллов, и список на всю панель закрыл бы и переписку, и поле ввода.
    implicitHeight: Math.min(root.items.length, 6) * root.rowHeight + 8
    radius: 10
    color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.98)
    border.width: 1
    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.7)

    onQueryChanged: root.current = 0

    function clampCurrent(): void {
        if (root.items.length === 0)
            root.current = 0;
        else if (root.current >= root.items.length)
            root.current = root.items.length - 1;
        else if (root.current < 0)
            root.current = 0;
    }

    function move(delta: int): void {
        if (root.items.length === 0)
            return;
        // По кругу: список короткий, и упираться в край незачем.
        root.current = (root.current + delta + root.items.length) % root.items.length;
        view.positionViewAtIndex(root.current, ListView.Contain);
    }

    function accept(): bool {
        root.clampCurrent();
        if (root.items.length === 0)
            return false;
        root.picked(root.items[root.current].name);
        return true;
    }

    ListView {
        id: view
        anchors.fill: parent
        anchors.margins: 4
        clip: true
        model: root.items
        currentIndex: root.current
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index

            width: view.width
            height: root.rowHeight
            radius: 7
            color: row.index === root.current
                ? Qt.alpha(AppearanceService.colPrimary, 0.20)
                : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    text: "/" + row.modelData.name
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }

                Text {
                    // Описание сжимается первым: имя команды нужно целиком,
                    // а описание читается и обрезанным.
                    Layout.fillWidth: true
                    text: row.modelData.hint.length > 0
                        ? row.modelData.hint
                        : row.modelData.description
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onEntered: root.current = row.index
                onClicked: root.picked(row.modelData.name)
            }
        }
    }

    // Команд нет — так и говорим. Пустая рамка выглядела бы поломкой.
    Text {
        anchors.centerIn: parent
        visible: root.items.length === 0
        text: AiService.commands.length === 0
            ? AiCommands.emptyReason(AiService.modeId)
            : "nothing matches"
        color: AppearanceService.colOnSurfaceVariant
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
    }
}
