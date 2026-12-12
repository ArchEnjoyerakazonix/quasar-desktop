import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // ---- Display Properties ----
    SettingsGroup {
        title: qsTr("Display configuration (") + MonitorModel.selectedName + qsTr(")")

        // 1. Select Active Monitor
        ComboBoxRow {
            id: monitorSelectCombo
            symbol: "display"
            heading: qsTr("Select active display")
            subtitle: qsTr("Choose which connected monitor to configure")
            model: MonitorModel.monitorLabels
            currentIndex: MonitorModel.selectedIndex
            onActivated: index => {
                MonitorModel.selectMonitor(index);
            }
        }

        // 2. Multiple Displays Mode (Extend, Duplicate, Show only on 1/2)
        ComboBoxRow {
            id: multiDisplayCombo
            symbol: "desktop"
            heading: qsTr("Multiple displays")
            subtitle: qsTr("Duplicate, extend or show desktop on specific displays")
            model: MonitorModel.multiDisplayModes
            currentIndex: MonitorModel.currentMultiDisplayModeIndex
            onActivated: index => {
                MonitorModel.setMultiDisplayMode(index);
            }
        }

        // 3. Resolution
        ComboBoxRow {
            id: resCombo
            symbol: "sliders"
            heading: qsTr("Resolution")
            subtitle: qsTr("Resolution and aspect ratio for ") + MonitorModel.selectedName
            model: MonitorModel.availableResolutions
            currentIndex: {
                var cur = MonitorModel.currentResolutionText;
                for (var i = 0; i < model.length; ++i) {
                    if (model[i] === cur) return i;
                }
                return 0;
            }
            onActivated: index => {
                MonitorModel.setResolution(model[index]);
            }
        }

        // 4. Refresh Rate
        ComboBoxRow {
            id: rateCombo
            symbol: "motion"
            heading: qsTr("Refresh rate")
            subtitle: qsTr("Monitor frame rate in Hertz")
            model: MonitorModel.availableRefreshRates
            currentIndex: {
                var cur = MonitorModel.currentRefreshRateText;
                for (var i = 0; i < model.length; ++i) {
                    if (model[i] === cur) return i;
                }
                return 0;
            }
            onActivated: index => {
                MonitorModel.setRefreshRate(model[index]);
            }
        }

        // 5. Scale
        ComboBoxRow {
            id: scaleCombo
            symbol: "search"
            heading: qsTr("Scale")
            subtitle: qsTr("HiDPI scaling factor for text and UI")
            model: ["100% (Default)", "125%", "150%", "175%", "200%"]
            currentIndex: {
                var sc = MonitorModel.selectedScale;
                if (Math.abs(sc - 1.0) < 0.05) return 0;
                if (Math.abs(sc - 1.25) < 0.05) return 1;
                if (Math.abs(sc - 1.5) < 0.05) return 2;
                if (Math.abs(sc - 1.75) < 0.05) return 3;
                if (Math.abs(sc - 2.0) < 0.05) return 4;
                return 0;
            }
            onActivated: index => {
                MonitorModel.setScaleFromIndex(index);
            }
        }

        // 6. Variable Refresh Rate (VRR)
        SwitchRow {
            symbol: "sparkles"
            heading: qsTr("Variable Refresh Rate (VRR)")
            subtitle: qsTr("Adaptive sync / G-Sync / FreeSync")
            checked: MonitorModel.selectedVrr
            onToggled: MonitorModel.setVrr(checked)
        }
    }

    // ---- Brightness & Color ----
    SettingsGroup {
        title: qsTr("Brightness & color")

        // 1. Brightness Slider
        SliderRow {
            symbol: "sun"
            heading: qsTr("Brightness")
            subtitle: qsTr("Change brightness for the built-in display")
            from: 1
            to: 100
            stepSize: 1
            value: MonitorModel.brightness
            suffix: "%"
            onMoved: MonitorModel.setBrightness(value)
        }

        // 2. Change brightness automatically when lighting changes
        SwitchRow {
            symbol: "sparkles"
            heading: qsTr("Change brightness automatically when lighting changes")
            subtitle: qsTr("Dynamically optimizes brightness based on ambient lighting and circadian solar cycle")
            checked: MonitorModel.autoBrightnessEnabled
            onToggled: MonitorModel.setAutoBrightnessEnabled(checked)
        }

        // 3. Change brightness based on content
        ComboBoxRow {
            symbol: "battery-charging"
            heading: qsTr("Change brightness based on content")
            subtitle: qsTr("Help save power by optimizing screen contrast and backlight for the content shown")
            model: MonitorModel.contentAdaptiveModes
            currentIndex: {
                var cur = MonitorModel.contentAdaptiveBrightness;
                for (var i = 0; i < model.length; ++i) {
                    if (model[i] === cur) return i;
                }
                return 1;
            }
            onActivated: index => {
                MonitorModel.setContentAdaptiveBrightness(model[index]);
            }
        }
    }

    // ---- Night Light ----
    SettingsGroup {
        title: qsTr("Night Light")

        SwitchRow {
            symbol: "moon"
            heading: qsTr("Night Light")
            subtitle: qsTr("Reduces blue light emission using hyprsunset")
            checked: MonitorModel.nightLightEnabled
            onToggled: MonitorModel.setNightLightEnabled(checked)
        }

        SliderRow {
            symbol: "sun"
            heading: qsTr("Color temperature")
            subtitle: qsTr("Warmth of display filter (2500K - 6500K)")
            from: 2500
            to: 6500
            stepSize: 100
            value: MonitorModel.colorTemperature
            suffix: " K"
            onMoved: MonitorModel.setColorTemperature(value)
        }

        ComboBoxRow {
            symbol: "about"
            heading: qsTr("Schedule")
            subtitle: qsTr("When to automatically activate Night Light")
            model: ["Sunset to sunrise", "Always on", "Manual schedule"]
            currentIndex: {
                var cur = MonitorModel.nightLightSchedule;
                if (cur === "Always on") return 1;
                if (cur === "Manual schedule") return 2;
                return 0;
            }
            onActivated: index => {
                MonitorModel.setNightLightSchedule(model[index]);
            }
        }
    }

    Component.onCompleted: {
        MonitorModel.refresh();
    }
}
