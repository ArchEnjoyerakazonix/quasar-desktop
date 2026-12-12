pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * DialRow.qml — ряд круговых показаний.
 *
 * Готовый Gauge: дуга на 270°, а не полное кольцо. Разрыв внизу даёт глазу
 * начало и конец, поэтому «почти полно» отличается от «только начал» без
 * чтения числа.
 */
RowLayout {
    id: root

    spacing: 14

    Gauge {
        Layout.fillWidth: true
        Layout.preferredHeight: 86
        value: BrightnessService.screenBrightness
        label: LocaleService.t("telemetry.screen", "Экран")
        readout: Math.round(BrightnessService.screenBrightness * 100) + "%"
    }

    Gauge {
        Layout.fillWidth: true
        Layout.preferredHeight: 86
        value: AudioService.volume
        label: LocaleService.t("telemetry.sound", "Звук")
        readout: Math.round(AudioService.volume * 100) + "%"
        accent: AudioService.muted ? AppearanceService.colOutline : AppearanceService.colPrimary
    }

    Gauge {
        Layout.fillWidth: true
        Layout.preferredHeight: 86
        value: BatteryService.percent / 100
        label: LocaleService.t("telemetry.battery", "Заряд")
        readout: Math.round(BatteryService.percent) + "%"
    }

    Gauge {
        Layout.fillWidth: true
        Layout.preferredHeight: 86
        value: SystemMonitorService.cpuUsage
        label: LocaleService.t("telemetry.cpu", "ЦП")
        readout: Math.round(SystemMonitorService.cpuUsage * 100) + "%"
    }

    Gauge {
        Layout.fillWidth: true
        Layout.preferredHeight: 86
        value: SystemMonitorService.memUsage
        label: LocaleService.t("telemetry.memory", "Память")
        readout: Math.round(SystemMonitorService.memUsage * 100) + "%"
    }
}
