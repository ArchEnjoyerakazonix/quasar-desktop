pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * ForecastRow.qml — неделя вперёд одной строкой.
 *
 * День, значок, максимум и минимум. Ничего больше: строка на семь дней — это
 * взгляд, а не чтение, и лишнее число в ней превращается в шум.
 */
RowLayout {
    id: root

    // Растяжение задаётся здесь, а не на месте использования: снаружи оно на
    // компоненте с Layout в корне не срабатывало — строка оставалась своей
    // собственной ширины и сбивалась влево.
    Layout.fillWidth: true
    spacing: 6
    visible: WeatherService.days.length > 0

    Repeater {
        model: WeatherService.days

        delegate: ColumnLayout {
            required property var modelData
            required property int index

            // fillWidth без preferredWidth раздаёт только излишек, и семь
            // столбиков оставались каждый своей ширины, сбившись влево.
            // Одинаковый preferredWidth заставляет их поделить строку поровну.
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            spacing: 3

            // День и число двумя строками, как на образце: буквы говорят
            // «какой день недели», цифра — «какое это число», и вместе они
            // читаются быстрее, чем «Sat 20 сентября».
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.dayName(parent.modelData.date, parent.index)
                font.pixelSize: 10
                font.family: AppearanceService.fontFamily
                color: parent.index === 0 ? AppearanceService.colPrimary
                                          : AppearanceService.colOnSurfaceVariant
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.dayNumber(parent.modelData.date)
                font.pixelSize: 13
                font.weight: parent.index === 0 ? Font.DemiBold : Font.Normal
                font.family: AppearanceService.fontFamily
                color: parent.index === 0 ? AppearanceService.colPrimary
                                          : AppearanceService.colOnSurface
            }

            MaterialSymbol {
                Layout.alignment: Qt.AlignHCenter
                text: WeatherService.glyph(parent.modelData.code)
                iconSize: 20
                color: AppearanceService.colOnSurface
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Math.round(parent.modelData.max) + "°"
                font.pixelSize: 12
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurface
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Math.round(parent.modelData.min) + "°"
                font.pixelSize: 11
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurfaceVariant
            }
        }
    }

    readonly property var enDays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    function dayName(iso: string, index: int): string {
        if (index === 0)
            return "Today";
        const d = new Date(iso + "T12:00:00");
        return root.enDays[d.getDay()];
    }

    function dayNumber(iso: string): string {
        const d = new Date(iso + "T12:00:00");
        return Qt.formatDate(d, "d");
    }

    // Стрелок по краям, как на образце, здесь нет нарочно: Open-Meteo отдаёт
    // ровно семь дней, и листать было бы некуда. Стрелка, которая ничего не
    // делает, — то же враньё, что кнопка без действия.
}
