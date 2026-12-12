import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // ---- Output ----
    SettingsGroup {
        title: qsTr("Output")

        // 1. Master Volume (0 - 150% Boost)
        SliderRow {
            symbol: "sound"
            heading: qsTr("Master volume")
            subtitle: qsTr("System playback volume level (up to 150% boost)")
            from: 0
            to: 150
            stepSize: 1
            value: Math.round(AudioModel.volume * 100)
            suffix: "%"
            onMoved: {
                if (AudioModel.muted) AudioModel.muted = false;
                AudioModel.volume = value / 100.0;
            }
        }

        // 2. Mute Audio Switch
        SwitchRow {
            symbol: "sound"
            heading: qsTr("Mute audio")
            subtitle: qsTr("Silence all system sound output")
            checked: AudioModel.muted
            onToggled: {
                AudioModel.muted = checked;
            }
        }

        // 3. Output Device Switcher
        ComboBoxRow {
            symbol: "devices"
            heading: qsTr("Output device")
            subtitle: qsTr("Choose where to play sound")
            model: AudioModel.outputDevices
            currentIndex: AudioModel.currentOutputDeviceIndex
            onActivated: index => AudioModel.setOutputDevice(index)
        }
    }

    // ---- Input ----
    SettingsGroup {
        title: qsTr("Input")

        // 1. Microphone Volume (0 - 150%)
        SliderRow {
            symbol: "input"
            heading: qsTr("Microphone volume")
            subtitle: qsTr("Input capture level (up to 150% boost)")
            from: 0
            to: 150
            stepSize: 1
            value: Math.round(AudioModel.micVolume * 100)
            suffix: "%"
            onMoved: {
                if (AudioModel.micMuted) AudioModel.micMuted = false;
                AudioModel.micVolume = value / 100.0;
            }
        }

        // 2. Mute Microphone Switch
        SwitchRow {
            symbol: "input"
            heading: qsTr("Mute microphone")
            subtitle: qsTr("Disable audio input capture")
            checked: AudioModel.micMuted
            onToggled: {
                AudioModel.micMuted = checked;
            }
        }

        // 3. Input Device Switcher
        ComboBoxRow {
            symbol: "devices"
            heading: qsTr("Input device")
            subtitle: qsTr("Choose microphone to record sound")
            model: AudioModel.inputDevices
            currentIndex: AudioModel.currentInputDeviceIndex
            onActivated: index => AudioModel.setInputDevice(index)
        }
    }

    // ---- Per-application volume ----
    SettingsGroup {
        title: qsTr("App volume")

        Repeater {
            model: AudioModel.appStreams

            delegate: SliderRow {
                symbol: "sound"
                heading: modelData.name
                subtitle: modelData.media.length > 0 && modelData.media !== modelData.name
                          ? modelData.media
                          : qsTr("Playing now")
                from: 0
                to: 150
                stepSize: 1
                value: modelData.volume
                suffix: "%"
                onMoved: AudioModel.setAppVolume(modelData.index, Math.round(value))
            }
        }

        EmptyState {
            visible: AudioModel.appStreams.length === 0
            symbol: "sound"
            heading: qsTr("Nothing is playing")
            message: qsTr("Applications appear here while they play sound, each with its own volume.")
        }
    }

    // ---- System Sound Themes & Events ----
    SettingsGroup {
        title: qsTr("System sound scheme & effects")

        // 1. Sound Theme Selector
        ComboBoxRow {
            symbol: "sparkles"
            heading: qsTr("Sound scheme")
            subtitle: qsTr("Open-source sound pack for system notifications and UI")
            model: AudioModel.availableSoundThemes
            currentIndex: {
                var cur = AudioModel.soundTheme;
                for (var i = 0; i < model.length; ++i) {
                    if (model[i] === cur) return i;
                }
                return 0;
            }
            onActivated: index => AudioModel.setSoundTheme(model[index])
        }

        // 2. System Sounds Volume Slider
        SliderRow {
            symbol: "sound"
            heading: qsTr("System sounds volume")
            subtitle: qsTr("Volume for notification alerts and UI feedback")
            from: 0
            to: 100
            stepSize: 1
            value: AudioModel.systemSoundsVolume
            suffix: "%"
            onMoved: {
                AudioModel.setSystemSoundsVolume(value);
                AudioModel.playSound("audio-volume-change");
            }
        }

        // 3. Notification Chime Switch
        SwitchRow {
            symbol: "about"
            heading: qsTr("Notification sounds")
            subtitle: qsTr("Play sound when receiving popup notifications")
            checked: AudioModel.notificationSoundEnabled
            onToggled: AudioModel.setNotificationSoundEnabled(checked)
        }

        // 4. Device Plug / Unplug Switch
        SwitchRow {
            symbol: "devices"
            heading: qsTr("Device connect sounds")
            subtitle: qsTr("Play sound when connecting USB or Bluetooth devices")
            checked: AudioModel.deviceSoundEnabled
            onToggled: AudioModel.setDeviceSoundEnabled(checked)
        }

        // 5. Volume Change Click Switch
        SwitchRow {
            symbol: "motion"
            heading: qsTr("Volume change feedback")
            subtitle: qsTr("Play subtle click when adjusting master volume")
            checked: AudioModel.volumeFeedbackEnabled
            onToggled: AudioModel.setVolumeFeedbackEnabled(checked)
        }

        // 6. Equalizer preset -- only when a DSP chain is actually installed.
        ComboBoxRow {
            visible: AudioModel.hasEqualizer && AudioModel.equalizerPresets.length > 0
            symbol: "sliders"
            heading: qsTr("Equalizer preset")
            subtitle: qsTr("EasyEffects output preset applied to all playback")
            model: AudioModel.equalizerPresets
            currentIndex: Math.max(0, AudioModel.equalizerPresets.indexOf(AudioModel.equalizerPreset))
            onActivated: index => AudioModel.setEqualizerPreset(AudioModel.equalizerPresets[index])
        }
    }

    Component.onCompleted: AudioModel.refresh()

    // Streams come and go while the page is open.
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: AudioModel.refreshAppStreams()
    }
}
