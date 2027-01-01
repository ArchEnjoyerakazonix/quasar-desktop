import QtQuick
import QtQuick.Controls

Item {
    id: core
    width: 220
    height: 260

    property var activeItem: null
    property string title: activeItem ? activeItem.title : "AURORA NOVA"
    property string subtitle: activeItem ? (activeItem.isVideo ? "Motion Live Core" : "Aethelred") : "Aethelred"
    property string imageSource: activeItem ? activeItem.thumbUrl : ""

    // Subtle ambient gravitational pulse
    Rectangle {
        anchors.centerIn: planetOrb
        width: 260
        height: 260
        radius: 130
        color: "#1a00ffff"
        opacity: 0.3

        SequentialAnimation on scale {
            loops: Animation.Infinite
            NumberAnimation { from: 0.95; to: 1.08; duration: 3200; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.08; to: 0.95; duration: 3200; easing.type: Easing.InOutSine }
        }
    }

    // Saturn Ring System (Behind the Planet)
    Item {
        id: ringsBehind
        anchors.centerIn: planetOrb
        width: 320
        height: 100
        z: 1

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: parent.height
            radius: width / 2
            color: "transparent"
            border.color: "#80aaff"
            border.width: 3
            opacity: 0.85
            rotation: -18

            // Second outer ring
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.15
                height: parent.height * 1.15
                radius: width / 2
                color: "transparent"
                border.color: "#00f0ff"
                border.width: 1.5
                opacity: 0.65
            }
        }
    }

    // Central Planet Sphere
    Rectangle {
        id: planetOrb
        anchors.horizontalCenter: parent.horizontalCenter
        y: 20
        width: 150
        height: 150
        radius: 75
        color: "#050814"
        clip: true
        border.color: "#ffffff"
        border.width: 1.5
        z: 2

        Image {
            id: planetImage
            anchors.fill: parent
            source: core.imageSource
            fillMode: Image.PreserveAspectCrop
            visible: status === Image.Ready
            opacity: 0.92
        }

        // Deep Earth / Cosmic fallback gradient if loading
        Rectangle {
            anchors.fill: parent
            visible: planetImage.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#2266aa" }
                GradientStop { position: 0.4; color: "#114488" }
                GradientStop { position: 0.8; color: "#0d2040" }
                GradientStop { position: 1.0; color: "#030610" }
            }
        }

        // Spherical shadow gradient (simulating volumetric celestial lighting)
        Rectangle {
            anchors.fill: parent
            radius: 75
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: "#40ffffff" }
                GradientStop { position: 0.5; color: "#00000000" }
                GradientStop { position: 1.0; color: "#c0000510" }
            }
        }
    }

    // Saturn Ring System (Front Half with Overlapping Depth)
    Item {
        id: ringsFront
        anchors.centerIn: planetOrb
        width: 320
        height: 100
        z: 3
        clip: true

        // Mask out top half so only front of ring renders over planet
        Item {
            y: 35
            width: parent.width
            height: parent.height - 35
            clip: true

            Rectangle {
                x: 0
                y: -35
                width: ringsFront.width
                height: ringsFront.height
                radius: width / 2
                color: "transparent"
                border.color: "#d0e0ff"
                border.width: 3
                opacity: 0.95
                rotation: -18

                // Neon glow layer
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 1.15
                    height: parent.height * 1.15
                    radius: width / 2
                    color: "transparent"
                    border.color: "#00ffff"
                    border.width: 2
                    opacity: 0.8
                }
            }
        }
    }

    // Text Labels below core
    Column {
        anchors.top: planetOrb.bottom
        anchors.topMargin: 20
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4
        z: 4

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: core.title
            font.family: "monospace"
            font.pixelSize: 14
            font.bold: true
            font.letterSpacing: 2.0
            color: "#ffffff"
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: core.subtitle
            font.family: "sans-serif"
            font.pixelSize: 11
            font.letterSpacing: 1.0
            color: "#89a0c0"
        }
    }
}
