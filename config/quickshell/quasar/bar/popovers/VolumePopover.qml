pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * VolumePopover.qml — output, input, and where the sound is going.
 *
 * The device list is the part that earns the popover: switching output is the
 * thing people open a volume menu for, and it is otherwise four clicks deep in
 * a settings application.
 */
ReadoutPopover {
    id: root

    symbol: AudioService.muted ? "volume_off" : "volume_up"
    title: LocaleService.t("popover.volume.title", "Sound")
    level: AudioService.muted ? 0 : AudioService.volume
    accent: AudioService.muted ? AppearanceService.colOnSurfaceVariant
                               : AppearanceService.colPrimary
    caption: AudioService.sinkName
    headline: Math.round(AudioService.volume * 100) + "%"

    PopoverSlider {
        Layout.fillWidth: true
        label: LocaleService.t("popover.volume.output", "Output")
        symbol: AudioService.muted ? "volume_off" : "volume_up"
        value: AudioService.volume
        maxValue: 2.0
        muted: AudioService.muted
        onMoved: (v) => AudioService.setVolume(v)
        onSymbolActivated: AudioService.toggleMute()
    }

    PopoverSlider {
        Layout.fillWidth: true
        label: LocaleService.t("popover.volume.mic", "Microphone")
        symbol: AudioService.micMuted ? "mic_off" : "mic"
        value: AudioService.micVolume
        muted: AudioService.micMuted
        onMoved: (v) => AudioService.setMicVolume(v)
        onSymbolActivated: AudioService.toggleMicMute()
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    StyledText {
        text: LocaleService.t("popover.volume.device", "Output device")
        font.pixelSize: AppearanceService.fontSize.tiny
        color: AppearanceService.colOnSurfaceVariant
    }

    Repeater {
        model: AudioService.availableSinks

        Rectangle {
            required property var modelData
            readonly property bool isActive: AudioService.sink && modelData
                && String(modelData.name) === String(AudioService.sink.name)

            Layout.fillWidth: true
            implicitHeight: 30
            radius: 8
            color: isActive ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                 : sinkHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                 : "transparent"
            border.width: isActive ? 1 : 0
            border.color: isActive ? AppearanceService.colPrimary : "transparent"
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 8

                StyledText {
                    Layout.fillWidth: true
                    text: modelData.description || modelData.nickname || modelData.name
                    font.pixelSize: AppearanceService.fontSize.small
                    color: parent.parent.isActive ? AppearanceService.colOnSurface
                                                  : AppearanceService.colOnSurfaceVariant
                    elide: Text.ElideRight
                }
            }

            HoverHandler { id: sinkHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: AudioService.setDefaultSink(modelData.id || modelData.name) }
        }
    }
}
