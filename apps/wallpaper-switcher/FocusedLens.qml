import QtQuick
import QtQuick.Controls

Item {
    id: lens
    width: 460
    height: 200

    property var itemData: null
    property string title: itemData ? itemData.title : "CYBER-NEST"
    property string res: itemData ? itemData.resolution : "3840x2160 (4K)"
    property string size: itemData ? itemData.size : "18.7 MB"
    property string format: itemData ? itemData.format : "NEBULA-GRID_04"
    property string date: itemData ? itemData.date : "12 OCT 2023"
    property string thumbUrl: itemData ? itemData.thumbUrl : ""

    signal applyRequested()

    // Smooth movement to target position
    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    // 1. Crystal Glass Orb
    Item {
        id: orbContainer
        width: 170
        height: 170
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left

        // Soft Outer Cyan Corona
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.3
            height: width
            radius: width / 2
            color: "#00f0ff"
            opacity: 0.25
        }

        // Base Glass Sphere
        Rectangle {
            id: glassSphere
            anchors.fill: parent
            radius: width / 2
            color: "#050a16"
            clip: true
            border.color: "#a0d8ff"
            border.width: 2.5

            // Wallpaper image preview
            Image {
                anchors.fill: parent
                source: lens.thumbUrl
                fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
                opacity: 0.95
            }

            // Glass reflection gradient
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: "#60ffffff" }
                    GradientStop { position: 0.4; color: "#00ffffff" }
                    GradientStop { position: 0.8; color: "#00000000" }
                    GradientStop { position: 1.0; color: "#70001030" }
                }
            }

            // Specular crescent arc
            Rectangle {
                x: 20
                y: 15
                width: 50
                height: 25
                radius: 15
                rotation: -35
                color: "#e0ffffff"
                opacity: 0.55
            }
        }

        // Interactive Mouse Area on Orb
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: lens.applyRequested()
        }
    }

    // 2. Sci-Fi Crosshair Reticle between Orb and HUD Card
    Item {
        id: reticle
        width: 28
        height: 28
        anchors.verticalCenter: orbContainer.verticalCenter
        anchors.left: orbContainer.right
        anchors.leftMargin: 12

        // Crosshair horizontal line
        Rectangle {
            anchors.centerIn: parent
            width: 20
            height: 1.5
            color: "#00f0ff"
            opacity: 0.85
        }
        // Crosshair vertical line
        Rectangle {
            anchors.centerIn: parent
            width: 1.5
            height: 20
            color: "#00f0ff"
            opacity: 0.85
        }
        // Small center circle
        Rectangle {
            anchors.centerIn: parent
            width: 6
            height: 6
            radius: 3
            color: "transparent"
            border.color: "#00f0ff"
            border.width: 1
        }
    }

    // 3. Cyber-HUD Telemetry Card
    Item {
        id: hudCard
        width: 230
        height: 140
        anchors.verticalCenter: orbContainer.verticalCenter
        anchors.left: reticle.right
        anchors.leftMargin: 12

        // Cyber Grid Background Canvas
        Canvas {
            anchors.fill: parent
            opacity: 0.2
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = "#00f0ff";
                ctx.lineWidth = 0.75;

                const step = 14;
                for (let x = 0; x <= width; x += step) {
                    ctx.beginPath();
                    ctx.moveTo(x, 0);
                    ctx.lineTo(x, height);
                    ctx.stroke();
                }
                for (let y = 0; y <= height; y += step) {
                    ctx.beginPath();
                    ctx.moveTo(0, y);
                    ctx.lineTo(width, y);
                    ctx.stroke();
                }
            }
        }

        // Semi-transparent backdrop
        Rectangle {
            anchors.fill: parent
            color: "#040812d0"
            border.color: "#00f0ff30"
            border.width: 1
        }

        // Sci-Fi Corner Brackets
        // Top-Left
        Rectangle { x: 0; y: 0; width: 10; height: 1.5; color: "#00f0ff" }
        Rectangle { x: 0; y: 0; width: 1.5; height: 10; color: "#00f0ff" }

        // Top-Right
        Rectangle { x: parent.width - 10; y: 0; width: 10; height: 1.5; color: "#00f0ff" }
        Rectangle { x: parent.width - 1.5; y: 0; width: 1.5; height: 10; color: "#00f0ff" }

        // Bottom-Left
        Rectangle { x: 0; y: parent.height - 1.5; width: 10; height: 1.5; color: "#00f0ff" }
        Rectangle { x: 0; y: parent.height - 10; width: 1.5; height: 10; color: "#00f0ff" }

        // Bottom-Right
        Rectangle { x: parent.width - 10; y: parent.height - 1.5; width: 10; height: 1.5; color: "#00f0ff" }
        Rectangle { x: parent.width - 1.5; y: parent.height - 10; width: 1.5; height: 10; color: "#00f0ff" }

        // Monospace Metadata Content
        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 7

            Row {
                spacing: 10
                Text { text: "Title:"; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8"; width: 50 }
                Text { text: lens.title; font.family: "monospace"; font.pixelSize: 11; font.bold: true; color: "#ffffff"; elide: Text.ElideRight; width: 135 }
            }

            Row {
                spacing: 10
                Text { text: "Res:"; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8"; width: 50 }
                Text { text: lens.res; font.family: "monospace"; font.pixelSize: 11; color: "#00f0ff" }
            }

            Row {
                spacing: 10
                Text { text: "Size:"; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8"; width: 50 }
                Text { text: lens.size; font.family: "monospace"; font.pixelSize: 11; color: "#d0e0f0" }
            }

            Row {
                spacing: 10
                Text { text: "Format:"; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8"; width: 50 }
                Text { text: lens.format; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8" }
            }

            Row {
                spacing: 10
                Text { text: "Date:"; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8"; width: 50 }
                Text { text: lens.date; font.family: "monospace"; font.pixelSize: 11; color: "#708aa8" }
            }
        }
    }
}
