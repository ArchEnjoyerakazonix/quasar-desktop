pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"

/**
 * AiSetupCard.qml — что делать, если агента нет.
 *
 * Эти настройки уезжают на чужие машины, где не установлено ничего. Пустая
 * панель без объяснений там выглядит поломкой, а не приглашением. Карточка
 * называет недостающее и даёт команду одной кнопкой.
 *
 * Установка и вход идут в терминале, а не молча в фоне: обе требуют согласия,
 * а вход — ещё и браузера. Прятать это от человека нельзя.
 */
Rectangle {
    id: root

    readonly property var mode: AiService.mode
    readonly property bool missing: Boolean(root.mode) && !AiModes.available(root.mode.id)

    visible: root.missing
    implicitHeight: col.implicitHeight + 28
    radius: 10
    color: Qt.alpha(AppearanceService.colOnSurface, 0.06)
    border.width: 1
    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.6)

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Text {
            Layout.fillWidth: true
            text: (root.mode ? root.mode.title : "This agent") + " is not installed"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }

        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.mode
                ? (root.mode.install.length > 0
                    ? root.mode.install
                    : String(root.mode.installHint || ""))
                : ""
            color: AppearanceService.colOnSurfaceVariant
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }

        RowLayout {
            spacing: 8

            // Кнопки нет, когда ставить нечем: у Hermes и Antigravity свои
            // установщики, и делать вид, что одна команда всё решит, нечестно.
            Rectangle {
                visible: Boolean(root.mode) && root.mode.install.length > 0
                implicitWidth: installLabel.implicitWidth + 22
                implicitHeight: 28
                radius: 6
                color: Qt.alpha(AppearanceService.colPrimary, 0.22)

                Text {
                    id: installLabel
                    anchors.centerIn: parent
                    text: "Install"
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AiService.installActive()
                }
            }

            Rectangle {
                implicitWidth: signLabel.implicitWidth + 22
                implicitHeight: 28
                radius: 6
                color: Qt.alpha(AppearanceService.colOnSurface, 0.10)

                Text {
                    id: signLabel
                    anchors.centerIn: parent
                    text: "Sign in"
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AiService.signInActive()
                }
            }

            Rectangle {
                implicitWidth: againLabel.implicitWidth + 22
                implicitHeight: 28
                radius: 6
                color: Qt.alpha(AppearanceService.colOnSurface, 0.10)

                Text {
                    id: againLabel
                    anchors.centerIn: parent
                    text: "Check again"
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AiModes.probeAgain()
                }
            }
        }
    }
}
