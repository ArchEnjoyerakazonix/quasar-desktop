pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * BentoSliders.qml — Direct manipulation capsule sliders for Sound and Screen.
 *
 * Smooth interactive dragging, wheel scroll, and click-to-mute.
 */
RowLayout {
    id: root

    Layout.fillWidth: true
    spacing: 10

    // ---- Volume Slider -----------------------------------------------------
    Rectangle {
        id: volSlider
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 52
        radius: 16
        color: AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        readonly property real vol: AudioService.volume
        readonly property bool muted: AudioService.muted

        // Fill track
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * (volSlider.muted ? 0 : Math.max(0, Math.min(1, volSlider.vol / 2.0)))
            radius: parent.radius
            color: volSlider.muted
                   ? AppearanceService.colSurfaceContainerHighest
                   : AppearanceService.colPrimaryContainer

            Behavior on width { NumberAnimation { duration: 80 } }
        }

        // Content
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            MaterialSymbol {
                text: volSlider.muted ? "volume_off" : (volSlider.vol > 0.5 ? "volume_up" : (volSlider.vol > 0 ? "volume_down" : "volume_mute"))
                iconSize: 21
                color: volSlider.muted ? AppearanceService.colError : AppearanceService.colOnSurface
            }

            Text {
                text: "Sound"
                font.pixelSize: 13
                font.weight: Font.Medium
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurface
            }

            Item { Layout.fillWidth: true }

            Text {
                text: volSlider.muted ? "Muted" : `${Math.round(volSlider.vol * 100)}%`
                font.pixelSize: 12
                font.weight: Font.Bold
                font.family: AppearanceService.fontFamilyMono
                color: volSlider.muted ? AppearanceService.colError : AppearanceService.colOnSurface
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            function setVol(mouseX: real): void {
                const ratio = Math.max(0, Math.min(1, mouseX / width)) * 2.0;
                AudioService.setVolume(ratio);
            }

            onPressed: mouse => {
                if (mouse.x < 38) AudioService.toggleMute();
                else setVol(mouse.x);
            }

            onPositionChanged: mouse => {
                if (pressed && mouse.x >= 38) setVol(mouse.x);
            }

            onWheel: wheel => {
                if (wheel.angleDelta.y > 0) AudioService.incrementVolume(0.05);
                else AudioService.decrementVolume(0.05);
            }
        }
    }

    // ---- Brightness Slider -------------------------------------------------
    Rectangle {
        id: brightSlider
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 52
        radius: 16
        color: AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        readonly property real level: BrightnessService.screenBrightness

        // Fill track
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * Math.max(0, Math.min(1, brightSlider.level))
            radius: parent.radius
            color: AppearanceService.colPrimaryContainer

            Behavior on width { NumberAnimation { duration: 80 } }
        }

        // Content
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            MaterialSymbol {
                text: "brightness_6"
                iconSize: 20
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Screen"
                font.pixelSize: 13
                font.weight: Font.Medium
                font.family: AppearanceService.fontFamily
                color: AppearanceService.colOnSurface
            }

            Item { Layout.fillWidth: true }

            Text {
                text: `${Math.round(brightSlider.level * 100)}%`
                font.pixelSize: 12
                font.weight: Font.Bold
                font.family: AppearanceService.fontFamilyMono
                color: AppearanceService.colOnSurface
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            function setBright(mouseX: real): void {
                const ratio = Math.max(0.05, Math.min(1.0, mouseX / width));
                BrightnessService.setScreenBrightness(ratio);
            }

            onPressed: mouse => setBright(mouse.x)
            onPositionChanged: mouse => {
                if (pressed) setBright(mouse.x);
            }

            onWheel: wheel => {
                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                BrightnessService.setScreenBrightness(brightSlider.level + delta);
            }
        }
    }
}
