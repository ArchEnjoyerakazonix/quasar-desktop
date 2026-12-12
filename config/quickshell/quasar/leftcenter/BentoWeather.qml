pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../services"
import "../widgets"

/**
 * BentoWeather.qml — Unified Bento Weather Card with forecast.
 */
Rectangle {
    id: root

    Layout.fillWidth: true
    implicitHeight: layoutCol.implicitHeight + 24
    radius: 18
    color: AppearanceService.colSurfaceContainerHigh
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)
    clip: true

    readonly property string placeName: WeatherService.place.split(",")[0].trim()
    readonly property string placeRest: {
        const parts = WeatherService.place.split(",");
        return parts.length > 1 ? parts.slice(1).join(",").trim() : "";
    }

    ColumnLayout {
        id: layoutCol
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // ---- Current Weather Header ----------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            MaterialSymbol {
                text: WeatherService.glyph(WeatherService.code)
                iconSize: 38
                color: AppearanceService.colOnSurface
            }

            ColumnLayout {
                spacing: -2

                Text {
                    text: WeatherService.ready
                          ? `${Math.round(WeatherService.tempC * 10) / 10}°C`
                          : "—"
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                }

                Text {
                    text: WeatherService.ready
                          ? root.describeWeather(WeatherService.code)
                          : "No connection"
                    font.pixelSize: 11
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: -1

                Text {
                    Layout.fillWidth: true
                    text: root.placeName
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                }

                Text {
                    Layout.fillWidth: true
                    text: root.placeRest
                    elide: Text.ElideRight
                    font.pixelSize: 10
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurfaceVariant
                }
            }

            // Buttons
            Repeater {
                model: [
                    { glyph: "refresh", act: "refresh" },
                    { glyph: "settings", act: "settings" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: height / 2
                    color: btnHover.hovered ? AppearanceService.colSurfaceContainerHighest : "transparent"

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: parent.modelData.glyph
                        iconSize: 16
                        color: AppearanceService.colOnSurfaceVariant
                        rotation: parent.modelData.act === "refresh" && spin.running ? spin.angle : 0
                    }

                    HoverHandler { id: btnHover }
                    TapHandler { onTapped: root.press(parent.modelData.act) }
                }
            }
        }

        // Sub-metrics row
        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            Repeater {
                model: [
                    { glyph: "humidity_percentage", text: `${WeatherService.humidity}%` },
                    { glyph: "air", text: `${Math.round(WeatherService.windKmh)} km/h` },
                    { glyph: "thermostat", text: `${Math.round(WeatherService.feelsC)}°C` }
                ]

                delegate: RowLayout {
                    required property var modelData
                    spacing: 4

                    MaterialSymbol {
                        text: parent.modelData.glyph
                        iconSize: 14
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    Text {
                        text: parent.modelData.text
                        font.pixelSize: 11
                        font.family: AppearanceService.fontFamily
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        // Hairline separator
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Qt.rgba(1, 1, 1, 0.06)
        }

        // Forecast
        ForecastRow {
            Layout.fillWidth: true
        }
    }

    NumberAnimation {
        id: spin
        property real angle: 0
        target: spin
        property: "angle"
        from: 0
        to: 360
        duration: 900
        loops: Animation.Infinite
    }

    Process {
        id: openSettings
        command: ["quasar-control-center"]
    }

    function press(what: string): void {
        if (what === "refresh") {
            WeatherService.refresh();
            spin.restart();
            stopSpin.restart();
            return;
        }
        GlobalService.closeLeftCenter();
        openSettings.running = true;
    }

    Timer {
        id: stopSpin
        interval: 2200
        onTriggered: spin.stop()
    }

    function describeWeather(c: int): string {
        if (c <= 0) return "Clear";
        if (c === 1) return "Mostly Clear";
        if (c === 2) return "Partly Cloudy";
        if (c === 3) return "Overcast";
        if (c <= 48) return "Foggy";
        if (c <= 57) return "Drizzle";
        if (c <= 65) return "Rain";
        if (c <= 67) return "Freezing Rain";
        if (c <= 77) return "Snow";
        if (c <= 82) return "Showers";
        if (c <= 86) return "Snow Showers";
        return "Thunderstorm";
    }
}
