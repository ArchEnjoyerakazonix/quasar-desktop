import QtQuick
import QtQuick.Controls

Item {
    id: vortex
    width: 280
    height: 280

    property var activeItem: null
    property string activeTitle: activeItem ? activeItem.name : "CELESTIAL VORTEX"
    property string activePath: activeItem ? activeItem.thumbUrl : ""

    // Deep cosmic glow
    Rectangle {
        anchors.centerIn: parent
        width: parent.width * 1.5
        height: parent.height * 1.5
        radius: width / 2
        color: "#1a00ffff"
        opacity: 0.25

        SequentialAnimation on scale {
            loops: Animation.Infinite
            NumberAnimation { from: 0.92; to: 1.12; duration: 2400; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.12; to: 0.92; duration: 2400; easing.type: Easing.InOutSine }
        }
    }

    // Outer Gyroscope Ring 1 (Cyan / Horizontal tilt)
    Rectangle {
        id: ring1
        anchors.centerIn: parent
        width: parent.width * 1.35
        height: parent.height * 0.45
        radius: width / 2
        color: "transparent"
        border.color: "#00f0ff"
        border.width: 1.5
        opacity: 0.75

        transform: [
            Rotation { origin.x: ring1.width/2; origin.y: ring1.height/2; angle: 25 },
            Rotation {
                id: spin1
                origin.x: ring1.width/2; origin.y: ring1.height/2
                axis { x: 0; y: 1; z: 0 }
                NumberAnimation on angle {
                    from: 0; to: 360; duration: 16000; loops: Animation.Infinite
                }
            }
        ]
    }

    // Outer Gyroscope Ring 2 (Magenta / Vertical tilt)
    Rectangle {
        id: ring2
        anchors.centerIn: parent
        width: parent.width * 1.45
        height: parent.height * 0.50
        radius: width / 2
        color: "transparent"
        border.color: "#ff0077"
        border.width: 1.5
        opacity: 0.65

        transform: [
            Rotation { origin.x: ring2.width/2; origin.y: ring2.height/2; angle: -45 },
            Rotation {
                id: spin2
                origin.x: ring2.width/2; origin.y: ring2.height/2
                axis { x: 1; y: 0; z: 0 }
                NumberAnimation on angle {
                    from: 360; to: 0; duration: 20000; loops: Animation.Infinite
                }
            }
        ]
    }

    // Outer Gyroscope Ring 3 (Electric Blue / Steeper tilt)
    Rectangle {
        id: ring3
        anchors.centerIn: parent
        width: parent.width * 1.25
        height: parent.height * 0.40
        radius: width / 2
        color: "transparent"
        border.color: "#7928ca"
        border.width: 1
        opacity: 0.85

        transform: [
            Rotation { origin.x: ring3.width/2; origin.y: ring3.height/2; angle: 65 },
            Rotation {
                id: spin3
                origin.x: ring3.width/2; origin.y: ring3.height/2
                axis { x: 0; y: 0; z: 1 }
                NumberAnimation on angle {
                    from: 0; to: 360; duration: 12000; loops: Animation.Infinite
                }
            }
        ]
    }

    // Central Radiant Orb
    Rectangle {
        id: coreSphere
        anchors.centerIn: parent
        width: 150
        height: 150
        radius: 75
        color: "#050814"
        clip: true
        border.color: "#ffffff"
        border.width: 2

        // Live wallpaper thumbnail preview
        Image {
            id: coreImage
            anchors.fill: parent
            source: vortex.activePath
            fillMode: Image.PreserveAspectCrop
            visible: vortex.activePath.length > 0
            opacity: 0.85
        }

        // Plasma core gradient fallback
        Rectangle {
            anchors.fill: parent
            visible: coreImage.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#fff3cc" }
                GradientStop { position: 0.3; color: "#ff8800" }
                GradientStop { position: 0.7; color: "#cc0066" }
                GradientStop { position: 1.0; color: "#220044" }
            }
        }

        // Lens specular highlight
        Rectangle {
            anchors.fill: parent
            radius: 75
            color: "transparent"
            border.color: "#a0ffffff"
            border.width: 1
            opacity: 0.6
        }
    }

    // Orbital Photon Corona
    Rectangle {
        anchors.centerIn: parent
        width: 158
        height: 158
        radius: 79
        color: "transparent"
        border.color: "#00ffff"
        border.width: 2
        opacity: 0.7

        SequentialAnimation on opacity {
            loops: Animation.Infinite
            NumberAnimation { from: 0.4; to: 0.9; duration: 1200; easing.type: Easing.InOutQuad }
            NumberAnimation { from: 0.9; to: 0.4; duration: 1200; easing.type: Easing.InOutQuad }
        }
    }
}
