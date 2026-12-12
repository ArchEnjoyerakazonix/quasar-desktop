pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

/**
 * CompanionMenu.qml — кнопка голосового собеседника.
 *
 * Состояние показано цветом точки, а не подписью: место в баре дорого, а
 * знать надо одно — слышит он сейчас или нет. Микрофон, который слушает
 * незаметно, прятать за иконкой нельзя.
 *
 * Щелчок поднимает и гасит. Правый затыкает на полуслове, не выключая слух:
 * перебить голосом нельзя, пока он слышит сам себя.
 */
BarTextButton {
    id: root

    required property string screenName

    title: LocaleService.t("bar.voice", "Voice")
    icon: "graphic_eq"
    widgetKey: "menu_companion"
    active: CompanionService.running
    onClicked: CompanionService.toggle()

    Rectangle {
        visible: CompanionService.running
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 2
        width: 6
        height: 6
        radius: 3
        color: {
            const state = CompanionService.state;
            if (state === "speaking") return AppearanceService.colPrimary;
            if (state === "acting")   return AppearanceService.colTertiary;
            if (state === "muted")    return AppearanceService.colOnSurfaceVariant;
            return AppearanceService.colError;   // слушает — красная, как запись
        }

        // Пока говорит — точка живёт в такт его голосу, а не по таймеру.
        // Раньше здесь был ровный пульс на полсекунды: он шёл одинаково и
        // когда собеседник говорил, и когда звук уже кончился, а состояние
        // ещё не сняли, так что «говорит» и «завис» выглядели одинаково.
        // Теперь яркость берётся из настоящей огибающей звука.
        //
        // Слушающий микрофон по-прежнему горит ровно: его надо видеть краем
        // глаза и не забывать о нём.
        opacity: CompanionService.state === "speaking"
                 ? 0.35 + 0.65 * Math.min(1, CompanionService.level)
                 : 1.0

        Behavior on opacity {
            NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: CompanionService.hush()
    }
}
