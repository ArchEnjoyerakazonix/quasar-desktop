pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../services"
import "../widgets"

Rectangle {
    id: frame

    required property var avatars
    required property string selectedAvatar
    required property string libraryPath
    property int cardHeight: 94
    property string cardColor: "theme"
    property string cardEffect: "none"
    property bool effectActive: true
    property int effectDensity: 18
    property int effectSpeed: 100
    property int glowStrength: 100
    property string cardBackground: "gradient"
    property int portraitScale: 100
    property int portraitOffsetX: 0
    property int portraitOffsetY: 0
    property int borderStrength: 100
    property bool showName: true
    property url backgroundImage: ""
    property int imageOpacity: 45
    property string imageFit: "crop"
    readonly property bool backgroundImageError: backgroundArt.status === Image.Error
    readonly property color accent: cardColor === "theme" ? AppearanceService.colPrimary : cardColor

    readonly property var current: avatars.find(avatar => avatar.id === selectedAvatar)
        || {id: "castorice", name: "Castorice", kind: "animated"}

    component Portrait: Image {
        id: portrait
        required property string avatarId
        readonly property bool pixelArt: /^pixel-[0-9a-f]{32}$/.test(avatarId)
        readonly property bool customArt: /^custom-[0-9a-f]{32}$/.test(avatarId)
        readonly property string builtInPath: Quickshell.env("HOME") + "/.config/quickshell/chibi-pet/assets/"
        property string outfitPath: ""
        property string previewImage: "idle.png"
        FileView {
            path: portrait.customArt ? frame.libraryPath + "/" + portrait.avatarId + "/avatar.json" : ""
            watchChanges: true
            onFileChanged: reload()
            onLoaded: { try { const data = JSON.parse(text()); portrait.outfitPath = data.active_outfit === "classic" ? "/outfits/classic" : ""; portrait.previewImage = !portrait.outfitPath && /^idle-preview-v[0-9]+\.png$/.test(data.preview_image || "") ? data.preview_image : "idle.png"; } catch(e) { portrait.outfitPath = ""; portrait.previewImage = "idle.png"; } }
            onLoadFailed: { portrait.outfitPath = ""; portrait.previewImage = "idle.png"; }
        }
        source: customArt ? "file://" + frame.libraryPath + "/" + avatarId + outfitPath + "/" + previewImage : pixelArt ? "file://" + frame.libraryPath + "/" + avatarId + ".png"
            : "file://" + builtInPath + (avatarId === "violet-classic" ? "chibi-v1.png"
                : avatarId === "castorice" ? "castorice-states-v1.png"
                : avatarId === "castoria" ? "castoria-states-v1.png"
                : avatarId === "rin-tohsaka" ? "rin-states-v3.png"
                : avatarId === "hiyuki" ? "hiyuki-states-v1.png"
                : avatarId === "kurumi" ? "kurumi-states-v1.png"
                : avatarId === "sparkle" ? "sparkle-states-v1.png" : "chibi-states.png")
        sourceClipRect: !pixelArt && !customArt && avatarId !== "violet-classic" ? Qt.rect(0, 0, 543, 724) : Qt.rect(0, 0, 0, 0)
        fillMode: Image.PreserveAspectFit
        smooth: !pixelArt
    }

    Layout.fillWidth: true
    Layout.preferredHeight: frame.cardHeight
    radius: 17
    clip: true
    border.width: 1
    border.color: Qt.alpha(frame.accent, 0.42 * frame.borderStrength / 100)
    gradient: Gradient {
        GradientStop { position: 0; color: frame.cardBackground === "solid" ? AppearanceService.colSurfaceContainerLow : Qt.tint(AppearanceService.colSurfaceContainerHigh, Qt.alpha(frame.accent, frame.cardBackground === "tinted" ? 0.27 : 0.13)) }
        GradientStop { position: 1; color: AppearanceService.colSurfaceContainerLow }
    }

    Rectangle {
        id: bgMask
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, frame.radius - 1)
        color: "#ffffff"
        antialiasing: true
        layer.enabled: true
        visible: false
    }

    Image {
        id: backgroundArt
        anchors.fill: parent
        anchors.margins: 1
        source: frame.backgroundImage
        fillMode: frame.imageFit === "fit" ? Image.PreserveAspectFit : frame.imageFit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        layer.enabled: true
        visible: false
    }

    MultiEffect {
        id: backgroundArtMasked
        anchors.fill: parent
        anchors.margins: 1
        source: backgroundArt
        maskEnabled: true
        maskSource: bgMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
        opacity: frame.imageOpacity / 100
        visible: backgroundArt.source.toString().length > 0 && backgroundArt.status === Image.Ready
    }

    // Crisp outer border overlay so rounded frame always sits cleanly above background art
    Rectangle {
        anchors.fill: parent
        z: 10
        color: "transparent"
        radius: frame.radius
        border.width: 1
        border.color: Qt.alpha(frame.accent, 0.42 * frame.borderStrength / 100)
        antialiasing: true
    }

    Shape {
        width: 200
        height: 200
        anchors.horizontalCenter: parent.horizontalCenter
        y: -67
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            fillGradient: RadialGradient {
                centerX: 100; centerY: 100; centerRadius: 100
                GradientStop { position: 0; color: Qt.alpha(frame.accent, 0.16 * frame.glowStrength / 100) }
                GradientStop { position: 0.48; color: Qt.alpha(frame.accent, 0.07 * frame.glowStrength / 100) }
                GradientStop { position: 1; color: Qt.alpha(frame.accent, 0) }
            }
            startX: 0; startY: 0
            PathLine { x: 200; y: 0 }
            PathLine { x: 200; y: 200 }
            PathLine { x: 0; y: 200 }
            PathLine { x: 0; y: 0 }
        }
    }

    Repeater {
        model: ["snow", "rain", "petals"].includes(frame.cardEffect) ? frame.effectDensity : 0
        delegate: Rectangle {
            required property int index
            readonly property real size: frame.cardEffect === "petals" ? 4 + (index % 3) : 2 + (index % 3)
            x: ((index * 73 + 21) % 997) / 997 * frame.width
            width: size
            height: frame.cardEffect === "rain" ? size * 3 : size
            radius: frame.cardEffect === "petals" ? size / 3 : size / 2
            rotation: frame.cardEffect === "petals" ? index * 31 % 180 : (frame.cardEffect === "rain" ? 12 : 0)
            color: frame.cardEffect === "petals" ? Qt.alpha("#ffbdd1", 0.75) : frame.cardEffect === "rain" ? Qt.alpha("#a7cfff", 0.65) : Qt.alpha("#ffffff", 0.35 + (index % 4) * 0.1)
            y: ((index * 37) % 100) / 100 * frame.height
            NumberAnimation on y {
                from: -8; to: frame.height + 8
                duration: Math.round((frame.cardEffect === "rain" ? 1300 + (index % 7) * 180 : 3500 + (index % 7) * 620) * 100 / frame.effectSpeed)
                loops: Animation.Infinite
                running: frame.effectActive && !AppearanceService.reduceMotion
            }
        }
    }

    Repeater {
        model: ["stars", "fireflies"].includes(frame.cardEffect) ? frame.effectDensity : 0
        delegate: Rectangle {
            required property int index
            x: ((index * 83 + 29) % 997) / 997 * frame.width
            y: ((index * 47 + 17) % 97) / 97 * frame.height
            width: index % 4 === 0 ? 3 : 2
            height: width
            radius: width / 2
            color: frame.cardEffect === "fireflies" ? "#ffe99b" : frame.accent
            opacity: 0.55
            SequentialAnimation on opacity {
                running: frame.effectActive && !AppearanceService.reduceMotion
                loops: Animation.Infinite
                NumberAnimation { to: 0.18; duration: Math.round((700 + (index % 5) * 280) * 100 / frame.effectSpeed) }
                NumberAnimation { to: 0.9; duration: Math.round((700 + (index % 5) * 280) * 100 / frame.effectSpeed) }
            }
        }
    }

    Portrait {
        id: selectedPreview
        anchors.top: parent.top
        anchors.topMargin: 5 + frame.portraitOffsetY
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: frame.portraitOffsetX
        width: Math.min(150, frame.height - 30) * frame.portraitScale / 100
        height: width
        avatarId: frame.selectedAvatar
    }

    Rectangle {
        visible: frame.showName
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        width: Math.min(frame.width - 32, title.implicitWidth + 24)
        height: 20
        radius: 10
        color: Qt.alpha(frame.accent, 0.13)
        border.width: 1
        border.color: Qt.alpha(frame.accent, 0.13)

        Text {
            id: title
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            text: frame.current.name
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }
}
