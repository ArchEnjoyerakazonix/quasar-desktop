pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * WeatherService.qml — погода с Open-Meteo.
 *
 * Ключа не нужно, поэтому и хранить нечего. Добычей занимается
 * scripts/weather.sh: один процесс на обновление вместо трёх, и его можно
 * запустить руками, когда служба молчит.
 *
 * Город берётся из настроек (`desktop.weather.city`), а если его там нет — из
 * часового пояса системы. По IP не определяем нарочно: с включённым VPN это
 * показало бы погоду в стране, где стоит выход.
 *
 * Обновляется раз в четверть часа. Чаще незачем: Open-Meteo сама отдаёт
 * измерение с шагом в пятнадцать минут.
 */
Singleton {
    id: root

    readonly property bool ready: root.m_place.length > 0
    readonly property string place: root.m_place
    readonly property real tempC: root.m_temp
    readonly property real feelsC: root.m_feels
    readonly property int humidity: root.m_humidity
    readonly property real windKmh: root.m_wind
    readonly property int code: root.m_code
    readonly property string sunrise: root.m_sunrise
    readonly property string sunset: root.m_sunset
    readonly property var hourly: root.m_hourly
    /// [{ date, code, max, min }] на семь дней вперёд, считая сегодняшний.
    readonly property var days: root.m_days

    property string m_place: ""
    property real m_temp: 0
    property real m_feels: 0
    property int m_humidity: 0
    property real m_wind: 0
    property int m_code: -1
    property string m_sunrise: "06:00"
    property string m_sunset: "19:00"
    property var m_hourly: []
    property var m_days: []

    /// Город из настроек. Пусто — значит берём из часового пояса, этим
    /// занимается сам скрипт.
    readonly property string city: {
        const raw = settings.text();
        if (!raw || raw.length === 0)
            return "";
        try {
            const data = JSON.parse(raw);
            return String(((data.desktop || {}).weather || {}).city || "");
        } catch (e) {
            return "";
        }
    }

    function init(): void {
        root.refresh();
    }

    function refresh(): void {
        if (fetch.running)
            return;
        fetch.command = [Quickshell.env("HOME") + "/.config/quickshell/quasar/scripts/weather.sh",
                         root.city];
        fetch.running = true;
    }

    /// Значок и словами — по коду WMO. Кодов больше, чем групп: 61, 63 и 65 это
    /// один и тот же дождь разной силы, и рисовать для них три разных значка
    /// значило бы притворяться точнее, чем мы есть.
    function glyph(c: int): string {
        if (c <= 0) return "clear_day";
        if (c <= 2) return "partly_cloudy_day";
        if (c === 3) return "cloud";
        if (c <= 48) return "foggy";
        if (c <= 57) return "rainy";
        if (c <= 67) return "rainy";
        if (c <= 77) return "weather_snowy";
        if (c <= 82) return "rainy";
        if (c <= 86) return "weather_snowy";
        return "thunderstorm";
    }

    function describe(c: int): string {
        const lang = (typeof LocaleService !== "undefined" && LocaleService.currentLanguage) ? LocaleService.currentLanguage : "en";
        if (lang === "ru") {
            if (c <= 0) return "Ясно";
            if (c === 1) return "Малооблачно";
            if (c === 2) return "Переменная облачность";
            if (c === 3) return "Пасмурно";
            if (c <= 48) return "Туман";
            if (c <= 57) return "Морось";
            if (c <= 65) return "Дождь";
            if (c <= 67) return "Ледяной дождь";
            if (c <= 77) return "Снег";
            if (c <= 82) return "Ливень";
            if (c <= 86) return "Снегопад";
            return "Гроза";
        }
        if (lang === "zh") {
            if (c <= 0) return "晴";
            if (c === 1) return "大部晴朗";
            if (c === 2) return "多云";
            if (c === 3) return "阴";
            if (c <= 48) return "雾";
            if (c <= 57) return "毛毛雨";
            if (c <= 65) return "雨";
            if (c <= 67) return "冻雨";
            if (c <= 77) return "雪";
            if (c <= 82) return "阵雨";
            if (c <= 86) return "阵雪";
            return "雷阵雨";
        }
        return root.describeEn(c);
    }

    function describeEn(c: int): string {
        if (c <= 0) return "Clear sky";
        if (c === 1) return "Mainly clear";
        if (c === 2) return "Partly cloudy";
        if (c === 3) return "Overcast";
        if (c <= 48) return "Foggy";
        if (c <= 57) return "Drizzle";
        if (c <= 65) return "Rain";
        if (c <= 67) return "Freezing rain";
        if (c <= 77) return "Snow";
        if (c <= 82) return "Rain showers";
        if (c <= 86) return "Snow showers";
        return "Thunderstorm";
    }

    function glyphFor(c, isDay) {
        var day = (isDay === undefined || isDay === null) ? true : !!isDay;
        if (c <= 0) return day ? "sunny" : "bedtime";
        if (c === 1) return day ? "partly_cloudy_day" : "partly_cloudy_night";
        if (c === 2) return day ? "partly_cloudy_day" : "partly_cloudy_night";
        if (c === 3) return "cloud";
        if (c <= 48) return "foggy";
        if (c <= 57) return "rainy";
        if (c <= 67) return "rainy";
        if (c <= 77) return "weather_snowy";
        if (c <= 82) return "rainy";
        if (c <= 86) return "weather_snowy";
        return "thunderstorm";
    }

    function glyphColor(c, isDay) {
        var day = (isDay === undefined || isDay === null) ? true : !!isDay;
        if (c <= 0) return day ? "#f9e2af" : "#cba6f7";
        if (c <= 2) return day ? "#89b4fa" : "#b4befe";
        if (c === 3) return "#94a3b8";
        if (c <= 48) return "#a6adc8";
        if (c <= 82) return "#89dceb";
        if (c <= 86) return "#bac2de";
        return "#f9e2af";
    }

    FileView {
        id: settings
        printErrors: false
        onSaveFailed: error => console.warn("[FileView] Cannot save " + settings.path + ": " + FileViewError.toString(error))
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("[FileView] " + settings.path + ": " + FileViewError.toString(error));
        }
        path: Quickshell.env("HOME") + "/.config/quasar/settings.json"
        watchChanges: true
        preload: true
        onFileChanged: settings.reload()
        // Город сменили — забываем прежнее место сразу, а не через четверть часа.
        onTextChanged: root.refresh()
    }

    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(this.text).trim();
                if (raw.length === 0)
                    return;            // сети нет — оставляем прежнее на экране
                let data;
                try {
                    data = JSON.parse(raw);
                } catch (e) {
                    return;
                }
                if (!data || typeof data.temp !== "number")
                    return;
                root.m_place = String(data.place || "");
                root.m_temp = data.temp;
                root.m_feels = data.feels;
                root.m_humidity = data.humidity;
                root.m_wind = data.wind;
                root.m_code = data.code;
                root.m_sunrise = String(data.sunrise || "06:00");
                root.m_sunset = String(data.sunset || "19:00");
                root.m_hourly = Array.isArray(data.hourly) ? data.hourly : [];
                root.m_days = Array.isArray(data.days) ? data.days : [];
            }
        }
    }

    Timer {
        interval: 15 * 60 * 1000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.init()
}
