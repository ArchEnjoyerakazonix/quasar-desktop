import QtQuick
import Quasar.App

// A framed mini-desktop. Everything we preview -- wallpapers, switcher styles,
// themes -- is shown inside one of these, so previews read as "a screen"
// rather than as another panel in the settings window.
Item {
    id: surface

    default property alias content: inner.data

    property string caption: ""
    property string wallpaper: ""
    property real aspect: 16 / 9
    property bool live: false

    // A cap on how tall the mini-screen may grow. Left at 0 the surface takes
    // the whole width it is given; set it, and the frame keeps its aspect by
    // getting narrower instead of pushing the rest of the page off-screen.
    property real maxHeight: 0

    readonly property real frameHeight: maxHeight > 0 ? Math.min(width / aspect, maxHeight)
                                                      : width / aspect
    readonly property real frameWidth: Math.min(width, frameHeight * aspect)

    implicitWidth: parent ? parent.width : 480
    implicitHeight: frameHeight + (caption.length > 0 ? 22 : 0)

    Rectangle {
        id: frame

        anchors { left: parent.left; top: parent.top }
        width: surface.frameWidth
        height: surface.frameHeight
        radius: Theme.radiusCard
        color: Theme.surfaceContainerHighest
        border.width: 1
        border.color: Theme.outlineVariant
        clip: true

        // Fallback so an unset or missing wallpaper still looks deliberate.
        Rectangle {
            anchors.fill: parent
            visible: wallpaperImage.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.darker(Theme.primary, 2.4) }
                GradientStop { position: 1.0; color: Theme.surfaceContainerLow }
            }
        }

        Image {
            id: wallpaperImage
            anchors.fill: parent
            source: surface.wallpaper
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: status === Image.Ready
        }

        Item {
            id: inner
            anchors.fill: parent
        }

        // Marks previews that are genuinely running the shipped components,
        // as opposed to a static mock-up.
        Rectangle {
            visible: surface.live
            anchors { top: parent.top; right: parent.right; margins: 8 }
            width: liveLabel.width + 14
            height: 20
            radius: 10
            color: Qt.rgba(0, 0, 0, 0.55)

            Text {
                id: liveLabel
                anchors.centerIn: parent
                text: qsTr("LIVE")
                color: Theme.primary
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1

                SequentialAnimation on opacity {
                    running: surface.live && !Theme.reduceMotion
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutQuad }
                    NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutQuad }
                }
            }
        }
    }

    Text {
        anchors { top: frame.bottom; topMargin: 6; left: frame.left }
        visible: surface.caption.length > 0
        text: surface.caption
        color: Theme.onSurfaceVariantColor
        font.pixelSize: Theme.fsCaption
        font.family: Theme.fontFamily
    }
}
