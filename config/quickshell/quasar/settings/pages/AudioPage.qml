pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../services"

/**
 * AudioPage.qml — Sound & PipeWire Hardware Configuration
 */
ScrollView {
    id: root

    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: root.availableWidth
        spacing: 16

        // Header
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: "Audio & Sound"
                font.pixelSize: 18
                font.bold: true
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Control PipeWire audio output, input devices, volume levels, and streams."
                font.pixelSize: 12
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Card 1: Master Output Volume
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: volLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: volLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: AudioService.muted ? "🔇" : "🔊"
                        font.pixelSize: 22
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Output Volume"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: `${Math.round(AudioService.volume * 100)}% ${AudioService.muted ? "(Muted)" : ""}`
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 70
                        Layout.preferredHeight: 28
                        radius: 14
                        color: AudioService.muted ? AppearanceService.colError : AppearanceService.colSurfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: AudioService.muted ? "Unmute" : "Mute"
                            font.pixelSize: 11
                            font.bold: true
                            color: AudioService.muted ? AppearanceService.colOnError : AppearanceService.colOnSurface
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AudioService.toggleMute();
                            }
                        }
                    }
                }

                // Volume Slider
                Slider {
                    Layout.fillWidth: true
                    from: 0.0
                    to: 2.0
                    value: AudioService.volume
                    onMoved: {
                        AudioService.setVolume(value);
                    }
                }
            }
        }

        // Card 2: Microphone Input Volume
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: micLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: micLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: AudioService.micMuted ? "🎤❌" : "🎤"
                        font.pixelSize: 20
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Microphone Input"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: `${Math.round(AudioService.micVolume * 100)}% ${AudioService.micMuted ? "(Muted)" : ""}`
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 70
                        Layout.preferredHeight: 28
                        radius: 14
                        color: AudioService.micMuted ? AppearanceService.colError : AppearanceService.colSurfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: AudioService.micMuted ? "Unmute" : "Mute"
                            font.pixelSize: 11
                            font.bold: true
                            color: AudioService.micMuted ? AppearanceService.colOnError : AppearanceService.colOnSurface
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AudioService.toggleMicMute();
                            }
                        }
                    }
                }

                Slider {
                    Layout.fillWidth: true
                    from: 0.0
                    to: 1.0
                    value: AudioService.micVolume
                    onMoved: {
                        AudioService.setMicVolume(value);
                    }
                }
            }
        }
    }
}
