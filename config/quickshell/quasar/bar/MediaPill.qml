pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../services"
import "../widgets"

/**
 * MediaPill.qml — Aurora Glass centered MPRIS media capsule.
 *
 * Fed entirely by MprisService (native MPRIS with playerctl fallback).
 * Vanishes when no player is present. Click toggles play/pause; a hairline
 * progress rail runs along the bottom edge of the pill.
 */
RippleButton {
    id: root

    readonly property bool hasPlayer: (typeof MprisService !== "undefined") && MprisService.hasPlayer
    readonly property bool isPlaying: root.hasPlayer && MprisService.isPlaying
    readonly property real trackLength: root.hasPlayer ? MprisService.length : 0.0
    readonly property real progress: (root.trackLength > 0) ? Math.min(1.0, root.playPosition / root.trackLength) : 0.0

    // Local ticking copy of the player position so the rail advances smoothly
    property real playPosition: 0.0

    implicitHeight: 20
    implicitWidth: root.hasPlayer ? Math.min(pillRow.implicitWidth + 16, 228) : 0
    buttonRadius: 10
    visible: root.hasPlayer
    colBackground: Qt.alpha(AppearanceService.colSurfaceContainerHighest, root.containsMouse ? 0.30 : 0.0)
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.30)

    Behavior on implicitWidth {
        NumberAnimation {
            duration: AppearanceService.anim.slow
            easing.type: Easing.InOutCubic
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.hasPlayer && root.isPlaying
        triggeredOnStart: true
        onTriggered: root.playPosition = MprisService.position
    }

    onClicked: {
        if (typeof MprisService !== "undefined") MprisService.playPause();
    }

    Row {
        id: pillRow
        anchors.centerIn: parent
        spacing: 6

        // Album art thumbnail, or a quiet music glyph
        Rectangle {
            width: 16
            height: 16
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(AppearanceService.colPrimaryContainer, 0.55)
            clip: true
            visible: root.hasPlayer

            Image {
                id: art
                anchors.fill: parent
                source: (typeof MprisService !== "undefined") ? MprisService.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
            }

            MaterialSymbol {
                anchors.centerIn: parent
                text: "music_note"
                iconSize: 11
                color: AppearanceService.colOnPrimaryContainer
                visible: art.status !== Image.Ready
            }
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 118)
            text: (typeof MprisService !== "undefined") ? MprisService.trackTitle : ""
            font.pixelSize: 11
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            color: root.containsMouse ? AppearanceService.colPrimary : AppearanceService.colOnSurface
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 74)
            text: (typeof MprisService !== "undefined") ? MprisService.trackArtist : ""
            font.pixelSize: 10
            elide: Text.ElideRight
            color: AppearanceService.colOnSurfaceVariant
        }

        // Play state glyph — mirrors the transport state, click anywhere toggles
        MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: root.isPlaying ? "pause" : "play_arrow"
            iconSize: 13
            color: root.isPlaying ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }
    }

    // Hairline progress rail along the bottom of the pill
    Rectangle {
        visible: root.trackLength > 0
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 6
            rightMargin: 6
        }
        height: 2
        radius: 1
        color: Qt.alpha(AppearanceService.colPrimary, 0.16)

        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.width * root.progress
            radius: 1
            color: Qt.alpha(AppearanceService.colPrimary, 0.70)
            Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
        }
    }
}
