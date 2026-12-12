pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/// Ряд чипов с агентами. Недоступные погашены, а не спрятаны: исчезнувший
/// режим читается как поломка, погашенный — как «поставь это».
RowLayout {
    id: root
    spacing: 6

    /// Родного приложения нет — надо сказать, где его взять.
    signal appMissing()

    // Родное приложение режима. Слева от списка, а не справа: справа живёт
    // разворот, и две кнопки с разным смыслом рядом путались бы.
    Rectangle {
        id: appButton
        implicitWidth: 26
        implicitHeight: 26
        radius: 6
        color: Qt.alpha(AppearanceService.colOnSurface, 0.08)
        // Погашена, а не спрятана: спрятанная кнопка читается как «этого не
        // бывает», погашенная — как «поставь, и будет».
        opacity: AiService.appAvailable ? 1.0 : 0.45
        visible: Boolean(AiService.mode) && AiService.mode.appCommand.length > 0

        MaterialSymbol {
            anchors.centerIn: parent
            text: "open_in_new"
            iconSize: 15
            color: AppearanceService.colOnSurface
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (AiService.appAvailable)
                    AiService.openApp();
                else
                    root.appMissing();
            }
        }
    }

    Repeater {
        // Только включённые: убранный агент не занимает место в панели у
        // того, кто им не пользуется. Из кода он при этом никуда не девается
        // и настроек своих не теряет.
        model: AiService.enabledModes

        delegate: Rectangle {
            id: chip
            required property var modelData
            readonly property bool isCurrent: chip.modelData.id === AiService.modeId
            readonly property bool isAvailable: AiModes.available(chip.modelData.id)

            implicitWidth: label.implicitWidth + 18
            implicitHeight: 26
            radius: 13
            color: chip.isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                  : Qt.alpha(AppearanceService.colOnSurface, 0.08)
            opacity: chip.isAvailable ? 1.0 : 0.4

            Text {
                id: label
                anchors.centerIn: parent
                text: chip.modelData.title
                color: AppearanceService.colOnSurface
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: chip.isAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (chip.isAvailable)
                        AiService.setMode(chip.modelData.id);
                }
            }
        }
    }

    Item { Layout.fillWidth: true }

    // Разворот панели во весь экран. Раньше эта кнопка запускала чужое
    // приложение — то есть уводила из виджета вместо того, чтобы дать ему
    // место. Приложение теперь за своей кнопкой, слева.
    Rectangle {
        implicitWidth: 26
        implicitHeight: 26
        radius: 6
        color: GlobalService.aiPanelExpanded
            ? Qt.alpha(AppearanceService.colPrimary, 0.22)
            : Qt.alpha(AppearanceService.colOnSurface, 0.08)

        MaterialSymbol {
            anchors.centerIn: parent
            text: GlobalService.aiPanelExpanded ? "close_fullscreen" : "open_in_full"
            iconSize: 15
            color: AppearanceService.colOnSurface
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: GlobalService.aiPanelExpanded = !GlobalService.aiPanelExpanded
        }
    }
}
