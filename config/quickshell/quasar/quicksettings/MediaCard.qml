pragma ComponentBehavior: Bound

// ─────────────────────────────────────────────────────────────────────────────
//  MediaCard — "Now Playing" module, macOS Control Center styling:
//  square rounded artwork, two-line label stack, borderless transport glyphs
//  and a 3px progress hairline. No accent-filled play button.
// ─────────────────────────────────────────────────────────────────────────────

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

CCCard {
    id: root

    readonly property bool hasPlayer: MprisService.hasPlayer
    readonly property real progress: MprisService.length > 0
        ? Math.max(0, Math.min(1, MprisService.position / MprisService.length))
        : 0

    padding: CCTheme.cardPadding
    contentItem: root.hasPlayer ? playing : idle

    Behavior on implicitHeight {
        NumberAnimation { duration: CCTheme.durBase; easing.type: CCTheme.easeStandard }
    }

    // ── Playing ──────────────────────────────────────────────────────────
    ColumnLayout {
        id: playing
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 8
        visible: root.hasPlayer

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                radius: 12
                antialiasing: true
                clip: true
                color: CCTheme.controlOff
                border.width: 1
                border.color: AppearanceService.isDark ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.08)

                Image {
                    id: albumArt
                    anchors.fill: parent
                    source: MprisService.trackArtUrl || ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: !albumArt.visible
                    text: "music_note"
                    iconSize: 20
                    color: CCTheme.textTertiary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: MprisService.trackTitle || "Unknown Track"
                    font.family: CCTheme.fontFamily
                    font.pixelSize: CCTheme.fsLabel
                    font.weight: CCTheme.wMedium
                    elide: Text.ElideRight
                    color: CCTheme.textPrimary
                }

                Text {
                    Layout.fillWidth: true
                    text: MprisService.trackArtist || "Unknown Artist"
                    font.family: CCTheme.fontFamily
                    font.pixelSize: CCTheme.fsSub
                    elide: Text.ElideRight
                    color: CCTheme.textSecondary
                }
            }

            RowLayout {
                spacing: 4
                Layout.alignment: Qt.AlignVCenter

                CCIconButton {
                    size: 26
                    glyph: "skip_previous"
                    glyphSize: 18
                    glyphColor: CCTheme.textPrimary
                    onClicked: MprisService.previous()
                }

                CCIconButton {
                    size: 32
                    glyph: MprisService.isPlaying ? "pause" : "play_arrow"
                    glyphSize: 20
                    accented: true
                    onClicked: MprisService.playPause()
                }

                CCIconButton {
                    size: 26
                    glyph: "skip_next"
                    glyphSize: 18
                    glyphColor: CCTheme.textPrimary
                    onClicked: MprisService.next()
                }
            }
        }

        // Progress hairline with glowing accent gradient
        Rectangle {
            id: progressTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            radius: 2
            visible: MprisService.length > 0
            color: CCTheme.sliderTrack
            clip: true

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                radius: parent.radius
                width: Math.max(0, root.progress * parent.width)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: AppearanceService.colPrimary }
                    GradientStop { position: 1.0; color: Qt.lighter(AppearanceService.colPrimary, 1.25) }
                }

                Behavior on width {
                    NumberAnimation { duration: CCTheme.durSlow; easing.type: Easing.Linear }
                }
            }
        }
    }

    // ── Idle ────────────────────────────────────────────────────────────────
    RowLayout {
        id: idle
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 9
        visible: !root.hasPlayer

        Rectangle {
            Layout.preferredWidth: CCTheme.chipSize
            Layout.preferredHeight: CCTheme.chipSize
            radius: width / 2
            color: CCTheme.controlOff

            MaterialSymbol {
                anchors.centerIn: parent
                text: "music_note"
                iconSize: CCTheme.iconMd
                color: CCTheme.textTertiary
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Nothing Playing"
            font.family: CCTheme.fontFamily
            font.pixelSize: CCTheme.fsLabel
            color: CCTheme.textSecondary
        }
    }
}
