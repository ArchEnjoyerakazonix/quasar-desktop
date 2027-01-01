pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * WeatherCard.qml — погодная карточка левого центра с внешним заголовком секции.
 */
ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 8

    /// Ширина, от которой считается всё остальное.
    readonly property real span: root.parent ? root.parent.width : 500
    readonly property real cardHeight: Math.max(140, Math.round(root.span * 0.30))

    /// Размер как доля высоты карточки. Всё в разметке ниже — через неё,
    /// поэтому карточка целиком масштабируется одним числом.
    function u(f: real): real { return Math.round(f * root.cardHeight); }

    readonly property string face: "Outfit"

    /// День или ночь — по текущему часу, который приходит вместе с прогнозом.
    readonly property bool isDay: {
        const h = WeatherService.hourly;
        if (h && h.length > 0 && h[0].is_day !== undefined)
            return h[0].is_day !== 0;
        return true;
    }

    readonly property var today: (WeatherService.days && WeatherService.days.length > 0)
                                 ? WeatherService.days[0] : null

    /// Код WMO — в фигуру.
    function shape(code: int): string {
        const c = Number(code);
        if (c <= 0) return "clear";
        if (c <= 2) return "partly";
        if (c === 3) return "cloudy";
        if (c <= 48) return "fog";
        if (c <= 67) return "rain";
        if (c <= 77) return "snow";
        if (c <= 82) return "rain";
        if (c <= 86) return "snow";
        return "storm";
    }

    /// Час в виде «2 PM». Служба отдаёт «14:00».
    function hourLabel(hhmm: string): string {
        const h = parseInt(String(hhmm || "").split(":")[0], 10);
        if (isNaN(h)) return "--";
        return ((h % 12) === 0 ? 12 : (h % 12)) + (h < 12 ? " AM" : " PM");
    }

    // ── Внешний заголовок секции (как в Web) ──────────────────────────────
    RowLayout {
        Layout.fillWidth: true

        Text {
            Layout.fillWidth: true
            text: "Weather"
            font.family: AppearanceService.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: AppearanceService.colOnSurface
        }

        // Кнопка обновить погоду
        Rectangle {
            implicitWidth: 20; implicitHeight: 20; radius: 5
            color: refWeatherHover.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

            MaterialSymbol {
                anchors.centerIn: parent
                text: "refresh"
                iconSize: 13
                color: AppearanceService.colOnSurfaceVariant
            }

            HoverHandler { id: refWeatherHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: WeatherService.refresh() }
        }
    }

    // ── Тело карточки ─────────────────────────────────────────────────────
    Rectangle {
        id: cardBody

        Layout.fillWidth: true
        implicitHeight: root.cardHeight
        Layout.preferredHeight: root.cardHeight

        radius: AppearanceService.isLiquidGlass ? 20 : 16
        color: AppearanceService.isLiquidGlass ? AppearanceService.glassCardFill : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: AppearanceService.isLiquidGlass ? AppearanceService.glassRimSoft : Qt.rgba(1, 1, 1, 0.06)
        clip: true
        antialiasing: true

        LiquidGlassOverlay {
            radius: cardBody.radius
            sheenOpacity: 0.14
            showBorder: false
        }

        // ── верх: место и температура слева, состояние справа ────────────────
        Item {
            id: header

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: root.u(0.08)
            anchors.rightMargin: root.u(0.08)
            anchors.topMargin: root.u(0.06)
            height: root.u(0.40)

            Text {
                id: place
                anchors.left: parent.left
                anchors.top: parent.top
                width: parent.width * 0.55
                text: WeatherService.ready ? String(WeatherService.place).split(",")[0].trim()
                                           : qsTr("Weather")
                color: "#ffffff"
                font.family: root.face
                font.pixelSize: root.u(0.095)
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            // Температура прижата к городу вплотную
            Text {
                anchors.left: parent.left
                anchors.top: place.bottom
                anchors.topMargin: -root.u(0.02)
                text: WeatherService.ready ? (Math.round(WeatherService.tempC) + "°") : "--°"
                color: "#ffffff"
                font.family: root.face
                font.pixelSize: root.u(0.26)
                font.weight: Font.Light
            }

            Column {
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: 1

                WeatherGlyph {
                    anchors.right: parent.right
                    kind: root.shape(WeatherService.code)
                    night: !root.isDay
                    size: root.u(0.18)
                    tint: "#ffffff"
                }

                Text {
                    id: condition
                    anchors.right: parent.right
                    text: WeatherService.ready ? WeatherService.describe(WeatherService.code) : ""
                    color: "#ffffff"
                    font.family: root.face
                    font.pixelSize: root.u(0.085)
                    font.weight: Font.Medium
                }

                Text {
                    anchors.right: parent.right
                    visible: root.today !== null
                    text: root.today
                          ? "H:" + Math.round(root.today.max) + "° L:" + Math.round(root.today.min) + "°"
                          : ""
                    color: "#ffffff"
                    opacity: 0.90
                    font.family: root.face
                    font.pixelSize: root.u(0.075)
                    font.weight: Font.Normal
                }
            }
        }

        // ── низ: шесть часов ─────────────────────────────────────────────────
        Row {
            id: hours

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.u(0.02)
            anchors.rightMargin: root.u(0.02)
            anchors.bottomMargin: root.u(0.045)
            visible: WeatherService.ready

            Repeater {
                model: 6

                delegate: Column {
                    id: cell
                    required property int index

                    readonly property var slot: (WeatherService.hourly && WeatherService.hourly.length > cell.index)
                                                ? WeatherService.hourly[cell.index] : null

                    width: hours.width / 6
                    spacing: root.u(0.015)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.slot ? (cell.index === 0 ? LocaleService.t("weather.now", "Now")
                                                            : root.hourLabel(cell.slot.time))
                                        : "--"
                        color: "#ffffff"
                        opacity: 0.85
                        font.family: root.face
                        font.pixelSize: root.u(0.08)
                        font.weight: Font.Normal
                    }

                    WeatherGlyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        kind: cell.slot ? root.shape(cell.slot.code) : "cloudy"
                        night: cell.slot ? (cell.slot.is_day === 0) : false
                        size: root.u(0.14)
                        tint: "#ffffff"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.slot ? (Math.round(cell.slot.temp) + "°") : "--°"
                        color: "#ffffff"
                        font.family: root.face
                        font.pixelSize: root.u(0.08)
                        font.weight: Font.Medium
                    }
                }
            }
        }

        // Пока погоды нет:
        Text {
            anchors.centerIn: parent
            visible: !WeatherService.ready
            text: qsTr("Fetching weather…")
            color: "#ffffff"
            opacity: 0.85
            font.family: root.face
            font.pixelSize: root.u(0.10)
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: WeatherService.refresh()
        }
    }
}
