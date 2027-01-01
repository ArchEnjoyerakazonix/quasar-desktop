import QtQuick
import QtQuick.Controls

Item {
    id: galaxy
    anchors.fill: parent

    property var wallpapers: []
    property int focusedIndex: 0
    property bool animateIn: false

    signal starHovered(var item, int index, real px, real py)
    signal starActivated(var item)

    // Cosmic Galactic Dust & Nebulae Canvas
    Canvas {
        id: nebulaCanvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);

            const cx = width / 2;
            const cy = height / 2;
            const maxR = Math.min(width * 0.46, height * 0.44);

            // 1. Central Galactic Core Warm Glow
            const coreGrad = ctx.createRadialGradient(cx, cy, 10, cx, cy, 280);
            coreGrad.addColorStop(0.0, "rgba(255, 230, 180, 0.28)");
            coreGrad.addColorStop(0.35, "rgba(230, 160, 100, 0.16)");
            coreGrad.addColorStop(0.70, "rgba(100, 60, 140, 0.08)");
            coreGrad.addColorStop(1.0, "rgba(0, 0, 0, 0)");
            ctx.fillStyle = coreGrad;
            ctx.beginPath();
            ctx.arc(cx, cy, 280, 0, Math.PI * 2);
            ctx.fill();

            // 2. 4 Logarithmic Spiral Arm Dust Clouds
            const arms = 4;
            const pointsPerArm = 60;

            for (let arm = 0; arm < arms; arm++) {
                const armAngleOffset = arm * (Math.PI / 2);
                for (let step = 0; step < pointsPerArm; step++) {
                    const progress = step / pointsPerArm;
                    const r = 120 + (maxR - 120) * Math.pow(progress, 0.75);
                    const theta = armAngleOffset + (progress * 2.8);

                    const x = cx + r * Math.cos(theta) * 1.42;
                    const y = cy + r * Math.sin(theta) * 0.82;
                    const dustRadius = 24 + progress * 48;

                    const dustGrad = ctx.createRadialGradient(x, y, 0, x, y, dustRadius);
                    if (arm % 2 === 0) {
                        dustGrad.addColorStop(0.0, "rgba(0, 240, 255, 0.06)");
                        dustGrad.addColorStop(0.6, "rgba(80, 30, 160, 0.03)");
                        dustGrad.addColorStop(1.0, "rgba(0, 0, 0, 0)");
                    } else {
                        dustGrad.addColorStop(0.0, "rgba(255, 42, 133, 0.05)");
                        dustGrad.addColorStop(0.6, "rgba(200, 100, 40, 0.03)");
                        dustGrad.addColorStop(1.0, "rgba(0, 0, 0, 0)");
                    }
                    ctx.fillStyle = dustGrad;
                    ctx.beginPath();
                    ctx.arc(x, y, dustRadius, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    onWidthChanged: nebulaCanvas.requestPaint()
    onHeightChanged: nebulaCanvas.requestPaint()

    // Deterministic position calculation for any wallpaper index
    function getStarTargetPos(index) {
        const cx = galaxy.width / 2;
        const cy = galaxy.height / 2;
        const total = Math.max(galaxy.wallpapers.length, 1);
        const maxR = Math.min(galaxy.width * 0.44, galaxy.height * 0.42);

        const arm = index % 4;
        const progress = (index + 1) / total;

        // Logarithmic expansion
        const r = 130 + (maxR - 130) * Math.pow(progress, 0.65);
        const theta = (arm * (Math.PI / 2)) + (progress * 3.1) + ((index % 3) * 0.05);

        return {
            x: cx + r * Math.cos(theta) * 1.40,
            y: cy + r * Math.sin(theta) * 0.82
        };
    }

    // Wallpaper Stars along the Spiral
    Repeater {
        id: starRepeater
        model: galaxy.wallpapers.length

        delegate: Item {
            id: starDelegate
            required property int index

            readonly property var targetPos: galaxy.getStarTargetPos(index)
            readonly property var itemData: galaxy.wallpapers[index]
            readonly property color starColor: (itemData && itemData.color) ? itemData.color : "#00f0ff"
            readonly property bool isFocused: index === galaxy.focusedIndex

            // Spring Physics (Arrival C: Center -> Deterministic Spiral Target)
            x: galaxy.animateIn ? targetPos.x : (galaxy.width / 2)
            y: galaxy.animateIn ? targetPos.y : (galaxy.height / 2)

            Behavior on x {
                SpringAnimation {
                    spring: 2.2
                    damping: 0.72
                    epsilon: 0.25
                }
            }
            Behavior on y {
                SpringAnimation {
                    spring: 2.2
                    damping: 0.72
                    epsilon: 0.25
                }
            }

            width: isFocused ? 14 : ((index % 4 === 0) ? 8 : 6)
            height: width

            // Ambient Starlight Corona
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 2.8
                height: width
                radius: width / 2
                color: starDelegate.starColor
                opacity: starDelegate.isFocused ? 0.9 : 0.35
            }

            // Central Luminous Star Core
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: parent.height
                radius: width / 2
                color: starDelegate.isFocused ? "#ffffff" : starDelegate.starColor
                border.color: "#ffffff"
                border.width: starDelegate.isFocused ? 2 : 1
            }

            // Mouse hover detection
            MouseArea {
                anchors.centerIn: parent
                width: Math.max(parent.width, 24)
                height: width
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onEntered: {
                    galaxy.focusedIndex = index;
                    galaxy.starHovered(starDelegate.itemData, index, starDelegate.x, starDelegate.y);
                }

                onClicked: {
                    galaxy.starActivated(starDelegate.itemData);
                }
            }
        }
    }

    Component.onCompleted: {
        // Trigger spring arrival after brief initialization tick
        springTriggerTimer.start();
    }

    Timer {
        id: springTriggerTimer
        interval: 30
        onTriggered: {
            galaxy.animateIn = true;
        }
    }
}
